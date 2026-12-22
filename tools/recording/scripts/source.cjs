const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1220);
await pause(.55);await move([225,80]);await pause(.45);await move([210,150]);await pause(.5);await move([238,174]);await pause(.7);hide();await pause(.65);
await click(p.locator('.tab.active .codicon-close').first());hide();await pause(1.65);log((await text()).slice(-170));await snap("returned");
const board=await require("../board.cjs")(p)
const point=async s=>{const xy=await board.target(s);assert(xy[1]>board.box.y && xy[1]<board.box.y+board.box.height, `offscreen ${s} ${xy}`);return xy}
const seek=async(s,y=22)=>{hide();await board.scroll(s,y);await pause(.5)}

await seek("Try an edit",42);await snap('exercise');await pause(.8);await click(await point('Open the editable policy'));hide();await match('privacy.ml');await match('Verify search',65000);await pause(.8);await snap('policy');log((await text()).slice(0,510));log(await p.getByText('Verify search',{exact:true}).count());
await finish()
})
