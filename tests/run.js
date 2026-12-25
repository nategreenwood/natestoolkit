// Runs the addon's behaviour tests: loads every file in the TOC into a Lua interpreter with a stand-in for the
// WoW API (tests/wow_stub.lua), then runs tests/*_test.lua. Nothing here ships with the addon.
//   npm install --no-save fengari@0.1.5
//   node tests/run.js [path to fengari [one test file]]
// Exits with code 1 if a test fails.
const fs = require('fs');
const path = require('path');
const { execFile } = require('child_process');
const fengari = require(path.resolve(process.argv[2] || 'node_modules/fengari'));
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;

const root = path.resolve(__dirname, '..');
const addon = path.join(root, 'NatesToolkit');

function run(testFile) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  const pop = () => { const s = to_jsstring(lauxlib.luaL_tolstring(L, -1)); lua.lua_pop(L, 2); return s; };
  // Runs a Lua file with the arguments that `push` leaves on the stack.
  const load = (file, push) => {
    const src = fs.readFileSync(file);
    if (lauxlib.luaL_loadbuffer(L, src, null, to_luastring('@' + path.basename(file))) !== lua.LUA_OK) throw new Error(pop());
    const n = push ? push() : 0;
    if (lua.lua_pcall(L, n, 0, 0) !== lua.LUA_OK) throw new Error(pop());
  };
  load(path.join(__dirname, 'wow_stub.lua'));
  lua.lua_newtable(L);
  lua.lua_setglobal(L, to_luastring('NTK_TEST_NS'));
  const toc = fs.readFileSync(path.join(addon, 'NatesToolkit.toc'), 'utf8');
  for (const f of toc.split(/\r?\n/).map(s => s.trim()).filter(s => s.endsWith('.lua'))) {
    load(path.join(addon, f), () => {
      lua.lua_pushstring(L, to_luastring('NatesToolkit'));
      lua.lua_getglobal(L, to_luastring('NTK_TEST_NS'));
      return 2;
    });
  }
  load(path.join(__dirname, 'bags_setup.lua'));
  load(testFile);
  lua.lua_getglobal(L, to_luastring('TEST_FAILED'));
  return lua.lua_tointeger(L, -1);
}

// With a file name: runs that one here. Without: every file at the same time, each in its own process.
const only = process.argv[3];
if (only) {
  process.exitCode = run(path.join(__dirname, only)) ? 1 : 0;
} else {
  for (const f of fs.readdirSync(__dirname).filter(f => f.endsWith('_test.lua'))) {
    const args = [__filename, process.argv[2] || 'node_modules/fengari', f];
    execFile(process.execPath, args, { timeout: 90000 }, (err, stdout, stderr) => {
      console.log(f + '\n' + stdout + stderr + (err && err.killed ? '  FAIL took longer than 90 s\n' : ''));
      if (err) process.exitCode = 1;
    });
  }
}
