import {main, roll, log, assert} from '../film.ts'
import {openBoard} from '../board.ts'

main(async id=>{const {p,text,pause,command,snap,match,click,hide,finish}=await roll(id,false,1270);
const board=await openBoard(p)
const point=async (s: string)=>{const xy=await board.target(s);assert(xy[1]>board.box.y && xy[1]<board.box.y+board.box.height, `offscreen ${s} ${xy}`);return xy}
const seek=async(s: string,y=22)=>{hide();await board.scroll(s,y);await pause(.5)}
await seek('Two edits',37);await snap("edits");await pause(.4);
await click(await point('V103'));hide();await pause(1.2);await match("V103 · verified.ml")
await command("View: Join All Editor Groups");await pause(.9);await snap("diff");
log((await text()).slice(0,640));await pause(.7);await click(p.locator('.tab.active .codicon-close').first());hide();await pause(1.65);log((await text()).slice(-170));await snap("returned")
const again=await openBoard(p);
await again.scroll("82 claims",42);await pause(.9);await snap("summary");
await click(await again.target("Read source_hidden"));hide();await pause(1.4);await snap("split");
await command("View: Join All Editor Groups");await pause(.8);await snap("proof");log((await text()).slice(0,642))
await finish()
})
