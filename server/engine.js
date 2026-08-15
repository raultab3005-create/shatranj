'use strict';
const { spawn } = require('child_process');

// Wraps a single Stockfish process and talks UCI to it. Requests are
// serialised per engine (one search at a time), so the caller should use a
// small pool for concurrency.
class Engine {
  constructor(opts = {}) {
    this.path = opts.path || process.env.STOCKFISH_PATH || 'stockfish';
    this.args = opts.args || [];
    this.threads = opts.threads || Number(process.env.SF_THREADS || 1);
    this.hashMb = opts.hashMb || Number(process.env.SF_HASH_MB || 64);
    this.skill = opts.skill ?? Number(process.env.SF_SKILL || 20);
    this.proc = null;
    this.buffer = '';
    this.listeners = [];
    this.ready = false;
    this.busy = false;
  }

  start() {
    return new Promise((resolve, reject) => {
      try {
        this.proc = spawn(this.path, this.args, { stdio: ['pipe', 'pipe', 'pipe'] });
      } catch (e) {
        return reject(e);
      }
      this.proc.on('error', reject);
      this.proc.stdout.on('data', (d) => this._onData(d));
      this.proc.stderr.on('data', () => {}); // ignore engine chatter

      const onLine = (line) => {
        if (line === 'uciok') {
          this.send(`setoption name Threads value ${this.threads}`);
          this.send(`setoption name Hash value ${this.hashMb}`);
          this.send(`setoption name Skill Level value ${this.skill}`);
          this.send(`setoption name UCI_LimitStrength value false`);
          this.send('isready');
        } else if (line === 'readyok') {
          this.ready = true;
          this._off(onLine);
          resolve(this);
        }
      };
      this._on(onLine);
      this.send('uci');

      // Never hang on a broken binary.
      setTimeout(() => {
        if (!this.ready) reject(new Error('engine start timeout'));
      }, 10000);
    });
  }

  _on(fn) { this.listeners.push(fn); }
  _off(fn) { this.listeners = this.listeners.filter((f) => f !== fn); }

  _onData(chunk) {
    this.buffer += chunk.toString();
    let idx;
    while ((idx = this.buffer.indexOf('\n')) >= 0) {
      const line = this.buffer.slice(0, idx).replace(/\r$/, '').trim();
      this.buffer = this.buffer.slice(idx + 1);
      if (line) for (const fn of [...this.listeners]) fn(line);
    }
  }

  send(cmd) {
    if (this.proc && this.proc.stdin.writable) this.proc.stdin.write(cmd + '\n');
  }

  // Returns { bestmove, from, to, promotion } or null.
  bestMove(fen, movetimeMs) {
    return new Promise((resolve) => {
      if (!this.ready) return resolve(null);
      this.busy = true;
      let done = false;
      const finish = (val) => {
        if (done) return;
        done = true;
        this._off(onLine);
        clearTimeout(timer);
        this.busy = false;
        resolve(val);
      };
      const onLine = (line) => {
        if (line.startsWith('bestmove')) {
          const uci = line.split(/\s+/)[1] || '';
          if (uci.length < 4 || uci === '(none)') return finish(null);
          finish({
            bestmove: uci,
            from: uci.slice(0, 2),
            to: uci.slice(2, 4),
            promotion: uci.length > 4 ? uci.slice(4, 5) : undefined,
          });
        }
      };
      this._on(onLine);
      this.send('ucinewgame');
      this.send(`position fen ${fen}`);
      this.send(`go movetime ${movetimeMs}`);
      const timer = setTimeout(() => {
        this.send('stop');
        finish(null);
      }, movetimeMs + 4000);
    });
  }

  stop() {
    try { this.send('quit'); this.proc && this.proc.kill(); } catch (_) {}
  }
}

// Simple pool + FIFO queue so concurrent requests don't collide.
class EnginePool {
  constructor(size, opts) {
    this.size = size;
    this.opts = opts;
    this.engines = [];
    this.queue = [];
  }

  async start() {
    for (let i = 0; i < this.size; i++) {
      const e = new Engine(this.opts);
      await e.start();
      this.engines.push(e);
    }
    return this;
  }

  _free() { return this.engines.find((e) => !e.busy); }

  run(fen, movetimeMs) {
    return new Promise((resolve) => {
      const tryRun = () => {
        const e = this._free();
        if (!e) { this.queue.push(tryRun); return; }
        e.bestMove(fen, movetimeMs).then((res) => {
          resolve(res);
          const next = this.queue.shift();
          if (next) next();
        });
      };
      tryRun();
    });
  }

  stopAll() { this.engines.forEach((e) => e.stop()); }
}

module.exports = { Engine, EnginePool };
