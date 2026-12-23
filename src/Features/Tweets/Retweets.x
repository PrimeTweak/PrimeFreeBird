// Completes a Retweet that loads without the Tweet it repeats. Twitter fills in missing quoted
// Tweets only, and then takes such a Retweet for its sender's own Tweet.

#import "Support/HookHelpers.h"
#import "Common/PFBCompatibility.h"

// Whether Twitter still has every method the repair calls.
static BOOL PFBCanCompleteRetweets(void) {
    static BOOL can;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      Class status = %c(TFNTwitterStatus);
      can = [status instancesRespondToSelector:@selector(retweetedStatus)] &&
            [status instancesRespondToSelector:@selector(setRetweetedStatus:)] &&
            [status instancesRespondToSelector:@selector(canonicalStatus)] &&
            [%c(TFNTwitterCanonicalStatus) instancesRespondToSelector:@selector(retweetedStatusID)] &&
            [%c(TFNTwitterAccountModel)
                instancesRespondToSelector:@selector(_lookupLegacyStatusesForIDs:enforceQoS:completion:)];
      if (!can) {
          PFBCompatNoteFailure(PFBCompat_complete_retweets, @"Twitter's Retweet methods changed");
      }
    });
    return can;
}

// The ID of the Tweet a Retweet repeats while that Tweet is missing; 0 for every other Tweet.
static long long PFBMissingOriginalID(TFNTwitterStatus* status) {
    if (!status || status.retweetedStatus) {
        return 0;
    }
    long long original = status.canonicalStatus.retweetedStatusID;
    return original > 0 && original != status.statusID ? original : 0;
}

static void PFBCompleteRetweet(TFNTwitterStatus* status, TFNTwitterStatus* original) {
    if (!original || PFBMissingOriginalID(status) != original.statusID) {
        return;
    }
    status.retweetedStatus = original;
    PFBCOMPAT_ACTION(PFBCompat_complete_retweets, @"missing Tweet put back in a Retweet");
}

%hook TFNTwitterAccountModel

// Runs on Tweets read from the phone. The missing originals are read the same way first, so
// Twitter's own pass also completes the quotes inside them.
- (void)_hydrateAdditionalTweetReferences:(NSArray*)statuses
                               enforceQoS:(BOOL)enforceQoS
                               completion:(void (^)(NSArray* reads))completion {
    if (!completion || !PFBCanCompleteRetweets()) {
        %orig;
        return;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_complete_retweets, @"Tweets read from the phone checked");
    NSMutableOrderedSet<NSNumber*>* missing = [NSMutableOrderedSet orderedSet];
    for (TFNTwitterStatus* status in statuses) {
        long long original = PFBMissingOriginalID(status);
        if (original) {
            [missing addObject:@(original)];
        }
    }
    if (missing.count == 0) {
        %orig;
        return;
    }
    TFNTwitterAccountModel* model = self;
    void (^link)(TFSTuple*) = ^(TFSTuple* found) {
      NSArray<TFNTwitterStatus*>* originals = found.first;
      NSArray* openReads = found.second ?: @[];
      for (TFNTwitterStatus* original in originals) {
          for (TFNTwitterStatus* status in statuses) {
              PFBCompleteRetweet(status, original);
          }
      }
      void (^finish)(NSArray*) = ^(NSArray* reads) {
        completion([openReads arrayByAddingObjectsFromArray:reads ?: @[]]);
      };
      %orig(statuses, enforceQoS, finish);
      // Named here so the block keeps the model until the answer comes.
      (void)model;
    };
    [self _lookupLegacyStatusesForIDs:missing.array enforceQoS:enforceQoS completion:link];
}

%end

// Where a Tweet is looked up: 0 is the phone, then the server; 2 is the server alone.
enum {
    PFBTweetSourcePhoneThenServer = 0,
    PFBTweetSourceServer = 2,
};

%hook TFNTwitterAccount

// Runs on a Tweet about to open. An original the phone does not have is asked of the server.
- (void)lookUpStatusForID:(long long)statusID
                   source:(NSUInteger)source
          completionBlock:(void (^)(TFNTwitterStatus* status))completion {
    if (!completion || source != PFBTweetSourcePhoneThenServer || !PFBCanCompleteRetweets()) {
        %orig;
        return;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_complete_retweets, @"opened Tweet checked");
    TFNTwitterAccount* account = self;
    void (^complete)(TFNTwitterStatus*) = ^(TFNTwitterStatus* status) {
      long long missing = PFBMissingOriginalID(status);
      if (!missing) {
          completion(status);
          return;
      }
      void (^finish)(TFNTwitterStatus*) = ^(TFNTwitterStatus* original) {
        PFBCompleteRetweet(status, original);
        completion(status);
      };
      %orig(missing, PFBTweetSourceServer, finish);
      // Named here so the block keeps the account until the answer comes.
      (void)account;
    };
    %orig(statusID, source, complete);
}

%end
