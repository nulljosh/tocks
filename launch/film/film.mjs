#!/usr/bin/env node
// Cuts the Tocks trailer, 1920x1080, or 1080x1920 with --tall, 31 s. One clock runs through the whole film (10:10:00 to 10:10:31): the hands stay put on screen
// while the face under them changes on the beat, first museum pieces (Cleveland Museum of Art, Open Access, CC0; art/ is named by artwork id),
// then the real app, filmed frame by frame in headless Chrome on that same clock. Grammar from Joshua Tree's trailer (tools/film/build.py there).
// node film.mjs [--tall] [--fps 60] [--from s] [--to s] [--still s,s,s] [--out film.mp4]   needs Chrome, ffmpeg, music.m4a (score.py)
import {spawn,execFileSync} from 'node:child_process'; import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import os from 'node:os'
const here=import.meta.dirname, app=process.env.TOCKS||path.resolve(here,'../..'), arg=(k,d)=>{const i=process.argv.indexOf('--'+k);return i<0?d:process.argv[i+1]}
const V=process.argv.includes('--tall'),W=V?1080:1920,H=V?1920:1080,CW=V?432:1280,CH=V?768:720   // the frame, and the page the app is laid out on: a phone when tall
const FPS=+arg('fps',60),END=31,OUT=arg('out',path.join(here,V?'tocks-trailer-tall.mp4':'tocks-trailer.mp4')), DAY0=Date.UTC(2026,11,28,17,10,0)   // 10:10:00 in Vancouver
// [start, artwork, end]: slower, then twice as fast, then twice again
const seq=(t,step,ids)=>ids.map((id,i)=>[t+i*step,id,t+(i+1)*step])
const ART=[...seq(1,1,[159180,143942,154775]),...seq(4,.5,[142296,299303,122326,338141]),...seq(6,.25,[149644,142372,144614,113202,123780,299304]),...seq(7.5,.125,[165200,154672,142443,159115]),
 [20,142443,20.25],[20.5,125890,20.75],[21,299305,21.25],[21.5,122326,21.75],...seq(22,.125,[159141,159180,147576,154775,338141,143942,125890,149644,299303,142443,299305,154672])]
const DAY=[142372,144614,123780,299304,165200,154672,142443,299305], R=V?440:400
const svg=fs.readFileSync(path.join(here,'icon.svg'),'utf8'), TICKS=[...svg.matchAll(/<line [^>]*stroke-width="(?:26|9)"[^>]*\/>/g)].map(m=>m[0]).join('')
const wide=(cx,cy,w)=>({x:cx-w/2,y:cy-w*H/W/2,width:w,height:w*H/W}), io=t=>(t=Math.max(0,Math.min(1,t)),t<.5?4*t**3:1-(-2*t+2)**3/2), mix=(a,b,p)=>a+(b-a)*p
const lens=(a,b,p)=>{const w=a.w*(b.w/a.w)**p,q=a.w===b.w?p:(a.w-w)/(a.w-b.w);return wide(mix(a.x,b.x,q),mix(a.y,b.y,q),w)}   // a zoom that keeps its speed
const on=(b,r=106)=>({x:b.x,y:b.y,w:W/(R*r/106/b.r)})                       // put a dial of radius r units exactly under the last one
const only=(p)=>`document.querySelectorAll('#world>*:not(.here),.here>*:not(.face),nav').forEach(e=>e.style.opacity=${p})`
const box=(sel,r)=>`(()=>{const b=document.querySelector('${sel}').getBoundingClientRect(),v=document.querySelector('${sel}').viewBox.baseVal;return{x:b.x+scrollX+b.width/2,y:b.y+scrollY+b.height/2,r:b.width/v.width*${r}}})()`
const FULL={x:CW/2,y:CH/2,w:CW}, pick=(a,b)=>V?b:a
const face=(t,e,dark)=>({t,e,dark,url:'app?demo=world',init:only(0),dial:['svg.face',106],cam:(p,b)=>lens(on(b),on(b),0)})
const watch={url:'app?demo=stopwatch',init:"document.getElementById('swDigital').click()",dial:['#swAnalog',106]}
const stand={dark:true,url:'app?demo=world',init:"openStand();document.querySelector('[data-face=analog]').click();document.getElementById('standBar').style.opacity=0",dial:['#standAnalog',106]}
const APP=[
 {t:8,e:11,dark:true,url:'app?demo=world',init:only(0),dial:['svg.face',106],each:p=>only(io((p-.3)/.45)),cam:(p,b)=>lens(on(b),FULL,io((p-.25)/.7))},
 {t:14,e:16,url:'app?demo=world',each:p=>`$('scrub').value=${Math.round(44*io((p-.08)/.84))};drawZones()`,cam:p=>pick(lens(FULL,{x:640,y:545,w:1000},io(p*1.05)),lens({x:216,y:384,w:432},{x:216,y:440,w:432},io(p*1.05)))},
 {t:16,e:17,url:'app?demo=alarms',at:[[.42,"$('alarmList').querySelector('[data-on=\"2\"]').click()"]],h:1400,cam:p=>pick(lens({x:640,y:550,w:840},{x:640,y:562,w:700},io(p)),lens({x:216,y:440,w:432},{x:216,y:470,w:432},io(p)))},
 {...watch,t:17,e:18,at:[[.5,"swLapReset();drawLaps()"]],cam:(p,b)=>lens(on(b),{...on(b),w:on(b).w*1.08,y:on(b).y+12},io(p))},
 {t:18,e:19,url:'app?demo=timer',h:1400,dial:['svg.ring',26],cam:(p,b)=>lens(on(b,106),pick({x:640,y:b.y+40,w:720},{x:216,y:b.y+20,w:432}),io((p-.28)/.66))},
 {...stand,t:19,e:20,cam:(p,b)=>lens(on(b),on(b),0)},
 face(20.25,20.5,false),face(20.75,21,true),{...watch,t:21.25,e:21.5,init:watch.init+';sw.start-=4250',cam:(p,b)=>lens(on(b),on(b),0)},{...stand,t:21.75,e:22,cam:(p,b)=>lens(on(b),on(b),0)}]

const MIME={'.js':'text/javascript','.css':'text/css','.html':'text/html','.svg':'image/svg+xml','.png':'image/png','.jpg':'image/jpeg'}
const srv=http.createServer((q,r)=>{let p=decodeURIComponent(q.url.split('?')[0]),root=app;if(p==='/app')p='/app.html';if(p.startsWith('/film/')){root=here;p=p.slice(5)}
 if(p==='/film.html'){r.writeHead(200,{'content-type':'text/html'});return r.end(fs.readFileSync(path.join(here,'film.html'),'utf8').replace('__ART__',JSON.stringify(ART)).replace('__DAY__',JSON.stringify(DAY)).replace('__W__',W).replace('__H__',H).replace('__R__',R).replace('__TICKS__',JSON.stringify(TICKS)))}
 const f=path.join(root,p);if(!f.startsWith(root)||!fs.existsSync(f)||fs.statSync(f).isDirectory()){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':MIME[path.extname(f)]||'application/octet-stream'});fs.createReadStream(f).pipe(r)}).listen(0,'127.0.0.1');await new Promise(r=>srv.on('listening',r))
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'tk-')),ch=spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--remote-debugging-port=0','--user-data-dir='+dir,'--hide-scrollbars','--no-first-run','--force-color-profile=srgb','about:blank'],{stdio:['ignore','ignore','pipe']})
const s=new WebSocket(await new Promise(r=>{let b='';ch.stderr.on('data',d=>{b+=d;const m=b.match(/ws:\/\/\S+/);m&&r(m[0])})}));await new Promise(r=>s.onopen=r)
let n=0;const w=new Map();s.onmessage=e=>{const m=JSON.parse(e.data);if(w.has(m.id)){const [a,b]=w.get(m.id);w.delete(m.id);m.error?b(new Error(m.error.message)):a(m.result)}}
const raw=(method,params={},sessionId)=>new Promise((a,b)=>{w.set(++n,[a,b]);s.send(JSON.stringify({id:n,method,params,sessionId}))})
// a page whose Date, timers and animations only move when we say so; the landing's own autoplay is left out, the film drives
const CLOCK=start=>`(()=>{let now=${start};const D=Date;class F extends D{constructor(...a){a.length?super(...a):super(now)}static now(){return now}};window.Date=F;let q=[],t=[],id=0;window.requestAnimationFrame=f=>(q.push(f),++id);
 window.setInterval=(f,ms)=>{if(![120,2600,3200].includes(ms))t.push({f,ms:ms||16,at:now+(ms||16),id:++id});return id};window.clearInterval=i=>{t=t.filter(x=>x.id!==i)};const born=new WeakMap();
 window.__to=v=>{for(;;){const k=t.filter(x=>x.at<=v).sort((a,b)=>a.at-b.at)[0];if(!k)break;now=k.at;k.at+=k.ms;k.f()}now=v;const r=q;q=[];r.forEach(f=>f(now));document.getAnimations().forEach(a=>{if(!born.has(a))born.set(a,now);a.pause();a.currentTime=now-born.get(a)})}})()`
async function page(url,{start,dark,w:pw,h:ph}){
 const {targetId}=await raw('Target.createTarget',{url:'about:blank'}),{sessionId}=await raw('Target.attachToTarget',{targetId,flatten:true}),c=(m,p)=>raw(m,p,sessionId)
 await c('Page.enable');await c('Emulation.setDeviceMetricsOverride',{width:pw,height:ph,deviceScaleFactor:1,mobile:false});await c('Emulation.setEmulatedMedia',{features:[{name:'prefers-color-scheme',value:dark?'dark':'light'}]})
 await c('Emulation.setTimezoneOverride',{timezoneId:'America/Vancouver'});if(start)await c('Page.addScriptToEvaluateOnNewDocument',{source:CLOCK(start)})
 await c('Page.navigate',{url:`http://127.0.0.1:${srv.address().port}/${url}`});await new Promise(r=>setTimeout(r,900))
 const ev=async e=>{const r=await c('Runtime.evaluate',{expression:e,awaitPromise:true,returnByValue:true});if(r.exceptionDetails)throw new Error(r.exceptionDetails.exception?.description+' in '+e);return r.result.value}
 return {ev,close:()=>raw('Target.closeTarget',{targetId}),shot:async v=>Buffer.from((await c('Page.captureScreenshot',{format:'png',optimizeForSpeed:true,...(v&&{clip:{...v,scale:W/v.width}})})).data,'base64')}}
const film=await page('film/film.html',{w:W,h:H});await film.ev('window.ready.then(()=>1)')
let cur,pg,dial
async function frame(t){
 const a=APP.find(x=>t>=x.t-1e-6&&t<x.e-1e-6);if(!a){await film.ev(`draw(${t})`);return film.shot()}
 if(cur!==a){await pg?.close();cur=a;pg=await page(a.url,{start:DAY0+a.t*1000-50,dark:a.dark,w:CW,h:a.h||CH});a.done=0
  if(a.init)await pg.ev(a.init);await pg.ev(`__to(${DAY0+a.t*1000-20})`);dial=a.dial&&await pg.ev(box(...a.dial))}
 const p=(t-a.t)/(a.e-a.t);for(const [at,js] of (a.at||[]).slice(a.done))if(p>=at){await pg.ev(js);a.done++}
 await pg.ev(`__to(${DAY0+t*1000})`);if(a.each)await pg.ev(a.each(p));return pg.shot(a.cam(p,dial))}
try{
 const st=arg('still');if(st){for(const t of st.split(',').map(Number))fs.writeFileSync(path.join(OUT,String(t.toFixed(3)).padStart(6,'0')+'.png'),await frame(t))}
 else{const a=+arg('from',0),b=+arg('to',END),enc=spawn('ffmpeg',['-v','error','-y','-f','image2pipe','-framerate',FPS,'-c:v','png','-i','-','-ss',a,'-i',path.join(here,'music.m4a'),'-map','0:v','-map','1:a','-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:v','libx264','-preset','slow','-crf','17','-c:a','aac','-b:a','192k','-t',b-a,'-movflags','+faststart',OUT],{stdio:['pipe','inherit','inherit']}),done=new Promise(r=>enc.on('close',r))
  for(let i=Math.round(a*FPS);i<Math.round(b*FPS);i++){if(!enc.stdin.write(await frame(i/FPS)))await new Promise(r=>enc.stdin.once('drain',r));if(i%300===0)console.log(i/FPS+' s')}
  enc.stdin.end();if(await done)throw new Error('ffmpeg failed');console.log('film ->',OUT)}
}finally{s.close();ch.kill();srv.close();setTimeout(()=>fs.rmSync(dir,{recursive:true,force:true}),500)}
