// Off camera: node off.ts key:Meta+j "cmd:View: Close All" wait:2 type:text
import {begin, wait} from './connect.ts'

const c=await begin();await c.size(1100,550,1920/1100);const p=c.p;
await c.dev.send('Emulation.setFocusEmulationEnabled',{enabled:true});
for(const a of process.argv.slice(2)){const i=a.indexOf(':'),k=a.slice(0,i),v=a.slice(i+1);
if(k==='key')await p.keyboard.press(v);if(k==='wait')await wait(Number(v)*1000);if(k==='type')await p.keyboard.insertText(v);
if(k==='cmd'){await p.keyboard.press('F1');await wait(500);await p.keyboard.insertText(v);await wait(700);await p.keyboard.press('Enter')}await wait(400)}
await c.screenshot('look');console.log((await c.contents()).slice(0,700));process.exit(0)
