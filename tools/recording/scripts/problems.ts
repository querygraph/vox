import {main, roll, log} from '../film.ts'

main(async id=>{const {p,text,pause,snap,click,hide,finish}=await roll(id,false,1180);
await click(p.locator(".monaco-workbench .statusbar .statusbar-item").filter({has:p.locator('.codicon-error')}).first());hide();await pause(1.1);await snap("diagnostic");log((await text()).slice(0,710));
await finish()
})
