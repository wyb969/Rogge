// Keep the campaign result scoped to the active iframe. A replay, menu
// preview or stale close event cannot overwrite the previous visit.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';

const read = file => readFileSync(new URL('../../lantern/' + file, import.meta.url), 'utf8');
const modules = Object.fromEntries(['score','trial','night','dance','bells','game'].map(k => [k, read(k+'.mjs')]));
const canvas = {inert:false, focus() {}};
let frame;
const document = {
  getElementById() { return canvas; },
  createElement() { return {style:{}, contentWindow:{focus() {}}, remove() {}, focus() {}}; },
  body: {append(child) { frame = child; }}
};
const window = {};
runInNewContext(read('host.js'), {window, document, Blob, URL, console});
const host = window.RoggeLantern;
const replies = [];
let stale = null;
for (const [afterDemon, win] of [[false,true],[true,false],[true,true],[true,false]]) {
  assert.equal(host.open(JSON.stringify({afterDemon, modules, html:read('index.html')}), value => replies.push(value)),true);
  const current = frame.contentWindow;
  assert.equal(canvas.inert,true);
  assert.equal(host.open('{}',()=>{}), false);
  host.ready(current);
  host.clearTrial(stale);
  host.leave(stale);
  assert.equal(canvas.inert,true);
  if (win) host.clearTrial(current);
  host.leave(current);
  host.leave(current);
  assert.equal(canvas.inert,false);
  assert.equal(host.config,undefined);
  stale = current;
}
assert.deepEqual(replies,[false,false,true,false]);
console.log('OK: only the current campaign iframe can return a full clear, once.');
