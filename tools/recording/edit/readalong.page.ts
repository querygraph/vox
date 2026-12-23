// Runs in the teleprompter page. readalong.ts puts the script, as `track`, in front of it
// and leaves out these first lines.
import type {Chapter} from './script.ts'
declare const track: Chapter[]

const cues=track.flatMap((s,group)=>s.lines.map(c=>({...c,group})))
const id=<E extends HTMLElement=HTMLElement>(x: string)=>document.getElementById(x) as E
const video=id<HTMLVideoElement>('film'),seek=id<HTMLInputElement>('seek'),btn=id('toggle'),sec=id<HTMLSelectElement>('section')
const pad=(x: number)=>String(x).padStart(2,'0')
let k=-1, count: number | undefined, handle=0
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
 if(document.activeElement!==seek||!seek.matches(':active'))seek.value=String(t)
 if(!video.paused)handle=requestAnimationFrame(tick)
}
function stop(){
 clearInterval(count);count=undefined;id('count').textContent='';video.pause()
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
 jump(0);let left=3;id('count').textContent=String(left);btn.textContent='Cancel'
 count=window.setInterval(()=>{if(--left===0){clearInterval(count);count=undefined;id('count').textContent='';play()}else{id('count').textContent=String(left)}},1000)
}
function jump(t: number){
 const running=!video.paused;stop();video.currentTime=t;tick()
 btn.textContent=t?'Resume':'Start in 3 s'
 if(running)play()
}
const step=(d: number)=>jump(cues[Math.max(0,Math.min(k+d,cues.length-1))].t)
btn.onclick=toggle;id('prev').onclick=()=>step(-1);id('next').onclick=()=>step(1);id('reset').onclick=()=>{stop();jump(0)}
sec.onchange=()=>jump(track[Number(sec.value)].start)
seek.oninput=()=>jump(Number(seek.value))
video.onplaying=tick
video.onended=()=>{stop();btn.textContent='Start in 3 s'}
video.onerror=()=>id('error').textContent='Keep TypeSec - voiceover master.mp4 beside this page and open it in a browser.'
window.addEventListener('keydown',e=>{
 if((e.target as Element).matches('select,input')||e.altKey||e.metaKey||e.ctrlKey||e.repeat)return
 const actions: Record<string,()=>void>={Space:toggle,ArrowRight:()=>step(1),ArrowLeft:()=>step(-1)}
 const action=actions[e.code]
 if(action){e.preventDefault();action()}
})
tick()
