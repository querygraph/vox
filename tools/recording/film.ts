import assert from 'node:assert/strict'
import fs from 'node:fs'
import {chromium} from 'playwright'
import type {Browser, BrowserContext, CDPSession, Locator, Page} from 'playwright'
import {begin, home, log, wait} from './connect.ts'

export {assert, fs, home, log}
export type Point=[number,number]
const clock=()=>Date.now()/1000;
const arg=process.argv[2];
export async function roll(id: string,web=false,wide=1100){
    let p: Page,dev: CDPSession,local: Browser | undefined,context: BrowserContext;
    if(web){
        local=await chromium.launch({headless:true});
        context=await local.newContext({acceptDownloads:true,viewport:{width:wide,height:wide/2},deviceScaleFactor:1920/wide,colorScheme:'light'});
        p=await context.newPage();
        dev=await context.newCDPSession(p)
        await p.goto("https://querygraph.github.io/vox/",{waitUntil:"networkidle"})
        await p.evaluate(()=>document.fonts.ready);
    }else {
        let code=await begin();
        ({p,dev,context}=code)
        await code.size(wide,wide/2,1920/wide)
        await dev.send('Emulation.setFocusEmulationEnabled',{enabled:true})
    }
    fs.mkdirSync('cuts',{recursive:true});
    const folder="cuts/"+id;
    fs.mkdirSync(folder);
    let sequence=0, t0=clock();
    const out=fs.openSync(folder+"/frames.jsonl","w");
    function record(type: string,x={},ts=clock()){fs.writeSync(out,JSON.stringify({type,t:+(ts-t0).toFixed(4),...x})+"\n")}
    function mark(label: string){log(id,+(clock()-t0).toFixed(1),label);record('marker',{label})}
    dev.on('Page.screencastFrame',({sessionId,data,metadata})=>{
        dev.send('Page.screencastFrameAck',{sessionId}).catch(()=>{});
        if (!data) return;
        const name=String(sequence++).padStart(5,'0')+'.png'
        fs.writeFileSync(folder+'/'+name,Buffer.from(data,'base64'));
        record("frame",{name},metadata.timestamp||clock())
    });
    const snap=async(label: string)=>{
        const r=await dev.send("Page.captureScreenshot",{format:"png",fromSurface:true});
        fs.writeFileSync(folder+'/'+label+'.png',Buffer.from(r.data,'base64'));
        record('snap',{name:label+'.png'});mark(label)
    }
    const pause=(s: number)=>wait(Math.round(s*1000))
    const text=()=>p.evaluate(()=>document.body.innerText)
    const key=async (k: string)=>{record('key',{k});await p.keyboard.press(k)}
    const paste=async (s: string)=>{await p.keyboard.insertText(s)}
    const type=async (s: string,ms=68)=>{for(let c of s){await paste(c);await wait(ms)}}
    const command=async(title: string,shot?: string,go=true)=>{
        await key("F1");await wait(510)
        await type(title)
        await wait(490)
        log((await text()).split('Results').at(-1)!.slice(0,145))
        if(shot)await snap(shot)
        if(go){await pause(.6);await key("Enter");await wait(440)}
    }
    const center=async (target: Locator): Promise<Point>=>{let bb=await target.boundingBox();assert(bb,'Missing element');return [bb.x+bb.width/2,bb.y+bb.height/2]};
    const move=async (target: Locator | Point,s=.6)=>{
        const [x,y]=Array.isArray(target)?target:await center(target);
        await p.mouse.move(x,y);
        record("move",{x:x*1920/wide,y:y*1920/wide,seconds:s});
        await pause(s)
    }
    const click=async(target: Locator | Point,s=.6)=>{
        await move(target,s)
        record("click");await p.mouse.down();await wait(80);await p.mouse.up();await wait(310);
    }
    const hide=()=>record('hide')
    const match=async(s: string,ms=14000)=>{await p.waitForFunction(s=>document.body.innerText.includes(s),s,{timeout:ms});await wait(240)}
    const finish=async()=>{await wait(380);mark('stop');await dev.send('Page.stopScreencast').catch(()=>{});await wait(200);log(sequence+' frames');if(local)await local.close()}
    await dev.send("Page.startScreencast",{format:'png',everyNthFrame:1,maxWidth:1920,maxHeight:960})
    await pause(.45);await snap('start')
    return {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}
}
export async function main(fn: (id: string)=>Promise<void>){
 try{await fn(arg);process.exit(0)}catch(e){console.error(e);process.exit(1)}
}
