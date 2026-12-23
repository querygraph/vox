import {main, roll, log, assert, type Point} from '../film.ts'

main(async id=>{const {p,text,pause,snap,match,move,click,hide,finish}=await roll(id,false,1180);
const lens=p.locator('.codelens-decoration a').filter({hasText:'Verify search'}).first()
const verify=async ()=>{await match('Verify search',43000);await pause(.28);await click(lens);hide()}
const word=async(line: string,word: string): Promise<Point>=>{
 const pos=await p.evaluate(({line,word})=>{const edit=Array.from(document.querySelectorAll<HTMLElement>('.view-line')).find(v=>v.innerText.replace(/\u00a0/g,' ').includes(line));if(!edit)throw Error("Line missing "+line);
 const walker=document.createTreeWalker(edit,NodeFilter.SHOW_TEXT);let node: Node | null;
 while(node=walker.nextNode()) {let which=node.nodeValue!.lastIndexOf(word);if(which<0)continue;
 const r=document.createRange();r.setStart(node,which);r.setEnd(node,which+word.length);const b=r.getBoundingClientRect();return [b.x+b.width/2,b.y+b.height/2] as [number,number]}
 },{line,word});assert(pos);return pos
}
const replace=async(line: string,from: string,to: string)=>{const xy=await word(line,from);log('replacing',xy,from,to);await move(xy);await p.mouse.dblclick(...xy,{delay:50});hide();await pause(.5);await snap("selected");await p.keyboard.type(to,{delay:133});await pause(.65);await snap("edited")}
await click([104,82]);hide();await pause(.64)
await p.mouse.move(304,250);await p.mouse.down();await p.mouse.move(368,250,{steps:14});await p.mouse.up();await p.mouse.move(1024,441);await pause(1.1);await snap("scope")
await replace('disclosure within false','false','true');await pause(1.2);await verify()
await match('V302',72000);await pause(1.55);await snap("failure");log((await text()).slice(-790));
await finish()
})
