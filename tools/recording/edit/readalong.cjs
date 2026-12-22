const fs=require('fs')
const track=require('./read.json')
const html=`<!doctype html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>TypeSec from scratch · Read along</title>
<style>
*{box-sizing:border-box}html{color-scheme:dark;background:#061e2b;color:#fcfcf8;font:16px/1.42 -apple-system,BlinkMacSystemFont,Arial,sans-serif}
body{margin:0 auto;max-width:1580px;padding:clamp(16px,3vw,52px)}
header,summary,nav,footer,.line{display:flex;align-items:center;justify-content:space-between;gap:16px}
header{padding-bottom:22px;border-bottom:1px solid #2b4c5c}
h1{font:600 clamp(25px,3.35vw,52px)/1.16 Georgia,serif;margin:3px 0 0;letter-spacing:-.03em}
b,.lab{font-weight:650;color:#ffbf45;font-size:.76rem;text-transform:uppercase;letter-spacing:.13em}
#counter,time{font-family:Menlo,monospace;font-variant-numeric:tabular-nums}
#counter{font-size:clamp(18px,2.1vw,34px)}
main{padding-top:1.6rem;display:grid;grid-template-columns:minmax(334px,1fr) minmax(362px,1.05fr);gap:clamp(1.25rem,3vw,56px);align-items:start}
.frame{position:relative;display:grid;place-items:center;border:1px solid #2b5263;overflow:hidden;border-radius:.7rem;background:#03293c}
video{display:block;width:100%;aspect-ratio:16/9}
#count{display:grid;place-items:center;position:absolute;inset:0;background:#03293ccd;font-size:clamp(54px,7vw,120px);color:#ffbf45;font-weight:700;}
#count:empty{display:none}#seek{display:block;width:100%;margin:16px 0;accent-color:#ffbf45;cursor:pointer}
button,select{font:inherit;border:1px solid #527082;border-radius:8px;background:#0d3344;color:#fff;padding:.65em .9em;cursor:pointer}
button:hover,select:hover{border-color:#ffbf45}
:focus-visible{outline:3px solid #ffbf45;outline-offset:4px}
nav{flex-wrap:wrap;gap:8px;justify-content:flex-start}
#toggle{background:#ffbf45;color:#052b3a;font-weight:650;border-color:#ffbf45}
#section{display:block;width:100%;margin-top:15px}
#words{font:clamp(1.7rem,2.85vw,3.3rem)/1.21 Georgia,serif;letter-spacing:-.016em;min-height:5em;margin:14px 0 16px}
#following{color:#b7d1dd;font:clamp(1.14rem,1.74vw,1.95rem)/1.31 Georgia,serif;min-height:4em;margin-top:.65em}
.line{flex-wrap:wrap;border-bottom:1px solid #306071;padding-bottom:11px}
time{color:#d1e6ee;font-size:.92rem}footer{border-top:1px solid #2b4c5c;padding:18px 0;margin-top:1.45rem;color:#b8d3dd;font-size:.93rem;flex-wrap:wrap}a{color:#ffcc72}
.key{color:#d6e7ee;font-size:.91rem;margin-top:.86rem}
#error{color:#ffce72}
@media(max-width:785px){main{grid-template-columns:1fr}#words{min-height:auto}video{max-height:35vh}header{flex-wrap:wrap}#following{min-height:auto}}
</style></head>
<body>
<header><div><b>Vox 0.7.1 &nbsp; / &nbsp; Voice-over</b><h1>TypeSec from scratch</h1></div><div id="counter">00:00.0</div></header>
<main>
<div>
 <div class="frame"><video id="film" preload="auto" playsinline muted src="TypeSec - voiceover master.mp4"></video><div id="count"></div></div>
 <input type="range" id="seek" aria-label="Time in seconds" value="0" step="0.1" min="0" max="${track.at(-1).end}">
 <nav><button id="toggle">Start in 3 s</button><button id="prev">Previous</button><button id="next">Next</button><button id="reset">Restart</button></nav>
 <select aria-label="Jump to a chapter" id="section">${track.map((s,i)=>'<option value="'+i+'">'+s.no+' &nbsp; '+s.title+'</option>').join('')}</select>
 <div class="key">Space to start or pause. Use ← and → to move one line.</div>
 <div id="error" role="alert"></div>
</div>
<div>
 <div class="line"><b id="mark"></b><time id="at"></time></div>
 <p id="words"></p>
 <div class="lab">Up next</div><p id="following"></p>
</div>
</main>
<footer><span>Record your voice in a separate app. This page plays the silent master and never uses your microphone.</span>
<a href="Recording script.pdf">Printable script</a></footer>
<script>
const track=${JSON.stringify(track)}
const cues=track.flatMap((s,group)=>s.lines.map(c=>({...c,group})))
const id=x=>document.getElementById(x)
const video=id('film'),seek=id('seek'),btn=id('toggle'),sec=id('section')
const pad=x=>String(x).padStart(2,'0')
let k=-1, count=null, handle=0
function tick(){
 cancelAnimationFrame(handle)
 const t=video.currentTime
 const n=Math.max(0,cues.findLastIndex(c=>c.t<=t+.008))
 if(n!==k){
   k=n;const line=cues[k]
   id('mark').textContent='Cue '+line.n+' / '+cues.length
   id('at').textContent=line.at
   id('words').textContent=line.spoken
   id('following').textContent=cues[k+1]?.spoken??'Hold for the end of the film.'
   sec.value=String(line.group)
 }
 const tenths=Math.floor(t*10)
 id('counter').textContent=pad(Math.floor(tenths/600))+':'+pad(Math.floor(tenths/10)%60)+'.'+tenths%10
 if(document.activeElement!==seek||!seek.matches(':active'))seek.value=t
 if(!video.paused)handle=requestAnimationFrame(tick)
}
function stop(){
 clearInterval(count);count=null;id('count').textContent='';video.pause()
 btn.textContent=video.currentTime?'Resume':'Start in 3 s'
}
function play(){
 if(video.ended)jump(0)
 btn.textContent='Pause'
 video.play().catch(()=>{stop();id('error').textContent='Open this page in a browser with the voiceover master in the same folder.'})
}
function toggle(){
 if(count||!video.paused){stop();return}
 if(video.currentTime>0&&!video.ended){play();return}
 jump(0);let left=3;id('count').textContent=left;btn.textContent='Cancel'
 count=setInterval(()=>{if(--left===0){clearInterval(count);count=null;id('count').textContent='';play()}else{id('count').textContent=left}},1000)
}
function jump(t){
 const running=!video.paused;stop();video.currentTime=t;tick()
 btn.textContent=t?'Resume':'Start in 3 s'
 if(running)play()
}
const step=d=>jump(cues[Math.max(0,Math.min(k+d,cues.length-1))].t)
btn.onclick=toggle;id('prev').onclick=()=>step(-1);id('next').onclick=()=>step(1);id('reset').onclick=()=>{stop();jump(0)}
sec.onchange=()=>jump(track[Number(sec.value)].start)
seek.oninput=()=>jump(Number(seek.value))
video.onplaying=tick
video.onended=()=>{stop();btn.textContent='Start in 3 s'}
video.onerror=()=>id('error').textContent='Keep TypeSec - voiceover master.mp4 beside this page and open it in a browser.'
window.addEventListener('keydown',e=>{
 if(e.target.matches('select,input')||e.altKey||e.metaKey||e.ctrlKey||e.repeat)return
 const action={Space:toggle,ArrowRight:()=>step(1),ArrowLeft:()=>step(-1)}[e.code]
 if(action){e.preventDefault();action()}
})
tick()
</script></body></html>`
fs.writeFileSync("deliver/Read along.html",html)

