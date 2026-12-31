// Run with Node. The test uses a synthetic clipboard, never the host clipboard.
const assert = require("node:assert/strict");
const {readFileSync} = require("node:fs");
const vm = require("node:vm");
const script = readFileSync(__dirname + "/../desktop/root/usr/share/selkies/web/text-transfer.js", "utf8");
const link = "https://example.org/path?a=1&b=2#section";
let keydown, reads = 0;
const sent = [];
const window = {addEventListener(type, fn) { if (type === "keydown") keydown = fn; }};
window.top = window;
vm.runInNewContext(script, {
  window, location: {hostname: "127.0.0.1"},
  document: {hasFocus: () => true, createElement: () => ({style: {}, remove() {}, setAttribute() {}})},
  navigator: {platform: "MacIntel", clipboard: {async readText() { reads++; return link; }}},
  fetch(url, options) { sent.push([url, options.body, options.cache]); return {ok: true}; }
});

async function test() {
  const event = {code: "KeyV", key: "√", metaKey: true, altKey: true, isTrusted: true};
  await keydown({...event, altKey: false});
  await keydown({...event, isTrusted: false});
  assert.equal(reads, 0);
  let intercepted = 0;
  const press = {...event, preventDefault() {}, stopImmediatePropagation() { intercepted++; }};
  await keydown(press);
  await keydown({...press, repeat: true});
  assert.equal(intercepted, 2);
  assert.equal(reads, 1);
  assert.deepEqual(sent, [["/text/insert", link, "no-store"]]);
}
test().catch(error => { console.error(error); process.exitCode = 1; });
