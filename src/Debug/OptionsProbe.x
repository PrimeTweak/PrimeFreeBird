// Probe: the account requests x.com answers with 404 (account settings, extended profile,
// saved searches): how Twitter sends them, and which form of each request x.com accepts.

#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import "Common/PFBCompatibility.h"
#import "Support/HookHelpers.h"

static NSString* const kPFBProbeTopic = @"account requests";
static NSString* const kPFBProbeReplayKey = @"PFBProbeReplay";

// The watched endpoint a URL asks for, or nil.
static NSString* PFBProbeEndpoint(NSURL* url) {
    NSString* path = url.path ?: @"";
    for (NSString* endpoint in @[ @"/1.1/account/settings.json", @"/1.1/users/extended_profile.json",
                                  @"/1.1/saved_searches/list.json" ]) {
        if ([path hasSuffix:endpoint]) {
            return endpoint;
        }
    }
    return nil;
}

// The first return address in Twitter's frameworks, as "binary+offset": the code that asked.
static NSString* PFBProbeCaller(void) {
    Dl_info own;
    dladdr((const void*)&PFBProbeCaller, &own);
    const void* app = _dyld_get_image_header(0);
    for (NSNumber* address in [NSThread callStackReturnAddresses]) {
        Dl_info info;
        if (!dladdr((const void*)address.unsignedLongValue, &info) || !info.dli_fname ||
            info.dli_fbase == own.dli_fbase || info.dli_fbase == app) {
            continue;
        }
        const char* path = info.dli_fname;
        const char* name = strrchr(path, '/') ? strrchr(path, '/') + 1 : path;
        if (!strstr(path, ".app/") || strstr(name, "ubstrate") || strstr(name, "llekit") || strstr(name, "hooker")) {
            continue;
        }
        return [NSString stringWithFormat:@"%s+0x%lx", name,
                                          (unsigned long)(address.unsignedLongValue - (uintptr_t)info.dli_fbase)];
    }
    return @"no Twitter caller";
}

// Names only, sorted, never their values.
static NSString* PFBProbeNames(NSArray* names) {
    NSArray* sorted = [[[NSSet setWithArray:names ?: @[]] allObjects]
        sortedArrayUsingSelector:@selector(caseInsensitiveCompare:)];
    return sorted.count ? [sorted componentsJoinedByString:@" "] : @"none";
}

// What x.com answered: the status, then the error's code and message, or the answer's shape.
static NSString* PFBProbeAnswer(NSData* data, NSURLResponse* response, NSError* error) {
    NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse*)response).statusCode : 0;
    NSMutableString* line = [NSMutableString stringWithFormat:@"http %ld", (long)status];
    if (error) {
        [line appendFormat:@", error %ld", (long)error.code];
    }
    id json = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    if ([json isKindOfClass:[NSDictionary class]]) {
        NSArray* errors = json[@"errors"];
        if ([errors isKindOfClass:[NSArray class]] && errors.count && [errors[0] isKindOfClass:[NSDictionary class]]) {
            NSString* message = [errors[0][@"message"] description] ?: @"";
            [line appendFormat:@", code %@ \"%@\"", errors[0][@"code"],
                               message.length > 60 ? [message substringToIndex:60] : message];
        } else {
            NSArray* keys = [[json allKeys] sortedArrayUsingSelector:@selector(compare:)];
            [line appendFormat:@", %lu keys: %@", (unsigned long)keys.count,
                               PFBProbeNames([keys subarrayWithRange:NSMakeRange(0, MIN(keys.count, (NSUInteger)8))])];
        }
    } else if ([json isKindOfClass:[NSArray class]]) {
        [line appendFormat:@", a list of %lu", (unsigned long)[json count]];
    } else if (data.length) {
        [line appendFormat:@", %lu bytes, not JSON", (unsigned long)data.length];
    }
    return line;
}

static NSMutableDictionary<NSString*, NSNumber*>* gPFBProbeCounts;

static NSUInteger PFBProbeCount(NSString* endpoint, BOOL add) {
    @synchronized([NSURLSession class]) {
        if (!gPFBProbeCounts) {
            gPFBProbeCounts = [NSMutableDictionary dictionary];
        }
        NSUInteger count = gPFBProbeCounts[endpoint].unsignedIntegerValue + (add ? 1 : 0);
        gPFBProbeCounts[endpoint] = @(count);
        return count;
    }
}

// Sends one form of the request on the shared session, notes x.com's answer, then runs next.
static void PFBProbeSend(NSString* endpoint, NSString* form, NSMutableURLRequest* request, dispatch_block_t next) {
    if (!request) {
        PFBCompatMeasure(kPFBProbeTopic, [NSString stringWithFormat:@"%@ %@: not sent, no web session", endpoint, form], 60);
        next();
        return;
    }
    [NSURLProtocol setProperty:@YES forKey:kPFBProbeReplayKey inRequest:request];
    BOOL xtid = [request valueForHTTPHeaderField:@"x-client-transaction-id"].length > 0;
    NSString* where = [NSString stringWithFormat:@"%@%@%@", request.URL.host, request.URL.query.length ? @", query" : @"",
                                                 xtid ? @", transaction id" : @""];
    [[[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData* data, NSURLResponse* response, NSError* error) {
              PFBCompatMeasure(kPFBProbeTopic,
                               [NSString stringWithFormat:@"%@ %@ (%@): %@", endpoint, form, where,
                                                          PFBProbeAnswer(data, response, error)],
                               60);
              dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), next);
          }] resume];
}

// A web-client form of the request: built once so its path's transaction id is minted, and
// built again 5 s later, once that id is ready.
static void PFBProbeWebForm(NSURL* url, void (^send)(NSMutableURLRequest*)) {
    PFBWebSessionGETRequest(url);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      send(PFBWebSessionGETRequest(url));
    });
}

// Each form in turn: as Twitter sends it, with the session's auth type added, then as the web
// client sends it on the same host, on x.com, and on x.com without the query.
static void PFBProbeReplay(NSString* endpoint, NSURLRequest* sent) {
    NSURL* url = sent.URL;
    NSURLComponents* web = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    web.host = @"x.com";
    web.path = [@"/i/api" stringByAppendingString:endpoint];
    NSURL* onX = web.URL;
    web.percentEncodedQuery = nil;
    NSURL* onXBare = web.URL;
    NSMutableURLRequest* withType = [sent mutableCopy];
    [withType setValue:@"OAuth2Session" forHTTPHeaderField:@"x-twitter-auth-type"];
    PFBProbeSend(endpoint, @"as Twitter sends it", [sent mutableCopy], ^{
      PFBProbeSend(endpoint, @"with the session auth type", withType, ^{
        PFBProbeWebForm(url, ^(NSMutableURLRequest* sameHost) {
          PFBProbeSend(endpoint, @"as the web client", sameHost, ^{
            PFBProbeWebForm(onX, ^(NSMutableURLRequest* xcom) {
              PFBProbeSend(endpoint, @"as the web client on x.com", xcom, ^{
                PFBProbeWebForm(onXBare, ^(NSMutableURLRequest* bare) {
                  PFBProbeSend(endpoint, @"as the web client on x.com, no query", bare, ^{
                    PFBCompatMeasure(kPFBProbeTopic,
                                     [NSString stringWithFormat:@"%@ asked %lu times by Twitter by then", endpoint,
                                                                (unsigned long)PFBProbeCount(endpoint, NO)],
                                     60);
                  });
                });
              });
            });
          });
        });
      });
    });
}

// Twitter's request for a watched endpoint: the first one of the launch is described, with the
// session's own headers added, and replayed in each form 20 s later.
static void PFBProbeSeen(NSURLSession* session, NSURLRequest* request) {
    NSString* endpoint = request.URL ? PFBProbeEndpoint(request.URL) : nil;
    if (!endpoint || [NSURLProtocol propertyForKey:kPFBProbeReplayKey inRequest:request] ||
        PFBProbeCount(endpoint, YES) != 1) {
        return;
    }
    NSMutableURLRequest* sent = [request mutableCopy];
    sent.HTTPShouldHandleCookies = request.HTTPShouldHandleCookies && session.configuration.HTTPShouldSetCookies;
    NSDictionary* sessionHeaders = session.configuration.HTTPAdditionalHeaders;
    for (id name in sessionHeaders) {
        if ([name isKindOfClass:[NSString class]] && ![sent valueForHTTPHeaderField:name] &&
            [sessionHeaders[name] isKindOfClass:[NSString class]]) {
            [sent setValue:sessionHeaders[name] forHTTPHeaderField:name];
        }
    }
    NSString* authorization = [sent valueForHTTPHeaderField:@"Authorization"] ?: @"";
    NSString* cookie = [sent valueForHTTPHeaderField:@"Cookie"] ?: @"";
    NSURLComponents* parts = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
    PFBCompatMeasure(kPFBProbeTopic,
                     [NSString stringWithFormat:@"%@ from Twitter: %@ %@, query %@, headers %@, session headers %@, "
                                                @"auth %@, auth type %@, session cookie %@, asked by %@",
                                                endpoint, request.HTTPMethod ?: @"GET", request.URL.host,
                                                PFBProbeNames([parts.queryItems valueForKey:@"name"]),
                                                PFBProbeNames(request.allHTTPHeaderFields.allKeys),
                                                PFBProbeNames(sessionHeaders.allKeys),
                                                authorization.length ? [authorization componentsSeparatedByString:@" "].firstObject : @"none",
                                                [sent valueForHTTPHeaderField:@"x-twitter-auth-type"] ?: @"none",
                                                [cookie containsString:@"auth_token="] ? @"yes" : @"no", PFBProbeCaller()],
                     60);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      PFBProbeReplay(endpoint, sent);
    });
}

%hook NSURLSession

- (NSURLSessionDataTask*)dataTaskWithRequest:(NSURLRequest*)request {
    PFBProbeSeen(self, request);
    return %orig;
}

- (NSURLSessionDataTask*)dataTaskWithRequest:(NSURLRequest*)request
                           completionHandler:(void (^)(NSData*, NSURLResponse*, NSError*))handler {
    PFBProbeSeen(self, request);
    return %orig;
}

%end
