import { strict as assert } from 'node:assert'
import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { randomBytes, randomUUID } from 'node:crypto'
import { mkdtemp, writeFile, rm } from 'node:fs/promises'
import { createServer } from 'node:http'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const folder = await mkdtemp(join(tmpdir(), 'blood-read-'))
const token = randomBytes(32).toString('base64url')
const id = randomUUID()
const health = { ok: true, pid: process.pid, apiVersion: 1, serviceVersion: '1.0.0', serviceType: 'desktop' }
const payload = { kind: 'task-to-land', workflows: [{ id, title: 'Local test', lanes: [] }] }
let reads = 0
let revoked = false
const server = createServer((req, res) => {
    assert.equal(req.method, 'GET')
    if (req.url === '/health') {
        assert.equal(req.headers.authorization, undefined)
        res.end(JSON.stringify(health))
        return
    }
    assert.equal(req.url, '/v1/task-workflows?workflowId=' + id)
    assert.equal(req.headers.authorization, 'Bearer ' + token)
    reads++
    if (revoked) { res.writeHead(401); res.end(token); return }
    res.end(JSON.stringify(payload, null, 2))
})
const run = async (args, input = '', expected = 0) => {
    // A short-lived command can exit before an empty write reaches its pipe.
    // Only MCP consumes stdin. Keep real write failures observable.
    const child = spawn(process.argv[2], args, { stdio: [input ? 'pipe' : 'ignore', 'pipe', 'pipe'], env: { ...process.env, GIT_LIZARD_STATE_DIR: folder }, timeout: 8000 })
    let out = '', err = ''
    child.stdout.on('data', data => { out += data })
    child.stderr.on('data', data => { err += data })
    if (input) child.stdin.end(input)
    const [code] = await once(child, 'close')
    assert(!(out + err).includes(token))
    assert.equal(code, expected, err)
    return out
}
try {
    server.listen(0, '127.0.0.1')
    await once(server, 'listening')
    const url = 'http://127.0.0.1:' + server.address().port
    const configure = async address => {
        const { ok, ...state } = health
        await writeFile(join(folder, 'desktop-service.json'), JSON.stringify({ ...state, version: 1, url: address, token }), { mode: 0o600 })
    }
    const args = ['tasks', '--workflow', id, '--json']
    await configure(url)
    assert.deepEqual(JSON.parse(await run(args)), payload)
    const messages = [
        { id: 1, method: 'initialize', params: { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'fixture', version: '1' } } },
        { method: 'notifications/initialized' },
        { id: 2, method: 'tools/call', params: { name: 'task_to_land_readiness', arguments: { workflowId: id } } }
    ].map(m => JSON.stringify({ jsonrpc: '2.0', ...m })).join('\n') + '\n'
    const lines = (await run(['mcp', '--reviews'], messages)).trim().split('\n').map(JSON.parse)
    assert.deepEqual(lines.at(-1).result.structuredContent, payload)
    revoked = true
    await run(args, '', 2)
    await configure(url + '/extra')
    await run(args, '', 2)
    assert.equal(reads, 3)
    console.log('Desktop workflow discovery, CLI, MCP, redaction and revocation passed.')
} finally {
    server.close()
    await rm(folder, { recursive: true, force: true })
}
