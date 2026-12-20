// Start a private, short-lived local WebGL worker. No network assets.
import {createServer} from 'node:http';
import {randomUUID} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
import {readFileSync as read,writeFileSync as write,mkdirSync,existsSync} from 'node:fs';
import {spawn} from 'node:child_process';
const dir=fileURLToPath(new URL('.',import.meta.url)),key='/'+randomUUID()+'/';
const work=join(dir,'../../../build');
const list=[{id:'thread',box:[0,0,256,14],count:40},{id:'transfer',box:[0,0,256,70],count:24}];
const dest=join(dir,'../../../assets/clockwork');
mkdirSync(dest,{recursive:true});
const client=new Map([['','<!doctype html><meta charset=utf-8><script type=module src=clock.mjs></script>'],
 ...['clock.mjs','three.module.js','three.core.js'].map(f=>[f,read(join(dir,f.startsWith('three.')?'node_modules/three/build':'',f))])]);
const expected=new Map();
for(const {id,count,box} of list){
 const n=box[2]*box[3]*4;
 expected.set('film/'+id,n*count);
}
const server=createServer(async(req,res)=>{
 try{
   if(!req.url.startsWith(key)){res.writeHead(404).end();return}
   const route=req.url.slice(key.length);
   if(req.method==='GET'&&client.has(route)){
     res.setHeader('Content-Type',!route?'text/html':route==='jobs'?'application/json':'text/javascript');
     res.end(client.get(route));return;
   }
   if(req.method!=='POST'||(!expected.has(route)&&!['adapter','error','done'].includes(route))){res.writeHead(404).end();return}
   const blocks=[];let length=0;
   for await(const b of req){length+=b.length;if(length>(expected.get(route)||16384))throw Error('Too much data');blocks.push(b)}
   const bytes=Buffer.concat(blocks);
   if(route==='error')throw Error(bytes.toString());
   if(route==='adapter')console.log(bytes.toString());
   if(route==='done'){
     if(expected.size)throw Error('Missing frames '+[...expected.keys()]);
     res.end('ok');finish(0);return;
   }
   if(expected.has(route)){
     if(length!==expected.get(route))throw Error('Wrong frame count '+route);
     const [type,id]=route.split('/');
     write(join(dest,id+'-'+type+'.rgba'),bytes);expected.delete(route);
     console.log(route,bytes.length);
   }
   res.end('ok');
 }catch(e){console.error(e);res.writeHead(500).end();finish(1)}
});
let end=false,child;
const timer=setTimeout(()=>{console.error('Timed out',...expected.keys());finish(1)},360000);
function finish(code){
 if(end)return;end=true;clearTimeout(timer);
 server.close();server.closeAllConnections();if(child)child.kill();process.exitCode=code;
}
server.listen(0,'127.0.0.1',()=>{
 const chrome=process.env.CHROME||'C:/Program Files/Google/Chrome/Application/chrome.exe';
 if(!existsSync(chrome))throw Error('Set CHROME to Chrome or Chromium');
 const args=['--headless=new','--enable-gpu','--no-first-run','--no-default-browser-check','--disable-sync','--disable-background-networking',
    '--disable-extensions','--disable-renderer-backgrounding','--disable-background-timer-throttling',
    '--user-data-dir='+join(work,'render-profile'),
    'http://127.0.0.1:'+server.address().port+key];
 child=spawn(chrome,args,{windowsHide:true,stdio:'ignore'});
 child.on('exit',()=>{if(!end){console.error('Renderer exited early');finish(1)}});
});
