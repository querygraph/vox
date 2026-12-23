import {main, roll, log} from '../film.ts'

main(async id=>{const {p,text,pause,command,snap,match,click,hide,finish}=await roll(id,false,1100);
await snap("folder-trust");await click(p.getByText("Yes, I trust the authors",{exact:true}))
await pause(1.8);hide();await snap('workspace');
await command("Vox: Check Setup","palette");await pause(.75);await snap('work')
await match("Vox is ready",94000);await snap('ready');log((await text()).slice(-400));await pause(.8)
await finish()
})
