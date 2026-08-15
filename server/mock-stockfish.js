#!/usr/bin/env node
// Test-only fake UCI engine: speaks just enough of the protocol to exercise
// the server (uci/isready/go). NOT used in production — the real Stockfish
// binary is. Kept out of the Docker image via .dockerignore.
'use strict';
let buf = '';
process.stdin.on('data', (d) => {
  buf += d.toString();
  let i;
  while ((i = buf.indexOf('\n')) >= 0) {
    const line = buf.slice(0, i).trim();
    buf = buf.slice(i + 1);
    handle(line);
  }
});
function out(s) { process.stdout.write(s + '\n'); }
function handle(cmd) {
  if (cmd === 'uci') { out('id name MockFish'); out('uciok'); }
  else if (cmd === 'isready') out('readyok');
  else if (cmd.startsWith('go')) {
    // Pretend to think, then return a plausible opening move.
    setTimeout(() => out('bestmove e2e4 ponder e7e5'), 40);
  }
  else if (cmd === 'quit') process.exit(0);
}
