import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import test from 'node:test'
import type {Diagnostic, VoxError} from '../report.ts'
import {catalog, edits, edited, proved, refused, rules, run} from '../typesec.ts'
import {render} from '../typesecView.ts'

const example = path.join(import.meta.dirname, '../example')
const source = fs.readFileSync(path.join(example, 'policy.ml'), 'utf8')
const program = {output: 'ID <script>alert(1)</script> & B', source: 'let () = ()'}
const report = () => ({proof: true, evidence: {kernels: ['new', 'proved'], axioms: [] as string[], claims: rules.map(rule => 'Code.check_' + rule)}})

test('the lesson has the tables that TypeSec released', () => {
  const released = execFileSync('tar', ['xzOf', path.join(example, 'typesec.tar.gz'), 'typesec/memory/verified.ml'], {encoding: 'utf8'})
  const renamed = released.replace('type verdict = ', 'type reason = ').replace('type disclosure = ', 'type answer = ')
  const code = (text: string) => text.replace(/\(\*[^]*?\*\)\n/, '')
  assert.ok(code(source).startsWith(code(renamed)))
})

test('each edit applies once and names a rule of the lesson', () => {
  for (const edit of edits) {
    assert.notEqual(edited(source, edit), source)
    assert.ok(rules.includes(edit.rule) && source.includes('let ' + edit.rule + ' '))
  }
  assert.throws(() => edited(source, {before: 'no such text', after: ''}), /no longer applies/)
})

test('only a complete proof counts', () => {
  assert.deepEqual(proved(report()), {rules, kernels: ['new', 'proved']})
  const changes: ((r: ReturnType<typeof report>) => void)[] = [
    r => { r.proof = false },
    r => { r.evidence.kernels.pop() },
    r => { r.evidence.axioms.push('sorry') },
    r => { r.evidence.claims.pop() },
    r => { r.evidence.claims[0] = r.evidence.claims[1] }
  ]
  for (const change of changes) {
    const wrong = report()
    change(wrong)
    assert.throws(() => proved(wrong), /Incomplete proof/)
  }
})

test('only the failure of its own rule refuses an edit', () => {
  const [leak] = edits, issue: Diagnostic = {code: 'V302', path: 'policy.ml', message: 'could not prove finds_what_is_allowed Public'}
  const failed = (issue: Diagnostic): VoxError => Object.assign(Error(issue.message), {diagnostics: [issue]})
  assert.equal(refused(leak, failed(issue)), issue)
  assert.throws(() => refused(leak, undefined), /accepted a broken policy/)
  const docker = Error('Start Docker')
  assert.throws(() => refused(leak, docker), docker)
  assert.throws(() => refused(leak, failed({...issue, message: 'labels_agree'})))
})

test('the page escapes what a program prints, and a single program shows no proof', () => {
  const native = [...catalog.keys()].map(name => ({...program, name}))
  const rejected = edits.map(edit => ({...edit, source, edit: '', issue: {code: 'V302', path: 'policy.ml', message: '<b>wrong</b>'}}))
  const html = render({result: {native, rejected, proof: {rules, kernels: ['new', 'proved'], source}}, seconds: '42'})
  assert.match(html, /4 rules, checked in both kernels/)
  assert.match(html, /All 11 examples passed/)
  assert.match(html, /default-src 'none'/)
  assert.match(html, /&lt;script&gt;.*/)
  assert.match(html, /&lt;b&gt;wrong/)
  assert.doesNotMatch(html, /<script>/)
  assert.doesNotMatch(render({failure: '</pre><script>'}), /<script>/)
  assert.doesNotMatch(render({result: {native: [native[1]], rejected: []}}), /both kernels/)
})

test('only names in the catalog run', () => assert.rejects(run({cwd: '', storage: '', extension: ''}, '../../bin/vox', new AbortController().signal, () => {}), /Unknown TypeSec/))
