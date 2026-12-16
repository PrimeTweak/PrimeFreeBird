// Adds window.__pfbTransactionId(path, method) to the signed-in offscreen x.com web view.
// window.__pfbXTIDWay names the build that made the last id: "webpack" or "modules".
(function(){
 if(window.__pfbTransactionId)return;

 function withTimeout(p,ms){return Promise.race([p,new Promise(function(_,rej){setTimeout(function(){rej(new Error("timeout"));},ms);})]);}

 function isToken(t){
  if(typeof t!=="string"||t.length<=10)return false;
  var d="";try{d=atob(t);}catch(e){}
  return d.slice(0,2)!=="e:"; // the client returns btoa("e:"+err) on failure
 }

 // Webpack's require, through a pushed chunk entry: the chunk array is created if it
 // does not exist yet, and the runtime processes the entry, calling back with require,
 // once it installs.
 async function getWreq(){
  if(window.__pfbWreq)return window.__pfbWreq;
  var name="webpackChunk_twitter_responsive_web";
  window[name]=window[name]||[];
  var arr=window[name];
  var req=await new Promise(function(resolve,reject){
   var done=false;
   var finish=function(r){ if(!done){ done=true; resolve(r); } };
   try{ arr.push([["__pfb_"+Date.now()],{},finish]); }
   catch(e){ reject(e); return; }
   setTimeout(function(){ if(!done){ done=true; reject(new Error("webpack not ready (timeout)")); } },15000);
  });
  window.__pfbWreq=req;
  return req;
 }

 // Webpack build: the generator module is found by two strings of its source, then each
 // function export is called with (host, path, method) until one returns a valid token;
 // that export is cached on window.__pfbGen.
 async function realGen(host,path,method){
  if(window.__pfbGen){ return await window.__pfbGen(host,path,method); }
  var req=await getWreq();
  if(!req||!req.m)throw new Error("no req.m");
  var keys=Object.keys(req.m);
  var cands=[];
  for(var i=0;i<keys.length;i++){
   var src;
   try{src=req.m[keys[i]].toString();}catch(e){continue;}
   if(src.indexOf("x-client-transaction-id")!==-1&&src.indexOf("rweb_client_transaction_id_enabled")!==-1){cands.push(keys[i]);}
  }
  if(cands.length===0)throw new Error("txn module not found ("+keys.length+" mods)");
  var lastErr=null;
  for(var c=0;c<cands.length;c++){
   var exp;
   try{exp=req(cands[c]);}catch(e){continue;}
   for(var k in exp){
    var f;
    try{f=exp[k];}catch(e){continue;}
    if(typeof f!=="function")continue;
    try{
     var out=await f(host,path,method);
     if(typeof out==="string"&&out.length>10){
      var dec="";try{dec=atob(out);}catch(e){}
      if(dec.slice(0,2)!=="e:"){ window.__pfbGen=f; return out; }
      lastErr="client:"+dec.slice(0,80);
     }
    }catch(e){}
   }
  }
  throw new Error(lastErr||("generator export not found (cands="+cands.length+")"));
 }

 // ES-module build: the page's scripts are read until one holds the transaction header,
 // its flag and the hostname/pathname/method pattern of the generator.
 function scriptUrls(){
  var seen={},out=[];
  function add(u){ if(u&&/\.js(\?|$)/.test(u)&&!seen[u]){seen[u]=1;out.push(u);} }
  var i;
  try{ var s=document.scripts; for(i=0;i<s.length;i++)add(s[i].src); }catch(e){}
  try{ var l=document.querySelectorAll('link[rel="modulepreload"],link[rel="preload"][as="script"]'); for(i=0;i<l.length;i++)add(l[i].href); }catch(e){}
  try{ var r=performance.getEntriesByType("resource"); for(i=0;i<r.length;i++)add(r[i].name); }catch(e){}
  return out;
 }
 function looksLikeGenerator(src){
  return src.indexOf("x-client-transaction-id")!==-1 &&
         src.indexOf("rweb_client_transaction_id_enabled")!==-1 &&
         /\w+\.hostname,\w+\.pathname,\w+\.toUpperCase\(\)/.test(src);
 }
 async function findModuleUrl(){
  if(window.__pfbModUrl)return window.__pfbModUrl;
  if(window.__pfbModUrlPromise)return await window.__pfbModUrlPromise;
  window.__pfbModUrlPromise=(async function(){
   var urls=scriptUrls(),next=0,found=null;
   async function worker(){
    while(!found){
     var k=next++; if(k>=urls.length)return;
     try{
      var res=await fetch(urls[k],{credentials:"omit"});
      var text=await res.text();
      if(looksLikeGenerator(text)){found=urls[k];return;}
     }catch(e){}
    }
   }
   await Promise.all([worker(),worker(),worker(),worker(),worker(),worker()]);
   if(!found)throw new Error("generator module not found ("+urls.length+" scripts)");
   window.__pfbModUrl=found;
   return found;
  })();
  try{ return await window.__pfbModUrlPromise; }
  catch(e){ window.__pfbModUrlPromise=null; throw e; }
 }

 // The module is imported, its short exports that use hostname, pathname and toUpperCase
 // are tried with three call shapes, and the first pair that returns a token is cached.
 async function moduleGen(path,method){
  if(window.__pfbModGen)return await window.__pfbModGen(path,method);
  var url=await findModuleUrl();
  var mod=await import(url);
  var fns=[];
  for(var k in mod){
   var f;try{f=mod[k];}catch(e){continue;}
   if(typeof f!=="function")continue;
   var s="";try{s=Function.prototype.toString.call(f);}catch(e){continue;}
   if(s.length<600&&s.indexOf(".hostname")!==-1&&s.indexOf(".pathname")!==-1&&s.indexOf("toUpperCase")!==-1)fns.push(f);
  }
  if(!fns.length)throw new Error("no generator export ("+Object.keys(mod).length+" exports)");
  var yes=function(){return true;};
  var shapes=[
   function(f,p,m){return f(new URL("https://api.x.com"+p),m,yes);},
   function(f,p,m){return f(new URL("https://x.com"+p),m,yes);},
   function(f,p,m){return f("x.com",p,m);}
  ];
  var last=null;
  for(var a=0;a<fns.length;a++){
   for(var b=0;b<shapes.length;b++){
    try{
     var out=await shapes[b](fns[a],path,method);
     if(isToken(out)){
      var fn=fns[a],shape=shapes[b];
      window.__pfbModGen=function(p,m){return shape(fn,p,m);};
      return out;
     }
    }catch(e){last=String((e&&e.message)||e).slice(0,80);}
   }
  }
  throw new Error(last||"generator returned no token");
 }

 // Without a webpack build, the module search starts at once so the first post does not wait.
 setTimeout(function(){ if(!window["webpackChunk_twitter_responsive_web"])findModuleUrl().catch(function(){}); },0);

 // Webpack first, then modules; up to three rounds 1.5 s apart, since the generator can
 // return an error token while the page is still loading its keys.
 window.__pfbTransactionId=async function(path,method){
  var errors=[];
  var attempts=[];
  if(window["webpackChunk_twitter_responsive_web"])attempts.push(["webpack",function(){return realGen("https://x.com",path,method);}]);
  attempts.push(["modules",function(){return withTimeout(moduleGen(path,method),20000);}]);
  for(var round=0;round<3;round++){
   for(var i=0;i<attempts.length;i++){
    try{
     var t=await attempts[i][1]();
     if(isToken(t)){ window.__pfbXTIDWay=attempts[i][0]; return t; }
     errors.push("bad token");
    }catch(e){
     errors.push(((e&&e.message)?e.message:String(e))||"unknown");
    }
   }
   window.__pfbModGen=null;
   if(round<2)await new Promise(function(r){setTimeout(r,1500);});
  }
  return ("ERR:"+errors.slice(0,3).join(" | ")).slice(0,160);
 };
})();
