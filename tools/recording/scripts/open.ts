import {main, roll, log} from '../film.ts'

main(async id=>{const {text,pause,key,command,snap,finish}=await roll(id,false,1100);
await command("File: Open Folder","palette",false);log((await text()).slice(-215));await key("Enter");await pause(1.15);await snap("choose");log((await text()).slice(-300))
await finish()
})
