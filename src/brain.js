// Axlion Self-Host brain layer: Local Ollama + BYOK. No keys in repo —
// BYOK key lives only in the user's local config file on their machine.
const fs = require('fs');
const path = require('path');

const OLLAMA_URL = 'http://localhost:11434';
const RECOMMENDED = [
  { model: 'mistral', note: 'Mistral 7B — good everyday brain, ~4.1GB download, wants 8GB+ RAM' },
  { model: 'llama3.2:3b', note: 'Llama 3.2 3B — lighter, ~2GB, runs on weaker laptops' },
  { model: 'qwen2.5:7b', note: 'Qwen 2.5 7B — strong coder, ~4.7GB, wants 8GB+ RAM' },
];

function settingsPath(dir) { return path.join(dir, 'axlion-selfhost-settings.json'); }
function loadSettings(dir) {
  try { return JSON.parse(fs.readFileSync(settingsPath(dir), 'utf8')); }
  catch { return { mode: null, ollamaModel: 'mistral', byokEndpoint: 'https://api.openai.com/v1', byokModel: '', byokKey: '' }; }
}
function saveSettings(dir, s) {
  fs.mkdirSync(dir, { recursive: true });
  const clean = { mode: s.mode || null, ollamaModel: s.ollamaModel || 'mistral', appName: s.appName || 'Axlion', accent: s.accent || '#111111', welcome: s.welcome || 'Your machine, your brain.', logo: (s.logo||'').slice(0,400000),
    byokEndpoint: s.byokEndpoint || 'https://api.openai.com/v1', byokModel: s.byokModel || '', byokKey: s.byokKey || '' };
  fs.writeFileSync(settingsPath(dir), JSON.stringify(clean, null, 2), { mode: 0o600 });
  return clean;
}
function publicSettings(s) { const { byokKey, ...rest } = s; return { ...rest, byokKeySet: Boolean(byokKey) }; }

async function detectOllama(fetchFn = fetch, base = OLLAMA_URL) {
  try {
    const r = await fetchFn(`${base}/api/tags`, { signal: AbortSignal.timeout(3000) });
    if (!r.ok) return { running: false, models: [], error: `Ollama answered ${r.status}` };
    const d = await r.json();
    return { running: true, models: (d.models || []).map(m => m.name), recommended: RECOMMENDED };
  } catch { return { running: false, models: [], recommended: RECOMMENDED,
    error: 'Ollama not reachable at localhost:11434 — install it from ollama.com, then pull a model.' }; }
}

function ollamaChatBody(model, messages) { return { model, messages, stream: false }; }
function byokChatBody(model, messages) { return { model, messages, temperature: 0.6 }; }

async function chat(settings, messages, fetchFn = fetch) {
  if (settings.mode === 'ollama') {
    const r = await fetchFn(`${OLLAMA_URL}/api/chat`, { method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(ollamaChatBody(settings.ollamaModel, messages)),
      signal: AbortSignal.timeout(120000) });
    if (!r.ok) throw new Error(`Local brain error ${r.status}. Is the model pulled? Run: ollama pull ${settings.ollamaModel}`);
    const d = await r.json();
    return { text: d.message?.content || '', lane: 'local' };
  }
  if (settings.mode === 'byok') {
    if (!settings.byokKey) throw new Error('No BYOK key saved yet — add it in Settings.');
    const base = settings.byokEndpoint.replace(/\/$/, '');
    const r = await fetchFn(`${base}/chat/completions`, { method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${settings.byokKey}` },
      body: JSON.stringify(byokChatBody(settings.byokModel, messages)),
      signal: AbortSignal.timeout(60000) });
    if (!r.ok) throw new Error(`BYOK endpoint error ${r.status} — check key, endpoint, and model name.`);
    const d = await r.json();
    return { text: d.choices?.[0]?.message?.content || '', lane: 'byok' };
  }
  throw new Error('Pick a brain first: Local (Ollama) or BYOK in Settings.');
}

module.exports = { OLLAMA_URL, RECOMMENDED, loadSettings, saveSettings, publicSettings,
  detectOllama, ollamaChatBody, byokChatBody, chat };
