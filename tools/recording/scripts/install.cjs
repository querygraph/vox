const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1100);
await command("Install from VSIX","palette");await pause(1.35);await snap("choose");log((await text()).slice(-710))
await finish()
})
