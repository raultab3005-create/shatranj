'use strict';

// Light request validation shared by the server and the tests.

// Cheap FEN sanity check — full legality is the engine's job, but we reject
// obviously bad input before spawning a search.
function looksLikeFen(fen) {
  if (typeof fen !== 'string' || fen.length < 10 || fen.length > 100) return false;
  const parts = fen.trim().split(/\s+/);
  if (parts.length < 2) return false;
  const ranks = parts[0].split('/');
  if (ranks.length !== 8) return false;
  return /^[wb]$/.test(parts[1]);
}

// Clamp a requested think time into [100, max] ms, defaulting bad input.
function clampMovetime(value, def, max) {
  let ms = Number(value ?? def);
  if (!Number.isFinite(ms)) ms = def;
  return Math.max(100, Math.min(max, ms));
}

module.exports = { looksLikeFen, clampMovetime };
