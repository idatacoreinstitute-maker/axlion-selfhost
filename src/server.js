// Local-only server for Axlion Self-Host. Binds 127.0.0.1, never the network.
const http = require('http');
const fs = require('fs');
const path = require('path');
const brain = require('./brain');

function createServer(configDir) {
  let settings = brain.loadSettings(configDir);
  const send = (res, code, obj) => { res.writeHead(code, { 'content-type': 'application/json' }); res.end(JSON.stringify(obj)); };
  const body = req => new Promise(ok => { let d = ''; req.on('data', c => d += c); req.on('end', () => { try { ok(JSON.parse(d || '{}')); } catch { ok({}); } }); });

  return http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://127.0.0.1');
    try {
      if (url.pathname === '/' || url.pathname === '/index.html') {
        res.writeHead(200, { 'content-type': 'text/html' });
        return res.end(fs.readFileSync(path.join(__dirname, 'index.html')));
      }
      if (url.pathname === '/api/settings' && req.method === 'GET') return send(res, 200, brain.publicSettings(settings));
      if (url.pathname === '/api/settings' && req.method === 'POST') {
        const b = await body(req);
        if (!b.byokKey) b.byokKey = settings.byokKey; // keep saved key when field left blank
        settings = brain.saveSettings(configDir, b);
        return send(res, 200, brain.publicSettings(settings));
      }
      if (url.pathname === '/api/ollama') return send(res, 200, await brain.detectOllama());
      if (url.pathname === '/api/chat' && req.method === 'POST') {
        const b = await body(req);
        const messages = [{ role: 'system', content: 'You are Astra, the everyday brain inside Axlion Self-Host. Be helpful and honest.' },
          ...(b.messages || [])];
        return send(res, 200, await brain.chat(settings, messages));
      }
      if (url.pathname === '/api/test' && req.method === 'POST') {
        const r = await brain.chat(settings, [{ role: 'user', content: 'Say OK in one word.' }]);
        return send(res, 200, { ok: true, lane: r.lane, reply: r.text.slice(0, 80) });
      }
      if (url.pathname === '/api/source' && req.method === 'POST') {
        const srcDir = __dirname;
        try { require('child_process').spawn(process.platform === 'win32' ? 'explorer' : process.platform === 'darwin' ? 'open' : 'xdg-open', [srcDir], { detached: true }).unref(); } catch {}
        return send(res, 200, { path: srcDir });
      }
      send(res, 404, { error: 'not found' });
    } catch (e) { send(res, 500, { error: String(e.message || e) }); }
  });
}
module.exports = { createServer };
