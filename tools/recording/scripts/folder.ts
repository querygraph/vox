import {main, roll, log} from '../film.ts'

main(async id=>{const {p,text,pause,snap,click,hide,finish}=await roll(id,false,1100);
const item=p.locator(".quick-input-widget .monaco-list-row").filter({hasText:"First Vox"}).first()
await click(item);await pause(.5);hide();await snap('empty');log((await text()).slice(-220));
await click(p.locator(".quick-input-widget .monaco-button").filter({hasText:'OK'}).first());await pause(1.6);await snap("trusted");log((await text()).slice(-620));
await finish()
})
