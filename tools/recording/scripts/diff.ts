import {main, roll, log} from '../film.ts'

main(async id=>{const {text,pause,command,snap,finish}=await roll(id,false,1180);
await command('View: Join All Editor Groups','join');await pause(.7);await snap("two");log((await text()).slice(0,490))
await finish()
})
