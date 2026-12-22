const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1100);
await key('Escape');await pause(.28);await click(p.locator('.tab.active .codicon-close').first());await p.mouse.move(987,265);hide();await pause(.83);
await command("Vox: Check Setup","palette");await p.waitForFunction(()=>document.querySelector('.notifications-toasts')?.innerText.includes("Vox is ready"),null,{timeout:54000});await pause(.42);
const popup=p.locator('.notifications-toasts .notification-list-item').filter({hasText:"Vox is ready"}).first();await popup.hover();await pause(.18)
const expand=popup.locator('a[aria-label^="Expand"]').first();await click(expand,.25);hide();await p.mouse.move(233,311);await pause(.79);await snap("ready");await pause(.75)
await finish()
})
