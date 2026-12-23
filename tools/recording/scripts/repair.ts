import {main, roll, log, assert, type Point} from '../film.ts'

main(async id=>{const {p,text,pause,snap,match,move,click,hide,finish}=await roll(id,false,1180);
await snap('V302');await move([116,529],.5);await pause(1.25);await move([451,529],.75);await pause(.4);await move([372,238],.6);await pause(.6)
await click(p.locator('.part.panel a[aria-label="Hide Panel"]:visible').first());hide();await pause(.5)
await p.mouse.move(860,218);await p.mouse.wheel(0,-800);await pause(.95);
const lens=p.locator('.codelens-decoration a').filter({hasText:'Verify search'}).first()
const verify=async ()=>{await match('Verify search',43000);await pause(.28);await click(lens);hide()}
const result=async (label: string)=>{await match("Verified search",80000);await pause(.98);await snap(label);log((await text()).slice(0,512))}

const word=async(line: string,word: string): Promise<Point>=>{
 const pos=await p.evaluate(({line,word})=>{const edit=Array.from(document.querySelectorAll<HTMLElement>('.view-line')).find(v=>v.innerText.replace(/\u00a0/g,' ').includes(line));if(!edit)throw Error("Line missing "+line);
 const walker=document.createTreeWalker(edit,NodeFilter.SHOW_TEXT);let node: Node | null;
 while(node=walker.nextNode()) {let which=node.nodeValue!.lastIndexOf(word);if(which<0)continue;
 const r=document.createRange();r.setStart(node,which);r.setEnd(node,which+word.length);const b=r.getBoundingClientRect();return [b.x+b.width/2,b.y+b.height/2] as [number,number]}
 },{line,word});assert(pos);return pos
}
const replace=async(line: string,from: string,to: string)=>{const xy=await word(line,from);log('replacing',xy,from,to);await move(xy);await p.mouse.dblclick(...xy,{delay:50});hide();await pause(.5);await snap("selected");await p.keyboard.type(to,{delay:133});await pause(.65);await snap("edited")}
await replace('disclosure within true','true','false')
await pause(1.25);await verify();await result('repaired');
await p.mouse.move(941,188);await pause(1.2);await snap('clean')
await finish()
})
