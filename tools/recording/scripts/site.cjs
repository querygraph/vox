const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,true,1180);
const to=async(s,by)=>{let y=await p.locator(s).evaluate(t=>t.getBoundingClientRect().top+window.scrollY);await p.evaluate(v=>window.scrollTo({top:v,behavior:'smooth'}),y-by);await pause(1)}
await pause(.75);await to(".board",4);await snap("download");
const dl=p.waitForEvent('download',{timeout:25000});
await click(p.locator('a.cta'));const file=await dl;assert.equal(file.suggestedFilename(),'vox-0.7.1.vsix')
await file.saveAs(home+'/Downloads/'+file.suggestedFilename());mark('downloaded');hide();
await to('#mac-tools',55);await snap('tools');await pause(.5);
await to('#docker',48);await snap('docker');await pause(.5);
await click(p.locator("aside a[href='#typesec']"));await pause(1.1);hide();await snap('typesec')
await to('#typesec .snippet:first-of-type',140).catch(()=>{});await to('#typesec .snippet >> nth=0',168);await snap('commands')
await click(p.locator('#typesec .snippet button').first());await snap('copied');await pause(.4)
await finish()
})
