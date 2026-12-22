const {fs,chromium}=require("../connect.cjs")
const chapters=require("./read.json"), lines=chapters.flatMap(s=>s.lines)
const cover='data:image/png;base64,'+fs.readFileSync(process.env.HOME+'/src/vox/cover/vox-headboard.png').toString('base64')
const safe=t=>t.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
const span=t=>String(Math.floor(t/60)).padStart(2,0)+':'+(t%60).toFixed(1).padStart(4,'0')
const tips=[
"Start with a question. Pause after “private word” and let the three notes appear.",
"Let the viewer follow the commands. The Mac in this recording already has the compiler.",
"Read V S I X as four letters. The expanded setup message confirms the bundled Docker checker.",
"Pause for the viewer to choose A, B or C. Keep the output tests separate from the proof.",
"Point out the change on the right. V104 changes the call. V103 changes the policy table.",
"Let the viewer spot the unsaved dot. Say “search false” as two words.",
"Pause on the two lines ending in refl. Leave the Guide address visible through the last line."
]
const script=chapters.map((s,i)=>`<section class="page c${i+1}">
<header><b>VOX &nbsp; / &nbsp; RECORDING SCRIPT</b><span>${span(s.start)} – ${span(s.end)}</span></header>
${i===0?'<img alt="Aurox leaps over San Francisco" src="'+cover+'">':''}
<div class="head"><span>${s.no}</span><h1>${i===0?'TypeSec from scratch':s.title}</h1></div>
<div class="lead">${tips[i]}</div>
<div class="rows">${s.lines.map(l=>`<div class="cue"><time>${l.at}</time><p>${safe(l.spoken)}</p></div>`).join("")}</div>
${i===0?`<aside><b>Before you read</b><p>Use the voiceover master, or open <strong>Read along.html</strong> beside it for a three-second count-in. Start each line at its time. Read only the dark text in the cue rows. The script spells out numbers and names that the captions show as code.</p><p>5 min 36.5 s &nbsp; / &nbsp; 65 cues &nbsp; / &nbsp; about 130 words a minute</p></aside>`:''}
<footer><span>TypeSec in VS Code &nbsp; · &nbsp; Vox 0.7.1</span><span>QueryGraph &nbsp; / &nbsp; ${s.no} of 07</span></footer>
</section>`).join("")
const out=`<!doctype html><html lang="en"><meta charset="utf-8"><title>TypeSec from scratch · Recording script</title><style>
@page{size:letter;margin:0}
*{box-sizing:border-box}body{margin:0;background:white;color:#03293c;font-family:"Avenir Next",sans-serif;}
.page{break-after:page; position:relative;width:8.5in;height:11in;padding:.43in .63in .45in;display:flex;flex-direction:column}
.page:last-child{break-after:auto}
header,footer{display:flex;justify-content:space-between;align-items:center;font-size:9pt;letter-spacing:.5pt;color:#12607a}
header{border-bottom:1pt solid #4e798c;padding-bottom:8pt;margin-bottom:10pt}
header b{font-size:9pt;letter-spacing:1.25pt}
header span,time{font-family:Menlo,monospace;font-size:10pt;letter-spacing:0}
img{width:100%;height:auto}
.head{display:flex;align-items:baseline;gap:13pt;padding:8pt 0}
.head span{font:700 15pt Menlo;color:#96501a}
h1{font:700 24pt/1.16 Georgia,serif;letter-spacing:-.5pt;margin:0}
.lead,aside{background:#edf5f8;border-left:3pt solid #eba936;color:#255266;padding:8pt 10pt;font-size:11pt;line-height:1.36}
.rows{display:flex;flex:1;flex-direction:column;justify-content:space-evenly;margin:6pt 0 9pt}
.cue{display:grid;grid-template-columns:65pt 1fr;align-items:baseline;padding:5.5pt 0;border-bottom:.55pt solid #ccdde2;gap:6pt}
.cue time{color:#166984;font-size:11.5pt;font-weight:500}
.cue p{margin:0;font:15.5pt/1.29 Georgia,serif}
.c2 .cue p,.c4 .cue p,.c5 .cue p,.c6 .cue p{font-size:14.1pt}
.c4 .cue{padding:4.4pt 0}
aside{margin-bottom:11pt;font-size:11pt}
aside p{margin:.55em 0 0}
footer{border-top:1pt solid #4e798c;padding-top:7pt;margin-top:auto}
</style>${script}</html>`
;(async()=>{
const b=await chromium.launch()
const p=await b.newPage();await p.setContent(out);await p.emulateMedia({media:"print"});await p.evaluate(()=>document.fonts.ready)
const errors=await p.evaluate(()=>Array.from(document.querySelectorAll("section")).map(e=>Math.round(e.getBoundingClientRect().bottom-e.querySelector('footer').getBoundingClientRect().bottom)))
console.log(errors)
if(errors.some(n=>n<11))throw Error("page is too long")
await p.pdf({path:"deliver/Recording script.pdf",preferCSSPageSize:true,printBackground:true,tagged:true,outline:true})
await b.close()
})().catch(e=>{console.error(e);process.exit(1)})
