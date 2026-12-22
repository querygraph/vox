const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1180);
await command('View: Join All Editor Groups','join');await pause(.7);await snap("two");log((await text()).slice(0,490))
await finish()
})
