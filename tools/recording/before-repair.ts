// Off camera, before the repair take: a failed check with only Problems showing.
import {begin, wait} from './connect.ts'

const c=await begin();await c.size(1220,610,1920/1220);const p=c.p;
await c.dev.send('Emulation.setFocusEmulationEnabled',{enabled:true});
const cmd=async(s: string,ms=900)=>{await p.keyboard.press('F1');await wait(500);await p.keyboard.insertText(s);await wait(700);await p.keyboard.press('Enter');await wait(ms)};
const has=(s: string,ms: number)=>p.waitForFunction(s=>document.body.innerText.includes(s),s,{timeout:ms});
await cmd('File: Revert File');await cmd('Terminal: Kill All Terminals');await cmd('View: Close All Editors');
await cmd('Vox: Run TypeSec Demo');
for(let i=0;i<150;i++){const t=(await Promise.all(p.frames().slice(1).map(f=>f.evaluate(()=>document.body.innerText).catch(()=>'')))).join('');if(t.includes('All 11 examples passed'))break;await wait(1500)}
await cmd('Vox: Open TypeSec Policy',2500);await has('Verify search',60000);await wait(9000);
await cmd('Notifications: Clear All Notifications');
const line=p.locator('.view-line').filter({hasText:/disclosure.within.false/}).first();
const b=await line.evaluate(e=>{const w=document.createTreeWalker(e,NodeFilter.SHOW_TEXT);let n: Node | null;while(n=w.nextNode()){const i=n.nodeValue!.lastIndexOf('false');if(i<0)continue;const r=document.createRange();r.setStart(n,i);r.setEnd(n,i+5);const q=r.getBoundingClientRect();return [q.x+q.width/2,q.y+q.height/2] as const}throw Error('No such text')});
await p.mouse.dblclick(...b);await wait(300);await p.keyboard.type('true',{delay:60});await wait(6000);
await p.locator('.codelens-decoration a').filter({hasText:'Verify search'}).first().click();
await has('Check incomplete',80000);await wait(1500);
await cmd('Notifications: Clear All Notifications');
await cmd('View: Close Primary Side Bar');
await cmd('Problems: Focus on Problems View');await cmd('Problems: View as Table');
await p.locator('.part.panel .monaco-table .monaco-list-row, .part.panel .monaco-list-row').first().click();await wait(700);
await c.screenshot('look');console.log((await c.contents()).slice(-400));process.exit(0)
