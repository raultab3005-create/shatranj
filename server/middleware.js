'use strict';

// Dependency-free, in-memory sliding-window rate limiter. Keyed by API key when
// present, otherwise by client IP. Good enough for a single instance; if you
// run multiple instances, move this to Redis.
function createRateLimiter({ windowMs, max }) {
  const hits = new Map(); // key -> number[] (timestamps)

  // Periodic cleanup so the map can't grow unbounded.
  const sweep = setInterval(() => {
    const cutoff = Date.now() - windowMs;
    for (const [key, arr] of hits) {
      const kept = arr.filter((t) => t > cutoff);
      if (kept.length) hits.set(key, kept);
      else hits.delete(key);
    }
  }, windowMs);
  if (sweep.unref) sweep.unref();

  return function rateLimit(req, res, next) {
    const key = req.get('x-api-key') || req.ip || 'anon';
    const now = Date.now();
    const cutoff = now - windowMs;
    const arr = (hits.get(key) || []).filter((t) => t > cutoff);
    if (arr.length >= max) {
      const retryMs = arr[0] + windowMs - now;
      res.set('Retry-After', Math.ceil(retryMs / 1000));
      return res.status(429).json({ error: 'rate limited' });
    }
    arr.push(now);
    hits.set(key, arr);
    next();
  };
}

// Tracks simple usage counters and logs one concise JSON line per request.
function createUsageTracker() {
  const counters = {
    startedAt: new Date().toISOString(),
    total: 0,
    ok: 0,
    errors: 0,
    rateLimited: 0,
    byStatus: {},
  };

  function middleware(req, res, next) {
    const start = Date.now();
    res.on('finish', () => {
      counters.total++;
      counters.byStatus[res.statusCode] =
        (counters.byStatus[res.statusCode] || 0) + 1;
      if (res.statusCode === 429) counters.rateLimited++;
      else if (res.statusCode >= 500) counters.errors++;
      else if (res.statusCode < 400) counters.ok++;
      // One structured line — easy to grep or ship to a log service.
      console.log(
        JSON.stringify({
          t: new Date().toISOString(),
          ip: req.ip,
          method: req.method,
          path: req.path,
          status: res.statusCode,
          ms: Date.now() - start,
        })
      );
    });
    next();
  }

  return { counters, middleware };
}

module.exports = { createRateLimiter, createUsageTracker };
