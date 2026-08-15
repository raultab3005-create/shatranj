'use strict';
const express = require('express');
const { EnginePool } = require('./engine');
const { createRateLimiter, createUsageTracker } = require('./middleware');
const { looksLikeFen, clampMovetime } = require('./validate');

const PORT = Number(process.env.PORT || 8080);
const API_KEY = process.env.API_KEY || ''; // if set, required on /bestmove
const POOL_SIZE = Number(process.env.POOL_SIZE || 2);
const MAX_MOVETIME = Number(process.env.MAX_MOVETIME_MS || 4000);
const DEFAULT_MOVETIME = Number(process.env.DEFAULT_MOVETIME_MS || 1500);
const RATE_WINDOW_MS = Number(process.env.RATE_WINDOW_MS || 60000);
const RATE_MAX = Number(process.env.RATE_MAX || 60); // requests per window per key/ip

const app = express();
// Trust the platform's proxy so req.ip reflects the real client (X-Forwarded-For).
app.set('trust proxy', 1);
app.use(express.json({ limit: '16kb' }));

const usage = createUsageTracker();
app.use(usage.middleware);
const rateLimit = createRateLimiter({ windowMs: RATE_WINDOW_MS, max: RATE_MAX });

let pool = null;
let engineOk = false;

app.get('/health', (_req, res) => {
  res.json({ status: engineOk ? 'ok' : 'starting', poolSize: POOL_SIZE });
});

// Protected usage stats (requires the API key when one is set).
app.get('/stats', (req, res) => {
  if (API_KEY && req.get('x-api-key') !== API_KEY) {
    return res.status(401).json({ error: 'unauthorized' });
  }
  res.json({ ...usage.counters, uptimeSec: Math.round(process.uptime()) });
});

app.post('/bestmove', rateLimit, async (req, res) => {
  if (API_KEY && req.get('x-api-key') !== API_KEY) {
    return res.status(401).json({ error: 'unauthorized' });
  }
  if (!engineOk || !pool) {
    return res.status(503).json({ error: 'engine not ready' });
  }
  const { fen } = req.body || {};
  if (!looksLikeFen(fen)) {
    return res.status(400).json({ error: 'invalid fen' });
  }
  const movetimeMs = clampMovetime(req.body.movetimeMs, DEFAULT_MOVETIME, MAX_MOVETIME);

  try {
    const result = await pool.run(fen.trim(), movetimeMs);
    if (!result) return res.status(422).json({ error: 'no move (game over?)' });
    res.json(result);
  } catch (e) {
    res.status(500).json({ error: 'engine error' });
  }
});

async function main() {
  try {
    pool = await new EnginePool(POOL_SIZE, {}).start();
    engineOk = true;
    console.log(`Stockfish pool ready (size ${POOL_SIZE})`);
  } catch (e) {
    engineOk = false;
    console.error('Failed to start Stockfish:', e.message);
    // Keep serving /health so the platform can report the failure instead of
    // crash-looping; /bestmove will return 503 until fixed.
  }
  app.listen(PORT, () => console.log(`Listening on :${PORT}`));
}

process.on('SIGTERM', () => { if (pool) pool.stopAll(); process.exit(0); });
process.on('SIGINT', () => { if (pool) pool.stopAll(); process.exit(0); });

main();
