import {main, roll, log} from '../film.ts'

main(async id=>{const {text,pause,command,snap,finish}=await roll(id,false,1100);
await command("Install from VSIX","palette");await pause(1.35);await snap("choose");log((await text()).slice(-710))
await finish()
})
