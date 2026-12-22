const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1220);
await p.mouse.move(368,248);await p.mouse.down();await p.mouse.move(418,248,{steps:8});await p.mouse.up();
await p.mouse.move(978,401);await key('Meta+ArrowUp');await pause(1.1);await snap("repaired");
await click([185,301]);hide();await pause(.84);await match("Code.antt");await snap("paired");await key("Meta+b");await pause(.8);
await key("Meta+f");await pause(.45);await type('contract_search',104);await pause(.62);await snap("find");await key('Escape');await pause(.55);
await p.mouse.move(890,28);await snap('both');log((await text()).slice(-660))
await command("View: Join All Editor Groups");await pause(.78);await snap("wide");log((await text()).slice(-650))
await finish()
})
