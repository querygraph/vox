const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1100);
const list=p.locator(".quick-input-widget .monaco-list-row")
await click(list.filter({hasText:"Downloads"}).first());await pause(.7);await snap("downloads");
log((await text()).slice(-340));if((await text()).includes("vox-0.7.1.vsix")){await click(list.filter({hasText:"vox-0.7.1.vsix"}).first());await pause(1.1);hide();await snap("install");await pause(3.7);log((await text()).slice(-380));await snap("done")}
await finish()
})
