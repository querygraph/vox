const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1100);
await command("File: Open Folder","palette",false);log((await text()).slice(-215));await key("Enter");await pause(1.15);await snap("choose");log((await text()).slice(-300))
await finish()
})
