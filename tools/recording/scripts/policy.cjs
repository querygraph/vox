const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1180);
const lens=p.locator('.codelens-decoration a').filter({hasText:'Verify search'}).first()
const verify=async ()=>{await match('Verify search',43000);await pause(.28);await click(lens);hide()}
const result=async label=>{await match("Verified search",80000);await pause(.98);await snap(label);log((await text()).slice(0,512))}
await pause(.5);await snap("before")
log(await lens.boundingBox())
await move([291,326]);await pause(.7);await move([282,350]);await pause(.9);await move([338,477]);await pause(.8);await move([304,501]);await pause(.6)
await move(lens);await pause(.4);await snap("verify");await verify();await pause(.75);await snap('pending');await result('passed');
await finish()
})
