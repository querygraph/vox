const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1270);
await snap("diff");await move([521,250]);await pause(.8);await move([1110,250],1.1);await pause(.95);await move([953,292],.5);await pause(.65);hide();await pause(.55);await click(p.locator('.tab.active .codicon-close').first());hide();await pause(1.65);log((await text()).slice(-170));await snap("returned")
await finish()
})
