const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1040);
const board=await require("../board.cjs")(p)
const point=async s=>{const xy=await board.target(s);assert(xy[1]>board.box.y && xy[1]<board.box.y+board.box.height, `offscreen ${s} ${xy}`);return xy}
const seek=async(s,y=22)=>{hide();await board.scroll(s,y);await pause(.5)}
await seek("Can adding A",24);await snap("ranking")
for(const label of ["A Internal","B Public","C Public","A Internal","B Public"]){await move(await point(label),.55);mark(label);await pause(.72)}
hide();await pause(.45)
await seek("82 claims",24);await snap("coverage");await pause(.85);await seek("All 11 examples",28);await snap("native");
const r=await point('Return the first');await click([board.box.x+117,r[1]]);hide();await pause(.6);await snap("native-detail");await pause(1);
await seek("Two edits",33);await snap("edits")
await click(await point("V104"));hide();await pause(1.6);await snap("rejected");log((await text()).slice(0,630))
await finish()
})
