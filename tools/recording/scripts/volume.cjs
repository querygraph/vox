const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1320);
await click(p.locator('.tab.active .codicon-close').first());hide();await pause(.7)
const privateTab=p.locator(".tab").filter({hasText:"privacy.ml"}).first()
await click(privateTab);await key("Meta+s");await pause(.54)
for(let i=0;i<2;i++){const x=p.locator('.tab.active .codicon-close');if(await x.count())await click(x.first(),.25);await pause(.5)}
hide();await pause(.4);await command("Vox: Check Setup","palette");await match("Vox is ready",67000);await pause(.55);
const popup=p.locator('.notifications-toasts .notification-list-item').filter({hasText:"Vox is ready"}).first();await popup.hover();await pause(.3)
const expand=popup.locator('.codicon-chevron-down:visible');if(await expand.count()){await expand.first().click();await pause(.42)}
await p.mouse.move(104,262);await pause(.4);await snap("ready");log((await text()).slice(-216));
await key('Escape');await pause(.37);
await command('Vox: Open Volume Example','example');await match("Verify limit",44000);await pause(.8);
await p.mouse.move(952,359);await snap('volume');let lens=p.locator('.codelens-decoration a').filter({hasText:'Verify limit'}).first()
await click(lens);hide();await match("Verified limit",82000);await p.mouse.move(1153,300);await pause(1.36);await snap("verified");log((await text()).slice(0,431))
await finish()
})
