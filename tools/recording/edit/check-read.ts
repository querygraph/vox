import assert from 'node:assert/strict'
import path from 'node:path'
import {pathToFileURL} from 'node:url'
import {chromium} from 'playwright'

const root=process.argv[2]||'deliver'
const b=await chromium.launch({channel:"chrome",headless:true});const p=await b.newPage({viewport:{width:1440,height:870}});p.setDefaultTimeout(6400)
const failures: string[]=[];p.on('pageerror',e=>failures.push(String(e)));p.on("request",r=>{if(/^https?:/.test(r.url()))failures.push("external URL")})
await p.goto(pathToFileURL(path.resolve(root,'Read along.html')).href)
await p.waitForFunction(()=>document.querySelector('video')!.readyState>1)
let d=await p.evaluate(()=>{const v=document.querySelector('video')!;return [v.duration,v.videoWidth,v.videoHeight,v.paused]})
assert.deepEqual(d,[336.5,1920,1080,true]);console.log(d)
await p.getByText('Start in 3 s').click()
await p.waitForFunction(()=>document.querySelector('#count')!.textContent==='3')
await p.waitForFunction(()=>document.querySelector('video')!.currentTime>.3)
await p.keyboard.press("Space")
assert(await p.locator('video').evaluate(v=>(v as HTMLVideoElement).paused))
await p.keyboard.press('ArrowRight');assert.equal(await p.locator("#mark").innerText(),"CUE 2 / 65")
await p.keyboard.press('ArrowLeft');assert.match(await p.locator('#words').textContent()??'',/reveal a secret/)
await p.locator('select').selectOption('3');await p.waitForFunction(()=>!document.querySelector('video')!.seeking)
await p.locator('#next').click()
await p.waitForFunction(()=>!document.querySelector('video')!.seeking)
await p.screenshot({path:"edit/qa/prompter.png"})
for(let w of [375,768,1290,1440]){
 await p.setViewportSize({width:w,height:w<500?820:870})
 for(let n of [0,2,4,5,6]){await p.locator('select').selectOption(String(n));assert.ok(await p.evaluate(()=>document.body.scrollWidth<=window.innerWidth))}
}
await p.locator("#reset").click();assert.equal(await p.locator("#counter").textContent(),"00:00.0")
assert.equal(await p.locator("#error").textContent(),"")
assert.deepEqual(failures,[]);console.log("No external requests, timer, keys, chapters, responsive checks passed.")
await b.close()
