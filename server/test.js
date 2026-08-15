'use strict';
// Minimal, dependency-free test suite. Run with `npm test`.
const assert = require('assert');
const path = require('path');
const { createRateLimiter, createUsageTracker } = require('./middleware');
const { looksLikeFen, clampMovetime } = require('./validate');
const { EnginePool } = require('./engine');

let failures = 0;
async function check(name, fn) {
  try {
    await fn();
    console.log('PASS', name);
  } catch (e) {
    failures++;
    console.error('FAIL', name, '-', e.message);
  }
}

(async () => {
  await check('looksLikeFen accepts/rejects correctly', () => {
    assert.ok(looksLikeFen('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'));
    assert.ok(looksLikeFen('8/8/8/8/8/8/8/8 b - - 0 1'));
    assert.ok(!looksLikeFen('garbage'));
    assert.ok(!looksLikeFen('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP w KQkq - 0 1')); // 7 ranks
    assert.ok(!looksLikeFen('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR x - - 0 1')); // bad side
  });

  await check('clampMovetime clamps and defaults', () => {
    assert.strictEqual(clampMovetime(999999, 1500, 4000), 4000);
    assert.strictEqual(clampMovetime(5, 1500, 4000), 100);
    assert.strictEqual(clampMovetime('abc', 1500, 4000), 1500);
    assert.strictEqual(clampMovetime(2000, 1500, 4000), 2000);
  });

  await check('rate limiter allows up to max then 429s', () => {
    const rl = createRateLimiter({ windowMs: 60000, max: 3 });
    const statuses = [];
    for (let i = 0; i < 5; i++) {
      const req = { get: () => undefined, ip: '9.9.9.9' };
      let status = 200;
      const res = { set() {}, status(c) { status = c; return this; }, json() {} };
      rl(req, res, () => {});
      statuses.push(status);
    }
    assert.deepStrictEqual(statuses, [200, 200, 200, 429, 429]);
  });

  await check('usage tracker tallies by status', () => {
    const EventEmitter = require('events');
    const u = createUsageTracker();
    const fire = (s) => {
      const res = new EventEmitter();
      res.statusCode = s;
      u.middleware({ ip: '1.1.1.1', method: 'POST', path: '/x' }, res, () => {});
      res.emit('finish');
    };
    fire(200); fire(429); fire(500); fire(400);
    assert.strictEqual(u.counters.total, 4);
    assert.strictEqual(u.counters.ok, 1);
    assert.strictEqual(u.counters.rateLimited, 1);
    assert.strictEqual(u.counters.errors, 1);
  });

  await check('engine pool returns a move (mock engine)', async () => {
    const mock = path.join(__dirname, 'mock-stockfish.js');
    // Run the mock via node so we don't depend on the file's execute bit
    // (which git may drop on Windows checkouts).
    const pool = await new EnginePool(1, {
      path: process.execPath,
      args: [mock],
    }).start();
    const r = await pool.run(
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
      300
    );
    pool.stopAll();
    assert.ok(r && r.from === 'e2' && r.to === 'e4', 'expected e2e4, got ' + JSON.stringify(r));
  });

  if (failures) {
    console.error(`\n${failures} test(s) failed`);
    process.exit(1);
  }
  console.log('\nAll tests passed');
  process.exit(0);
})();
