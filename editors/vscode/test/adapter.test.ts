import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import os from 'node:os'
import path from 'node:path'
import test from 'node:test'
import type {TestContext} from 'node:test'
import {Approvals, standing} from '../../core/approvals.ts'
import * as snapshots from '../../core/snapshots.ts'
import {hash} from '../../core/text.ts'
import type {Approval, Result} from '../../core/types.ts'
import {checked, headline} from '../../core/verdicts.ts'
import {create} from '../language.ts'
import type {FileCheck, Judged, Outline, Span} from '../report.ts'
import * as sources from '../sources.ts'

const vox = create()
type Read = Pick<Outline, 'source' | 'manifest' | 'using'>

async function project(t: TestContext) {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'Vox editor '))
  t.after(() => fs.rm(dir, {recursive: true, force: true}))
  const file = path.join(dir, 'demo.ml')
  await fs.writeFile(file, 'original')
  const open = (p: string) => p === file ? {text: 'updated', dirty: true} : undefined
  const take = (outline: Read) => {
    const {directory, file: own, names, optional} = vox.capture({file, outline})
    return snapshots.capture(directory, own, names, open, optional)
  }
  return {dir, file, take, write: (name: string, text: string) => fs.writeFile(path.join(dir, name), text)}
}

test('a proof covers the visible module, its companions and its libraries', async t => {
  const {dir, take, write} = await project(t)
  const own: Read = {source: hash('updated')}
  const before = await take(own)
  assert.deepEqual([before.dirty, String(before.files['demo.ml'])], [true, 'updated'])
  assert.ok(vox.agrees(before, own))
  await write('demo.mli', 'val f : int -> int')
  assert.equal(snapshots.same(before, await take(own)), false)
  assert.throws(() => vox.capture({file: path.join(dir, 'demo.ml'), outline: {using: ['../other.ml']}}), /module name/)

  const plan = '{"modules":[{"file":"demo.ml","using":["base.ml","rate.ml"]}]}'
  await write('vox.project.json', plan)
  await write('base.ml', 'let b = 1')
  const graph = {...own, manifest: hash(plan), using: ['base.ml', 'rate.ml']}
  await assert.rejects(take(graph), {code: 'ENOENT'})
  await write('rate.ml', 'let r = 1')
  const linked = await take(graph)
  assert.ok(vox.agrees(linked, graph))
  // The outline read other files than these.
  assert.ok(!vox.agrees(linked, own))
  assert.ok(!vox.agrees(before, graph))
  assert.ok(!vox.agrees(linked, {...graph, source: hash('original')}))
  assert.ok(vox.affectsOutline(path.join(dir, 'vox.project.json')) && !vox.affectsOutline(path.join(dir, 'demo.mli')))
  // The project file reaches Vox, but it isn't a source of the proof.
  assert.deepEqual(Object.keys(sources.proved(linked).files).sort(), ['base.ml', 'demo.ml', 'demo.mli', 'rate.ml'])
  await sources.stage(dir, linked, async input =>
    assert.equal(await fs.readFile(path.join(path.dirname(input), 'vox.project.json'), 'utf8'), plan))
})

test('Vox reads a private copy that goes away on failure', async t => {
  const {dir, file, take} = await project(t)
  const snapshot = await take({source: hash('updated')})
  let input = ''
  await assert.rejects(sources.stage(dir, snapshot, async copy => {
    input = copy
    assert.equal(await fs.readFile(copy, 'utf8'), 'updated')
    throw Error('failure')
  }), /failure/)
  await assert.rejects(fs.stat(input), {code: 'ENOENT'})
  assert.equal(await fs.readFile(file, 'utf8'), 'original')
})

const text = Buffer.from('let ok n = n > 0\nlet f n = n')
const snapshot = {file: 'a.ml', files: {'a.ml': text, 'vox.project.json': Buffer.from('{}')}}
const digest = 'a'.repeat(64)

function report(changes: Partial<FileCheck> = {}): FileCheck {
  const span = (line: number): Span => [[line, 4], [line, 5]]
  return {format: 'vox-file-check-1', proof: true, reused: true,
    evidence: {kernels: ['new', 'proved'], axioms: [], directory: '/x', claims: ['Code.contract_f'], sources: {'source/a.ml': hash(text)},
      contracts: {f: {requires: {name: 'valid', span: span(1)}, ensures: {name: 'ok', span: span(1)}}},
      selections: {A: {request: 'f', roots: [{name: 'f'}], included: ['ok', 'f'], outside: [{name: 'main', span: span(2)}]}}},
    files: [{unit: 'A', role: 'client', file: 'a.ml', functions: [
      {name: 'ok', claims: [], span: span(1)}, {name: 'f', claims: [{kind: 'contract', claim: 'Code.contract_f'}], span: span(2)}]}],
    libraries: [{files: [{unit: 'B', file: 'b.ml', functions: [{name: 'limit', claims: [], span: span(7)}]}]}],
    reviews: [{digest, contract: {function: 'A.f', promise: 'ensures ok', definitions: {'B.limit': {}, 'A.ok': {}}, types: {}}}],
    ...changes}
}

test('a proof becomes a verdict, a rule to read and what lies outside', () => {
  const result = checked(vox.read(report(), snapshot, 'f'), 'f')
  const {verdict, sentence} = result.functions.f, facts = result.functions.f.facts as {work: string, included: string[]}
  assert.deepEqual([verdict, sentence, facts.work, facts.included], ['proved', 'Requires valid · Ensures ok', 'Reused proof', ['ok', 'f']])
  assert.deepEqual(result.rows.map(row => row.label), ['In scope', 'Outside the proof', 'Conditions', 'Open generated AnTT'])
  const rule = vox.rule(result, 'f')!
  assert.equal(rule.digest, digest)
  // A definition can come from a library with its own report.
  assert.deepEqual(rule.rows.map(row => [row.label, row.place?.file]),
    [['A.ok', 'a.ml'], ['B.limit', 'b.ml'], ['Copy the option for a build', undefined]])
  const bare = report({reviews: undefined, unreviewed: 'unsupported'})
  bare.evidence.claims = []
  const partial = vox.read(bare, snapshot, 'f')
  assert.equal(partial.functions.f.verdict, 'partial')
  assert.equal(vox.rule(partial, 'f'), null)
  assert.equal(vox.rule(vox.read(report({reviews: undefined}), snapshot, 'f'), 'f'), undefined)
  assert.match(partial.rows[0].label, /cannot show this rule/)
  assert.throws(() => vox.read(report({files: []}), snapshot, 'f'), /both AnTT/)
})

test('only a counterexample says that code is wrong', () => {
  const read = (code: string, extra = {}) => checked(vox.read({diagnostics: [{code, message: 'm', path: 'a.ml', span: [[2, 0], [2, 3]], ...extra}]}, snapshot, 'f'), 'f')
  const verdict = (code: string) => read(code).functions.f.verdict
  assert.deepEqual(['V110', 'V302', 'V303', 'V402', 'V201', 'V202', 'V301', 'V401', 'V501', 'V999'].map(verdict),
    ['refuted', 'open', 'open', 'open', 'unknown', 'unknown', 'unknown', 'unknown', 'unknown', 'unknown'])
  assert.deepEqual(read('V110').problems.map(p => [p.code, p.place.file]), [['V110', 'a.ml']])
  // A generated file isn't open here. Show the message without a place.
  const elsewhere = read('V302', {path: 'Code.antt'})
  assert.deepEqual([elsewhere.problems, elsewhere.rows[0].label], [[], 'm'])
  // A failed proof says nothing about an approval, and an approval must not hide the counterexample.
  const show = (result: Result<Judged>, saved: Pick<Approval, 'digest'>) => headline(result.functions.f, standing(vox.rule(result, 'f'), saved)).sentence
  assert.equal(show(read('V110'), {digest}), 'Counterexample')
  assert.equal(show(vox.read(report({reviews: undefined, unreviewed: 'unsupported'}), snapshot, 'f'), {digest}), 'approved rule not compared')
  assert.equal(show(vox.read(report(), snapshot, 'f'), {digest: 'b'.repeat(64)}), 'approved rule changed')
})

test('an approval made with Vox 0.7.2 still holds', () => {
  const saved: Record<string, Approval & {function: string}> = {'vox.rule:["/x/privacy.ml","search"]': {function: 'Privacy.search', digest, sources: {'privacy.ml': 'old'}}}
  const approvals = new Approvals({get: key => saved[key], update: () => {}}, 'vox')
  const old = approvals.get('/x/privacy.ml', 'search')
  assert.deepEqual([standing({digest}, old), standing({digest: 'b'.repeat(64)}, old), standing(undefined, old)],
    ['approved', 'changed', 'removed'])
})
