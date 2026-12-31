const assert = require('assert');
const fs = require('fs'); const os = require('os'); const path = require('path');
const brain = require('../src/brain');
(async () => {
  // Ollama detect mock: running with models
  const okFetch = async () => ({ ok: true, json: async () => ({ models: [{ name: 'mistral' }, { name: 'llama3.2:3b' }] }) });
  let d = await brain.detectOllama(okFetch);
  assert.equal(d.running, true); assert.deepEqual(d.models, ['mistral', 'llama3.2:3b']);
  // Ollama detect mock: not installed
  d = await brain.detectOllama(async () => { throw new Error('ECONNREFUSED'); });
  assert.equal(d.running, false); assert.match(d.error, /ollama\.com/);
  // BYOK request shape + auth header, key only in header
  let seen;
  const byokFetch = async (url, opts) => { seen = { url, opts };
    return { ok: true, json: async () => ({ choices: [{ message: { content: 'hi' } }] }) }; };
  const r = await brain.chat({ mode: 'byok', byokEndpoint: 'https://example.test/v1/', byokModel: 'm1', byokKey: 'sk-test' },
    [{ role: 'user', content: 'yo' }], byokFetch);
  assert.equal(r.text, 'hi'); assert.equal(seen.url, 'https://example.test/v1/chat/completions');
  assert.equal(seen.opts.headers.authorization, 'Bearer sk-test');
  assert.equal(JSON.parse(seen.opts.body).model, 'm1');
  // Ollama chat shape
  const ollamaFetch = async (url, opts) => { seen = { url, opts };
    return { ok: true, json: async () => ({ message: { content: 'local hi' } }) }; };
  const r2 = await brain.chat({ mode: 'ollama', ollamaModel: 'mistral' }, [{ role: 'user', content: 'yo' }], ollamaFetch);
  assert.equal(r2.text, 'local hi'); assert.match(seen.url, /11434\/api\/chat/);
  // Settings persistence + key never in public view
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'axlion-sh-'));
  brain.saveSettings(dir, { mode: 'byok', byokKey: 'sk-secret', byokModel: 'm', byokEndpoint: 'https://x/v1' });
  const loaded = brain.loadSettings(dir);
  assert.equal(loaded.byokKey, 'sk-secret');
  assert.equal(brain.publicSettings(loaded).byokKey, undefined);
  assert.equal(brain.publicSettings(loaded).byokKeySet, true);
  // No keys in repo sources
  for (const f of ['src/brain.js', 'src/server.js', 'src/main.js', 'src/index.html', 'package.json']) {
    const t = fs.readFileSync(path.join(__dirname, '..', f), 'utf8');
    assert.ok(!/sk-[A-Za-z0-9]{10,}/.test(t), f + ' must not contain a key');
  }
  console.log('axlion-selfhost tests: 6/6 pass');
})().catch(e => { console.error(e); process.exit(1); });
