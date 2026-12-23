import fs from 'node:fs'
import {stripTypeScriptTypes} from 'node:module'
import path from 'node:path'
import {readScript} from './script.ts'

const track=readScript()
// The page's own code is TypeScript too. A browser gets it without the types.
const code=stripTypeScriptTypes(fs.readFileSync(path.join(import.meta.dirname,'readalong.page.ts'),'utf8').replace(/^[^]*?\n\n/,''))
const html=`<!doctype html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>TypeSec from scratch · Read along</title>
<style>
*{box-sizing:border-box}html{color-scheme:dark;background:#061e2b;color:#fcfcf8;font:16px/1.42 -apple-system,BlinkMacSystemFont,Arial,sans-serif}
body{margin:0 auto;max-width:1580px;padding:clamp(16px,3vw,52px)}
header,summary,nav,footer,.line{display:flex;align-items:center;justify-content:space-between;gap:16px}
header{padding-bottom:22px;border-bottom:1px solid #2b4c5c}
h1{font:600 clamp(25px,3.35vw,52px)/1.16 Georgia,serif;margin:3px 0 0;letter-spacing:-.03em}
b,.lab{font-weight:650;color:#ffbf45;font-size:.76rem;text-transform:uppercase;letter-spacing:.13em}
#counter,time{font-family:Menlo,monospace;font-variant-numeric:tabular-nums}
#counter{font-size:clamp(18px,2.1vw,34px)}
main{padding-top:1.6rem;display:grid;grid-template-columns:minmax(334px,1fr) minmax(362px,1.05fr);gap:clamp(1.25rem,3vw,56px);align-items:start}
.frame{position:relative;display:grid;place-items:center;border:1px solid #2b5263;overflow:hidden;border-radius:.7rem;background:#03293c}
video{display:block;width:100%;aspect-ratio:16/9}
#count{display:grid;place-items:center;position:absolute;inset:0;background:#03293ccd;font-size:clamp(54px,7vw,120px);color:#ffbf45;font-weight:700;}
#count:empty{display:none}#seek{display:block;width:100%;margin:16px 0;accent-color:#ffbf45;cursor:pointer}
button,select{font:inherit;border:1px solid #527082;border-radius:8px;background:#0d3344;color:#fff;padding:.65em .9em;cursor:pointer}
button:hover,select:hover{border-color:#ffbf45}
:focus-visible{outline:3px solid #ffbf45;outline-offset:4px}
nav{flex-wrap:wrap;gap:8px;justify-content:flex-start}
#toggle{background:#ffbf45;color:#052b3a;font-weight:650;border-color:#ffbf45}
#section{display:block;width:100%;margin-top:15px}
#words{font:clamp(1.7rem,2.85vw,3.3rem)/1.21 Georgia,serif;letter-spacing:-.016em;min-height:5em;margin:14px 0 16px}
#following{color:#b7d1dd;font:clamp(1.14rem,1.74vw,1.95rem)/1.31 Georgia,serif;min-height:4em;margin-top:.65em}
.line{flex-wrap:wrap;border-bottom:1px solid #306071;padding-bottom:11px}
time{color:#d1e6ee;font-size:.92rem}footer{border-top:1px solid #2b4c5c;padding:18px 0;margin-top:1.45rem;color:#b8d3dd;font-size:.93rem;flex-wrap:wrap}a{color:#ffcc72}
.key{color:#d6e7ee;font-size:.91rem;margin-top:.86rem}
#error{color:#ffce72}
@media(max-width:785px){main{grid-template-columns:1fr}#words{min-height:auto}video{max-height:35vh}header{flex-wrap:wrap}#following{min-height:auto}}
</style></head>
<body>
<header><div><b>Vox 0.7.1 &nbsp; / &nbsp; Voice-over</b><h1>TypeSec from scratch</h1></div><div id="counter">00:00.0</div></header>
<main>
<div>
 <div class="frame"><video id="film" preload="auto" playsinline muted src="TypeSec - voiceover master.mp4"></video><div id="count"></div></div>
 <input type="range" id="seek" aria-label="Time in seconds" value="0" step="0.1" min="0" max="${track.at(-1)!.end}">
 <nav><button id="toggle">Start in 3 s</button><button id="prev">Previous</button><button id="next">Next</button><button id="reset">Restart</button></nav>
 <select aria-label="Jump to a chapter" id="section">${track.map((s,i)=>'<option value="'+i+'">'+s.no+' &nbsp; '+s.title+'</option>').join('')}</select>
 <div class="key">Space to start or pause. Use ← and → to move one line.</div>
 <div id="error" role="alert"></div>
</div>
<div>
 <div class="line"><b id="mark"></b><time id="at"></time></div>
 <p id="words"></p>
 <div class="lab">Up next</div><p id="following"></p>
</div>
</main>
<footer><span>Record your voice in a separate app. This page plays the silent master and never uses your microphone.</span>
<a href="Recording script.pdf">Printable script</a></footer>
<script>
const track=${JSON.stringify(track)}
${code}</script></body></html>`
fs.writeFileSync("deliver/Read along.html",html)
