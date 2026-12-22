// Off camera, after before-repair: a short Problems table, with its line selected in the editor.
const {begin,wait}=require('./connect.cjs');(async()=>{const c=await begin();await c.size(1220,610,1920/1220);const p=c.p;
await c.dev.send('Emulation.setFocusEmulationEnabled',{enabled:true});
const t=p.locator('.part.panel a[aria-label="View as Table"]');if(await t.count())await t.first().click();await wait(600);
const y=(await p.locator('.part.panel').boundingBox()).y;
await p.mouse.move(700,y);await wait(500);await p.mouse.down();await p.mouse.move(700,300,{steps:8});await p.mouse.move(700,457,{steps:8});await p.mouse.up();await wait(500);
await p.locator('.part.panel .monaco-list-row').first().dblclick();await wait(900);
await p.locator('.part.panel .monaco-list-row').first().click();await p.mouse.move(870,300);await wait(700);
await c.screenshot('look');process.exit(0)})().catch(e=>{console.error(e);process.exit(1)})
