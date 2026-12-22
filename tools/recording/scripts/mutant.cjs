const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1180);
const lens=p.locator('.codelens-decoration a').filter({hasText:'Verify search'}).first()
const verify=async ()=>{await match('Verify search',43000);await pause(.28);await click(lens);hide()}
const result=async label=>{await match("Verified search",80000);await pause(.98);await snap(label);log((await text()).slice(0,512))}
const word=async(line,word)=>{
 const pos=await p.evaluate(({line,word})=>{const edit=Array.from(document.querySelectorAll('.view-line')).find(v=>v.innerText.replace(/\u00a0/g,' ').includes(line));if(!edit)throw Error("Line missing "+line);
 const walker=document.createTreeWalker(edit,NodeFilter.SHOW_TEXT);let node;
 while(node=walker.nextNode()) {let which=node.nodeValue.lastIndexOf(word);if(which<0)continue;
 const r=document.createRange();r.setStart(node,which);r.setEnd(node,which+word.length);const b=r.getBoundingClientRect();return [b.x+b.width/2,b.y+b.height/2]}
 },{line,word});assert(pos);return pos
}
const replace=async(line,from,to)=>{const xy=await word(line,from);log('replacing',xy,from,to);await move(xy);await p.mouse.dblclick(...xy,{delay:50});hide();await pause(.5);await snap("selected");await p.keyboard.type(to,{delay:133});await pause(.65);await snap("edited")}
await click([104,82]);hide();await pause(.64)
await p.mouse.move(304,250);await p.mouse.down();await p.mouse.move(368,250,{steps:14});await p.mouse.up();await p.mouse.move(1024,441);await pause(1.1);await snap("scope")
await replace('disclosure within false','false','true');await pause(1.2);await verify()
await match('V302',72000);await pause(1.55);await snap("failure");log((await text()).slice(-790));
await finish()
})
