const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1180);
await click(p.locator(".monaco-workbench .statusbar .statusbar-item").filter({has:p.locator('.codicon-error')}).first());hide();await pause(1.1);await snap("diagnostic");log((await text()).slice(0,710));
await finish()
})
