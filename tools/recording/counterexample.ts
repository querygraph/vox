// Off camera: the volume example with 99 in place of the last 100, for the still.
import {begin, wait} from './connect.ts'

const c=await begin();await c.size(1100,550,1920/1100);const p=c.p;
await c.dev.send('Emulation.setFocusEmulationEnabled',{enabled:true});
const cmd=async(s: string,ms=900)=>{await p.keyboard.press('F1');await wait(500);await p.keyboard.insertText(s);await wait(700);await p.keyboard.press('Enter');await wait(ms)};
await cmd('File: Revert File');await cmd('View: Close All Editors');await cmd('Vox: Open Volume Example',3000);
await p.waitForFunction(()=>document.body.innerText.includes('Verify limit'),null,{timeout:60000});await wait(4000);
const line=p.locator('.view-line').filter({hasText:/then.100.else.level/}).first();
const b=await line.evaluate(e=>{const w=document.createTreeWalker(e,NodeFilter.SHOW_TEXT);let n: Node | null,r0: DOMRect | undefined;while(n=w.nextNode()){const i=n.nodeValue!.lastIndexOf('100');if(i<0)continue;const r=document.createRange();r.setStart(n,i);r.setEnd(n,i+3);r0=r.getBoundingClientRect()}if(!r0)throw Error('No such text');return [r0.x+r0.width/2,r0.y+r0.height/2] as const});
await p.mouse.dblclick(...b);await wait(300);await p.keyboard.type('99',{delay:60});await wait(6000);
await p.locator('.codelens-decoration a').filter({hasText:'Verify limit'}).first().click();
await p.waitForFunction(()=>document.body.innerText.includes('V110')||document.body.innerText.includes('Counterexample'),null,{timeout:80000});await wait(1500);
await cmd('Notifications: Clear All Notifications');await cmd('View: Close Primary Side Bar');await cmd('Problems: Focus on Problems View');
const row=p.locator('.part.panel .monaco-list-row').first();await row.dblclick();await wait(1000);await p.mouse.move(900,250);await wait(700);
await c.screenshot('counterexample');process.exit(0)
