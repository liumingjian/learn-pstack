#!/usr/bin/env node
const url = process.argv[2];
if (!url) {
  console.error("Usage: node src/check-health.mjs <url>");
  process.exit(2);
}

try {
  const res = await fetch(url);
  console.log(`HTTP ${res.status}`);
  process.exit(0);
} catch (err) {
  console.error(`Request failed: ${err.message}`);
  process.exit(1);
}
