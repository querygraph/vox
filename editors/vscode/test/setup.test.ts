import assert from 'node:assert/strict'
import os from 'node:os'
import test from 'node:test'
import * as runner from '../runner.ts'

function probe(data: unknown, status = 0) {
  const line = JSON.stringify(data)
  const script = `if (process.argv.slice(1).join(' ') !== 'doctor --editor --json') process.exit(9)
    console.log(${JSON.stringify(line)})
    process.exitCode = ${status}`
  const tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  return runner.checkSetup(tool, {cwd: os.tmpdir()}, new AbortController().signal)
}

test('setup requires two explicit successes and never interprets a proof as a setup report', async () => {
  const good = {ok: true, detail: 'ok'}
  const both = {OxCaml: good, AnTT: good}
  assert.deepEqual(await probe(both), both)
  await assert.rejects(probe({proof: true}), /Missing OxCaml/)
  await assert.rejects(probe({OxCaml: good}), /Missing AnTT/)
  await assert.rejects(probe({OxCaml: good, AnTT: {ok: 'false', detail: 'wrong'}}), /Missing AnTT/)
  await assert.rejects(probe({OxCaml: good, AnTT: {ok: false, detail: 'Start Docker'}}, 2),
    /AnTT · Start Docker/)
  await assert.rejects(probe({OxCaml: {ok: false, detail: 'missing compiler'},
    AnTT: {ok: false, detail: 'Start Docker'}}, 2), /missing compiler\nAnTT · Start Docker/)
})

test('name the active proof host or local image', () => {
  const route = (env: NodeJS.ProcessEnv) => runner.destination({env})
  assert.equal(route({ANTT_SSH: 'remote', ANTT_CONTAINER: 'box'}), 'remote')
  assert.equal(route({ANTT_CONTAINER: 'box'}), 'box')
  assert.equal(route({VOX_ANTT_IMAGE: '/tmp/image.tar.gz'}), 'bundled Docker')
  assert.equal(route({ANTT_BIN: '/tools'}), 'local')
})
