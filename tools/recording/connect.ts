import fs from 'node:fs'
import {chromium} from 'playwright'

export const home=fs.readFileSync("workspace-root","utf8").trim();
export const wait=(ms: number)=>new Promise<void>(ok=>setTimeout(ok,ms));
export const log=console.log;
export const port=fs.readFileSync(home+'/profile/DevToolsActivePort','utf8').split('\n')[0];
export async function begin(){
const browser=await chromium.connectOverCDP('http://127.0.0.1:'+port,{timeout:8000,noDefaults:true});
const context=browser.contexts()[0];
const p=context.pages().find(o=>/workbench.*html/.test(o.url()))||context.pages()[0];
p.setDefaultTimeout(5000)
const dev=await context.newCDPSession(p);
const screenshot=async (id='check')=>{
 const r=await dev.send('Page.captureScreenshot',{format:'png',fromSurface:true,optimizeForSpeed:false});
 fs.writeFileSync(id+'.png', Buffer.from(r.data,'base64'));
};
const size=async (w=1200,h=600,scale=1.6)=>{await dev.send('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:scale,mobile:false});await wait(500)}
const contents=async ()=>await p.evaluate(()=>document.body.innerText);
const key=async (k: string)=>p.keyboard.press(k), type=async (s: string,delay=36)=>p.keyboard.type(s,{delay});
const action=async(title: string,run=true)=>{await key('F1');await wait(330);await type(title);await wait(500);if(run)await key('Enter')};
return {browser,context,dev,p,screenshot,size,contents,key,type,action}
}
