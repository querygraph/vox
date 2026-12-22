const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1100);
await snap("folder-trust");await click(p.getByText("Yes, I trust the authors",{exact:true}))
await pause(1.8);hide();await snap('workspace');
await command("Vox: Check Setup","palette");await pause(.75);await snap('work')
await match("Vox is ready",94000);await snap('ready');log((await text()).slice(-400));await pause(.8)
await finish()
})
