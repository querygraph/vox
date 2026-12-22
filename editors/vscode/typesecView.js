'use strict'

// No scripts, network, disk access or workspace markup in this view.
const {catalog} = require('./typesec')
const escape = value => String(value).replaceAll('&', '&amp;').replaceAll('<', '&lt;')
  .replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#39;')

const open = 'vox.typeSecSource'
const rerun = 'vox.runTypeSecDemo'
const single = 'vox.runTypeSecExample'
const policy = 'vox.openTypeSecPolicy'
const commands = [open, rerun, single, policy]
function link(title, command, ...args) {
  const payload = encodeURIComponent(JSON.stringify(args))
  return `<a href="command:${command}?${escape(payload)}">${escape(title)}</a>`
}

function lesson(result) {
  const proof = result.proof
  const controls = result.rejected.map(e =>
    `<li>${link(e.issue.code + ' · Compare ' + e.name, open, e.name, 'diff')}
    <p>${escape(e.issue.message)}</p></li>`).join('')
  return `<section>
    <div class="label">Typed OxCaml · AnTT</div>
    <h2>Can adding A change the first public answer?</h2>
    <p>Three notes mention espresso. The newest, A, is internal. B and C are public.
    The reader asks for one match.</p>
    <div class="ranking">
      <article><strong>A</strong> Internal <br>Espresso preference</article>
      <article><strong>B</strong> Public <br>Espresso beans</article>
      <article><strong>C</strong> Public <br>Espresso roast</article>
    </div>
    <p>Take one note before filtering and the public result becomes empty.
    Decide first and the reader gets <b>B</b>, with or without A.
    An internal reader gets <b>A</b>.</p>
    <pre>${escape(result.native.find(e => e.name === 'vox_memory').output.trimEnd())}</pre>
    <p>${link('Open the vault agent', open, 'vox_memory')} ·
    ${link('Inspect the selector', open, 'recall.ml')} · ${link('Read the policy', open, 'verified.ml')}</p>
    <h2>Two edits that a test of IDs can miss</h2>
    <p>A listing may mention a hidden note. A word search must hide even the fact
    that it matched. Vox checked these edits separately and rejected both.
    Each comparison opens the original on the left and the broken copy on the right.</p>
    <ol>${controls}</ol>
    <h2>Try an edit yourself</h2>
    <p>${link('Open the editable policy', policy)} and click <b>Verify search</b>.
    Change <code>disclosure within false</code> to <code>disclosure within true</code>.
    Verify again and look for <code>search false</code>. Restore <code>false</code>
    and verify the repair. This small exercise has its own contract. The full demo
    always uses the packaged TypeSec sources.</p>
    <h2>${proof.claims.length} claims checked in both kernels</h2>
    <p><b>new</b> and <b>proved</b> accepted the original selector with no axioms.
    The <code>source_hidden</code> proof covers inserting denied rows into an otherwise
    unchanged ranking. The result preserves order, the limit and repeated IDs.</p>
    <p>${link('Read source_hidden', open, 'Lib.antt', 'source_hidden')} ·
    ${link('Open Vermod’s specification', open, 'Spec.antt')} ·
    ${link('See the handwritten law', open, 'Law.antt')}</p>
    <details><summary>View every claim</summary>
      <p>${proof.claims.map(escape).join(' · ')}</p>
      <p class="muted">Lib.antt SHA-256 <code>${escape(proof.model)}</code></p></details>
    <p class="scope">The proof starts with the ranked rows, facts and clearance.
    TypeSec supplies the policy authority, store, clocks and audit. This run checks
    the OxCaml side of Vermod’s pair. It does not run the Rattle compiler.</p>
  </section>`
}

function programs(result) {
  const singleRun = result.native.length === 1
  const rows = result.native.map(e => `<details${singleRun ? ' open' : ''}>
    <summary>${escape(catalog.get(e.name))}</summary>
    <p>${link(e.name + '.ml', open, e.name)} · ${link('Run this example', single, e.name)}</p>
    <pre>${escape(e.output.trimEnd())}</pre></details>`).join('')
  return `<section>
    <div class="label">Native execution</div>
    <h2>${singleRun ? 'The example passed' : 'All ' + result.native.length + ' examples passed'}</h2>
    <p>Each program ran on local fixtures. Vox compared its output with the expected
    answer. These checks are tests.${singleRun ? ' Run the full demo for the AnTT proof.' : ''}</p>
    ${rows}
  </section>`
}

function render({result, failure, message, running, seconds}) {
  const home = link('Run full demo', rerun) + ' · ' + link('Choose a program…', single)
  const main = result ? (result.proof ? lesson(result) : '') + programs(result) :
    failure ? `<h2>Demo incomplete</h2><pre>${escape(failure)}</pre>
      <p>For the TypeSec examples, install the libraries in your OxCaml switch.</p>
      <pre>opam install --switch=5.4.0+ox 'dune&gt;=3.22' re yojson zarith</pre>` :
      `<h2 role="status">${escape(message)}</h2>`
  return `<!doctype html><html lang="en"><head>
    <meta charset="utf-8">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Vox · TypeSec</title>
    <style>
    * { box-sizing: border-box }
    body { max-width: 58rem; margin: 0 auto; padding: 2em 2.3em; line-height: 1.55; overflow-wrap: anywhere }
    header, footer { display:flex; flex-wrap:wrap; gap:.8em; align-items:baseline; justify-content:space-between }
    header, footer, section { border-top: 1px solid var(--vscode-panel-border); padding: 1.35em 0 }
    header { border:0; padding-top:0 }
    h1,h2 { line-height:1.24; font-weight:600; letter-spacing:-.025em; margin:.35em 0 .55em }
    h1 { font-size:1.55em }
    h2 { font-size:1.45em; margin-top:1.2em }
    .label + h2 { margin-top:.4em }
    .label { font-size:.8em; text-transform:uppercase; letter-spacing:.12em; color:var(--vscode-textLink-foreground) }
    .muted { color:var(--vscode-descriptionForeground) }
    .ranking { display:grid; grid-template-columns:repeat(auto-fit,minmax(10em,1fr));gap:.45em }
    article,pre { background:var(--vscode-textCodeBlock-background);padding:1em;border-radius:4px }
    article:nth-child(2) { outline:1px solid var(--vscode-textLink-foreground) }
    article strong { font-size:1.25em;margin-right:.35em }
    pre,code { white-space:pre-wrap; font-family:var(--vscode-editor-font-family); font-size: .95em }
    .scope { border-left:3px solid var(--vscode-textBlockQuote-border);padding:.2em 1em }
    summary { cursor:pointer; font-weight:500 }
    summary:hover { color:var(--vscode-textLink-activeForeground) }
    details { margin:.75em 0 }
    a:focus-visible, summary:focus-visible { outline:1px solid var(--vscode-focusBorder);outline-offset:2px }
    @media(max-width: 500px) { body { padding:1.35em } }
    </style></head><body>
    <header><div><div class="label">Vox · TypeSec 1.1.0</div>
    <h1>Who can see the note?</h1></div>
    ${running ? '' : '<nav>' + home + '</nav>'}</header>
    <main>${main}</main>
    <footer class="muted">Packaged sources · In-memory records · Local fixtures
      ${result ? '<span>' + escape(seconds) + ' s</span>' : ''}</footer>
  </body></html>`
}

module.exports = {commands, render}
