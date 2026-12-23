import type {Page} from 'playwright'
import {port} from './connect.ts'
import type {Point} from './film.ts'

export async function openBoard(p: Page){
 const listing=await (await fetch('http://127.0.0.1:'+port+'/json/list')).json();
 const app=listing.find((e: {type: string,url: string})=>e.type==='iframe'&&e.url.startsWith('vscode-webview:'));
 if(!app)throw Error("Open the TypeSec panel");
 const box=await p.locator('iframe').first().boundingBox()
 if(!box)throw Error("The TypeSec panel is not on screen")
 const sock=new WebSocket(app.webSocketDebuggerUrl)
 await new Promise<unknown>((yes,no)=>{sock.onopen=yes;sock.onerror=no})
 let num=0
 const rpc=async (method: string,params={})=>new Promise<any>((res,rej)=>{
    const id=++num
    const r=(e: MessageEvent)=>{const msg=JSON.parse(e.data);if(msg.id===id){sock.removeEventListener('message',r);if(msg.error)rej(msg.error);else res(msg.result)}}
    sock.addEventListener('message',r);sock.send(JSON.stringify({id,method,params}))
 })
 const frame=(await rpc("Page.getFrameTree")).frameTree.childFrames.at(-1).frame.id;
 const ctx=await rpc('Page.createIsolatedWorld',{frameId:frame,worldName:'vox-recording'});
 const read=async(expression: string)=>{const r=await rpc("Runtime.evaluate",{expression,contextId:ctx.executionContextId,returnByValue:true});if(r.exceptionDetails) throw Error(r.exceptionDetails.text);return r.result.value};
 const toc=async(): Promise<[string,number,number,number][]>=>await read('Array.from(document.querySelectorAll("a,h2,summary,pre,article,.scope"), v=>{const b=v.getBoundingClientRect();return [v.textContent.trim().slice(0,45),Math.round(b.x+b.width/2),Math.round(b.y+b.height/2),Math.round(b.y)]})');
 const target=async (name: string,top=false): Promise<Point>=>{
   const r=(await toc()).find(v=>v[0].startsWith(name));if(!r)throw Error("Unknown link "+name);
   return [r[1]+box.x,(top?r[3]:r[2])+box.y]
 };
 const scroll=async (name: string,y=32)=>{
   const row=(await toc()).find(v=>v[0].startsWith(name));if(!row)throw Error("Missing section "+name);
   const delta=row[3]-y;
   await p.mouse.move(box.x+box.width-35,box.y+box.height/2)
   const steps=18;
   let done=0;
   for(let t=1;t<=steps;t++){let k=Math.round(delta*(.5-.5*Math.cos(Math.PI*t/steps)));await p.mouse.wheel(0,k-done);done=k;await new Promise(ok=>setTimeout(ok,36))}
   await new Promise(ok=>setTimeout(ok,330))
 };
 return {read,toc,target,scroll,box,close:()=>sock.close()}
}
