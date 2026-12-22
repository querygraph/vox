const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1040);
await key("Meta+b");await pause(.7);await command("Vox: Run TypeSec Demo","palette");await pause(1.3);await snap("running");
const end=Date.now()+200000;let last="",i=0
while(Date.now()<end){
const here=(await text()).split('Source:')[0].trim().slice(-146);
let body=await Promise.all(p.frames().slice(1).map(f=>f.evaluate(()=>document.body.innerText).catch(()=>'')))
let message=body.join('').slice(0,140)||here
if(message && last!==message){log(message);last=message;await snap('job'+i++)}
if(body.join('').includes('All 11 examples passed')||body.join('').includes('Demo incomplete')){await pause(.85);await snap('results');break}
await pause(1.8)
}
log(p.frames().map(f=>f.url().slice(0,56)))
await finish()
})
