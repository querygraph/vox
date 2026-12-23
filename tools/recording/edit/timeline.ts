import assert from 'node:assert/strict'
import cp from 'node:child_process'
import fs from 'node:fs'
import type {Chapter, Cue, Shot} from './script.ts'

/** A line of frames.jsonl. */
interface Frame {type: string, t: number, name: string, x: number, y: number, seconds: number}
interface Point {x: number, y: number}
type Section=[short: string,title: string,tip: string,lines: [number,string,Shot][]]

const sections: Section[]=JSON.parse(fs.readFileSync("edit/lesson.json",'utf8'))
const pad=(n: number)=>String(n).padStart(2,'0')
const time=(t: number,kind='short')=>{
 const v=Math.round(t*1000),m=Math.floor(v/60000)
 const clock=pad(m%60)+":"+pad(Math.floor(v/1000)%60)
 if(kind==='short')return clock
 if(kind==='ass')return Math.floor(m/60)+":"+clock+"."+pad(Math.floor((v%1000)/10))
 return pad(Math.floor(m/60))+":"+clock+(kind==='srt'?',':'.')+String(v%1000).padStart(3,'0')
}
const save=(p: string,s: string)=>fs.writeFileSync(p,s)
const banner=String.raw
const head=banner `[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080
ScaledBorderAndShadow: yes
WrapStyle: 2
YCbCr Matrix: TV.709

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Caption,AvenirNext-DemiBold,46,&H00FFFFFF,&H00FFFFFF,&H003C2903,&H003C2903,-1,0,0,0,100,100,0,0,1,0,0,5,0,0,0,1
Style: Section,AvenirNext-DemiBold,32,&H00FFFFFF,&H00FFFFFF,&H003C2903,&H003C2903,-1,0,0,0,100,100,0,0,1,0,0,4,0,0,0,1
Style: Number,AvenirNext-DemiBold,24,&H0044BFFF,&H00FFFFFF,&H003C2903,&H003C2903,-1,0,0,0,100,100,2,0,1,0,0,4,0,0,0,1
Style: Tip,Menlo,25,&H00EBDACA,&H00FFFFFF,&H003C2903,&H003C2903,0,0,0,0,100,100,0,0,1,0,0,6,0,0,0,1
Style: Draw,Arial,40,&H0044BFFF,&H00FFFFFF,&H00120C04,&H003C2903,0,0,0,0,100,100,0,0,1,0,0,7,0,0,0,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
`
const evt=(t: number,u: number,style: string,body: string,layer=2)=>'Dialogue: '+layer+','+time(t,'ass')+','+time(u,'ass')+','+style+',,0,0,0,,'+body+'\n'
let base=head,subs=head,srt="",vtt='WEBVTT\n\n',meta=';FFMETADATA1\ntitle=TypeSec from scratch in VS Code\nartist=QueryGraph\n'
let js: Chapter[]=[], rows: Cue[]=[], presets: Record<string,Frame[]>={}, cursor: string[]=[], t=0
const fps=30, inFrames=(t: number)=>Math.round(t*fps)
function take(name: string){
 if(!presets[name])presets[name]=fs.readFileSync('cuts/'+name+'/frames.jsonl','utf8').trim().split('\n').map((l): Frame=>JSON.parse(l)).sort((a,b)=>a.t-b.t)
 return presets[name]
}
const kept=new Map<number,string>()
function insert(frame: number,path: string){
 if(!fs.existsSync(path))throw Error(path)
 kept.set(frame,path)
}
function use(shot: string,t: number,secs: number){
 const [name,clip]=shot.split(':'),first=inFrames(t),stop=first+inFrames(secs)
 if(!clip)return insert(first,'edit/'+name+'.png')
 const src='cuts/'+name+'/'
 if(!clip.includes('-')||!/^\d/.test(clip))return insert(first,src+clip+'.png')
 const [a,b]=clip.split('-').map(Number), list=take(name)
 assert(b>a && b<=list.at(-1)!.t+.35,shot)
 let start=list.findLast(r=>(r.type==='frame'||r.type==='snap')&&r.t<=a+.005)
 if(!start)start=list.find(r=>r.type==='frame')
 insert(first,src+start!.name)
 const convert=(x: number)=>t+(x-a)*secs/(b-a)
 let last: Point | null=null,pts: [number,Point | null][]=[]
 for(let i=0;i<list.length;i++){
    let r=list[i]
    if(r.t>b)break
    if(r.type==='move'){
        const p={x:Math.round(r.x),y:Math.round(r.y)}
        const from: Point=last||{x:p.x+28,y:p.y+22}
        const m0=convert(r.t),m1=convert(r.t+r.seconds)
        if(!last)pts.push([m0,from])
        if(last)pts.push([m0,last])
        pts.push([m1,p]);last=p
    }
    if(r.type==='hide'&&last){pts.push([convert(r.t),last],[convert(r.t),null]);last=null}
    if(r.t<a)continue
    if(r.type==='click'&&last){
       let when=convert(r.t)
       cursor.push(evt(when,Math.min(t+secs,when+.42),'Draw','{\\an5\\pos('+last.x+','+last.y+')\\p1\\fscx36\\fscy36\\alpha&H62&\\t(0,400,\\fscx112\\fscy112\\alpha&HFF&)}m 0 28 b 0 13 13 0 28 0 b 43 0 56 13 56 28 b 56 43 43 56 28 56 b 13 56 0 43 0 28',3))
    }
    if(r.type==='frame'||r.type==='snap')insert(Math.min(stop-1,Math.max(first,inFrames(convert(r.t)))),src+r.name)
 }
 if(last)pts.push([t+secs,last])
 for(let i=1;i<pts.length;i++){
    const [start,u]=pts[i-1],[end,v]=pts[i]
    if(!u||!v||end-start<.02||start>t+secs||end<t)continue
    const l=Math.max(start,t),r=Math.min(end,t+secs)
    if(r-l<.02)continue
    let place=(x: number,y: number,p: number)=>Math.round(x+(y-x)*Math.max(0,Math.min(1,(p-start)/(end-start))))
    let xy=[l,r].flatMap(p=>[place(u.x,v.x,p),place(u.y,v.y,p)]).join(',')
    cursor.push(evt(l,r,'Draw','{\\move('+xy+')\\p1\\bord2.2\\shad0.5}m 0 0 l 1 36 10 27 17 42 24 39 17 24 30 23 0 0',4))
 }
}
const pronounce=(s: string)=>s.replaceAll('V104','V one oh four').replaceAll('V103','V one oh three').replaceAll('V302','V three oh two').replaceAll('5.4.0+ox','five point four point zero plus ox').replaceAll('--typesec','double dash TypeSec').replaceAll('source_hidden','source hidden').replaceAll('contract_search','contract underscore search').replaceAll('InsertDenied','insert denied').replaceAll('x86-64','x eighty-six sixty-four').replaceAll('VSIX','V S I X').replaceAll('Vox: ', 'Vox, ').replaceAll('82','eighty-two')
for(const [ix,[short,title,tip,lines]] of sections.entries()){
 const begin=t
 const section: Chapter={start:t,no:pad(ix+1),short,title,tip,lines:[],end:t}
 for(let [len,s,shot] of lines){
  let start=t+.12,end=t+len-.16,cta=s.replaceAll('|','\n'),speech=pronounce(s.replaceAll('|',' '))
  if(t===0)start=.28
  const n=rows.length+1
  let caption=cta.split('\n')
  assert(caption.length<=2 && caption.every(x=>x.length<=46),s)
  let cps=cta.length/(end-start)
  if(cps>18.3)console.log('dense',n,cps.toFixed(1),s)
  srt+=n+'\n'+time(start,'srt')+' --> '+time(end,'srt')+'\n'+cta+'\n\n'
  vtt+=time(start,'vtt')+' --> '+time(end,'vtt')+'\n'+cta+'\n\n'
  subs+=evt(start,end,'Caption','{\\pos(960,1020)}'+s.replaceAll('|','\\N'))
  rows.push({n,at:time(t)+(t%1?".5":".0"),stamp:time(start,'srt'),t,end,spoken:speech,shot})
  section.lines.push(rows.at(-1)!)
  if(Array.isArray(shot)){
    let at=t
    for(let [d,clip] of shot){use(clip,at,d);at+=d}
    assert(Math.abs(at-t-len)<.0001)
  }else use(shot,t,len)
  t+=len
 }
 const no=section.no
 section.end=t
 js.push(section)
 base+=evt(begin,t,'Number','{\\pos(40,999)}VOX   /   '+no)
 base+=evt(begin,t,'Section','{\\pos(40,1041)}'+short)
 base+=evt(begin,t,'Tip','{\\pos(1874,1020)}'+tip)
 meta+='\n[CHAPTER]\nTIMEBASE=1/1000\nSTART='+begin*1000+'\nEND='+t*1000+'\ntitle='+title+'\n'
}
base+=evt(0,t,'Draw','{\\move(-1920,960,0,960)\\p1}m 0 0 l 1920 0 1920 4 0 4 0 0',0)
base+=cursor.join('')
const used=Array.from(kept.entries()).sort(([a],[b])=>a-b)
const total=inFrames(t)
let current='',dt=0,frames: [string,number][]=[]
function push(p: string,f: number){frames.push([p,f])}
for(let i=0;i<used.length;i++){
 const [tick,filename]=used[i]
 const next=i<used.length-1?used[i+1][0]:total
 const delay=next-tick
 if(filename===current){dt+=delay;continue}
 if(current)push(current,dt)
 current=filename;dt=delay
}
push(current,dt)
const sizeGroups: Record<string,string[]>={}
for(const p of new Set(frames.map(r=>r[0]))){
 const f=fs.openSync(p,'r');let buf=Buffer.alloc(26)
 fs.readSync(f,buf);fs.closeSync(f);
 const sz=buf.readUInt32BE(16)+'x'+buf.readUInt32BE(20)+(buf[25]===2?'-rgb':'')
 ;(sizeGroups[sz]??=[]).push(p)
}
const lookup: Record<string,string>={}
function concatRow(p: string,ticks?: number){return "file '../"+p+"'\noption framerate 30\n"+(ticks?'duration '+(ticks/fps).toFixed(8)+'\n':'')}
for(const [sz,nn] of Object.entries(sizeGroups)){
 console.log(sz,nn.length)
 if(sz==='1920x960')continue
 fs.mkdirSync('edit/'+sz,{recursive:true})
 const src='edit/'+sz+'.ffconcat'
 save(src,"ffconcat version 1.0\n"+nn.map(x=>concatRow(x,1)).join(''))
 const norm='edit/'+sz+'/uniform.txt'
 if(!fs.existsSync(norm)||fs.readFileSync(norm,'utf8')!==nn.join('\n')){
    cp.execFileSync('ffmpeg',['-v','error','-y','-f','concat','-safe','0','-i',src,'-vf',(sz.startsWith('1918x958')?'pad=1920:960:0:0:color=0x1f1f1f':'scale=1920:960:flags=lanczos')+',setsar=1,format=rgba','-fps_mode','passthrough','-threads','3','-compression_level','2','edit/'+sz+'/%05d.png'])
    save(norm,nn.join('\n'))
 }
 nn.forEach((x,i)=>{const out='edit/'+sz+'/'+String(i+1).padStart(5,'0')+'.png';assert(fs.existsSync(out),out);lookup[x]=out})
}
let manifest="ffconcat version 1.0\n"
assert(frames.reduce((n,[,d])=>n+d,0)===total)
for(let [file,duration] of frames)manifest+=concatRow(lookup[file]||file,duration)
manifest+=concatRow(lookup[current]||current)
save('edit/src.ffconcat',manifest)
save('edit/marks.ass',base)
save('edit/words.ass',subs)
save('edit/chapters.ffmeta',meta)
save('edit/read.json',JSON.stringify(js,null,2))
save('edit/frames',String(total))
save('deliver/TypeSec.srt',srt)
save('deliver/TypeSec.vtt',vtt)
let plain='', cues='# TypeSec from scratch in VS Code\n\nRead the lines in order. Start each at the time on its left. The captions use the exact spellings on screen. Leave a little air between cues.\n'
for(let s of js){
 cues+='\n## '+s.no+' · '+s.title+'\n\n'
 for(let c of s.lines){
  cues+='**'+c.at+'**  '+c.spoken+'\n\n'
  plain+=c.spoken+'\n\n'
 }
}
save('deliver/Read aloud.txt',plain.trim()+'\n')
save('deliver/Recording script.md',cues.trim()+'\n')
console.log('Runtime',t,'secs, frames',total,'cuts',frames.length,rows.length,'cues, words',plain.trim().split(/\s+/).length)
