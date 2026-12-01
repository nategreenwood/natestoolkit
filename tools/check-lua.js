// Checks every .lua file in a folder for Lua 5.1 syntax errors (WoW uses Lua 5.1).
// Usage: node tools/check-lua.js <path to luaparse> <folder>
//   npm install --no-save luaparse@0.3.1
//   node tools/check-lua.js node_modules/luaparse NatesToolkit
// Exits with code 1 if any file fails, which makes a CI run fail.
const fs = require('fs');
const path = require('path');
const luaparse = require(path.resolve(process.argv[2] || 'node_modules/luaparse'));
const dir = process.argv[3] || 'NatesToolkit';

const files = fs.readdirSync(dir).filter(f => f.endsWith('.lua'));
let failed = 0;
for (const f of files) {
  const src = fs.readFileSync(path.join(dir, f), 'utf8');
  try {
    luaparse.parse(src, { luaVersion: '5.1' });
    console.log(`ok    ${f}`);
  } catch (e) {
    failed++;
    console.log(`ERROR ${f}: ${e.message}`);
  }
}
console.log(`${files.length - failed}/${files.length} files OK`);
process.exit(failed ? 1 : 0);
