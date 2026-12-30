'use strict';
// node tools/test_web_boot.cjs [path/to/export/index.html]
// Drive the real inline scripts with a fake clock and engine. No WebGL or network.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const html = fs.readFileSync(process.argv[2] || path.join(__dirname, 'rogge.html'), 'utf8');
if (!process.argv[2]) {
  // Required by package_offline_web.py and the release manifest check.
  assert.ok(html.includes('<script src="$GODOT_URL"></script>'));
  assert.ok(html.includes('const config = $GODOT_CONFIG;'));
}
// The authored display:grid/flex on .notice/.play must not override hidden.
assert.match(html, /#boot\s+\[hidden\]\s*\{\s*display:\s*none\s*!important/);
const scripts = Array.from(html.matchAll(/<script>([\s\S]*?)<\/script>/g), m => new vm.Script(
  m[1].replace('$GODOT_CONFIG', '{"args":[]}').replace('$GODOT_THREADS_ENABLED', 'false')
));
assert.ok(scripts.length >= 2);

function target() {
  const handlers = new Map();
  const key = (name, capture) => name + !!capture;
  return {
    addEventListener(name, fn, capture) { handlers.set(key(name, capture), fn); },
    removeEventListener(name, fn, capture) {
      if (handlers.get(key(name, capture)) === fn) handlers.delete(key(name, capture));
    },
    emit(type, code) {
      let prevented = false;
      const event = { type, code, target:this, preventDefault() { prevented = true; }, stopPropagation() {} };
      for (const capture of [true, false]) handlers.get(key(type, capture))?.(event);
      return prevented;
    },
    has(name) { return handlers.has(key(name, true)) || handlers.has(key(name, false)); }
  };
}

function boot({ language='en', search='', quiet=false, canvas=true, missing=[] }={}) {
  const gradient = () => ({ addColorStop() {} });
  const ctx = { fillRect() {}, drawImage() {}, createLinearGradient:gradient, createRadialGradient:gradient };
  const surface = { getContext:() => canvas ? ctx : null };
  const dom = {};
  for (const [tag,id] of html.matchAll(/<[^>]*\bid="([^"]+)"[^>]*>/g)) {
    const classes = new Set();
    dom[id] = {
      ...target(), ...surface, hidden:/\bhidden\b/.test(tag), textContent:'',
      classList:{ add:c=>classes.add(c), remove:c=>classes.delete(c) },
      style:{ setProperty() {} }, focus() {}, remove() { this.removed = true; }
    };
  }
  let now = 0, next = 0;
  const frames = new Map(), timers = new Map();
  const state = {
    dom, reloads:0,
    advance(ms) {
      now += ms;
      for (const [id,timer] of [...timers]) {
        if (timer.due <= now && timers.delete(id)) timer.fn();
      }
      for (const [id,fn] of [...frames]) if (frames.delete(id)) fn(now);
    },
    clean() {
      assert.ok(!win.RoggeBoot);
      assert.ok(!win.has('keydown') && !win.has('resize') && !dom.boot.has('pointerdown'));
      state.advance(1000);
      assert.equal(frames.size + timers.size, 0);
    }
  };
  const win = state.win = {
    ...target(), innerWidth:390, innerHeight:844, URLSearchParams,
    navigator:{ language }, location:{ search, reload() { state.reloads++; } },
    document:{ documentElement:{}, getElementById:id=>dom[id], createElement:()=>surface },
    Image:class { constructor() { this.width=16; this.height=24; } },
    matchMedia:()=>({ matches:quiet }), performance:{ now:()=>now },
    requestAnimationFrame(fn) { frames.set(++next,fn); return next; },
    cancelAnimationFrame:id=>frames.delete(id),
    setTimeout(fn,ms) { timers.set(++next,{ fn, due:now+ms }); return next; },
    clearTimeout:id=>timers.delete(id),
    Engine:class {
      static getMissingFeatures() { return missing; }
      constructor(config) { state.config=config; }
      startGame({onProgress}) {
        state.progress=onProgress;
        return new Promise((resolve,reject)=>{ state.start=resolve; state.reject=reject; });
      }
    }
  };
  win.window=win;
  vm.createContext(win);
  for (const script of scripts) script.runInContext(win);
  state.advance(50);
  return state;
}

async function test() {
  const reversal = boot({search:'?zh&practice=reversal'});
  assert.deepEqual([...reversal.config.args], ['--','--zh','--practice-reversal']);
  const guardians = boot({search:'?zh&practice=guardians'});
  assert.deepEqual([...guardians.config.args], ['--','--zh','--practice-guardians']);
  const whips = boot({search:'?zh&practice=five-whips'});
  assert.deepEqual([...whips.config.args], ['--','--zh','--practice-five-whips']);
  for (const frameFirst of [false,true]) {
    const b=boot({search:'?zh&practice=knight'});
    const {win,dom,progress}=b;
    assert.equal(b.config.canvas,dom.canvas);
    assert.deepEqual([...b.config.args],['--','--zh','--practice-knight']);
    assert.equal(win.document.documentElement.lang,'zh-CN');
    assert.equal(dom.play.hidden,false);
    assert.ok(win.emit('keydown','Space') && dom.boot.emit('pointerdown'));
    assert.ok(!win.emit('keydown','Enter'));
    progress(50,0);
    assert.equal(dom.pct.textContent,'');
    progress(60,100);
    progress(5,100);
    progress(NaN,100);
    assert.equal(dom.pct.textContent,'60%');
    assert.equal(dom.meter.value,60);
    progress(100,100);
    assert.equal(dom.pct.textContent,'99%');
    if (frameFirst) win.RoggeBoot.firstFrame();
    else await b.start();
    assert.equal(dom.pct.textContent,'99%');
    assert.ok(!dom.boot.removed);
    if (frameFirst) await b.start();
    else win.RoggeBoot.firstFrame();
    progress(1,100);
    assert.equal(dom.pct.textContent,'100%');
    b.clean();
    assert.ok(dom.boot.removed);
  }
  const atlas=boot({search:'?zh&practice=atlas'});
  assert.deepEqual([...atlas.config.args],['--','--zh','--practice-atlas']);
  await atlas.start();
  atlas.win.RoggeBoot.firstFrame();
  atlas.clean();

  const slow=boot({search:'?practice=unknown'});
  assert.deepEqual([...slow.config.args],[]);
  assert.equal(slow.win.document.documentElement.lang,'en');
  slow.advance(46000);
  assert.equal(slow.dom.notice.hidden,false);
  assert.equal(slow.reloads,0);
  slow.progress(1,10);
  assert.equal(slow.dom.notice.hidden,true);
  await slow.start();
  slow.advance(4000); // No frame callback from older packs.
  assert.equal(slow.dom.meter.value,100);
  slow.clean();
  assert.ok(slow.dom.boot.removed);

  const simple=boot({language:'zh-CN',canvas:false});
  assert.equal(simple.dom.play.hidden,true);
  simple.progress(3,4);
  assert.equal(simple.dom.meter.value,75);
  await simple.reject(new Error('download failed'));
  assert.match(simple.dom.reason.textContent,/download failed/);
  const unsupported=boot({missing:['WebGL2']});
  assert.match(unsupported.dom.reason.textContent,/WebGL2/);
  for (const failure of [simple,unsupported]) {
    failure.clean();
    assert.ok(!failure.dom.notice.hidden && !failure.dom.boot.removed);
    failure.dom.retry.emit('click');
    assert.equal(failure.reloads,1);
  }
  const quiet=boot({quiet:true});
  assert.ok(!quiet.win.emit('keydown','Space') && !quiet.dom.boot.emit('pointerdown'));
  await quiet.start();
  quiet.win.RoggeBoot.firstFrame();
  quiet.clean();
  console.log('WEB BOOT OK: progress, launch options, frame gating, fallback, retry, cleanup and reduced motion');
}
test().catch(error=>{ console.error(error); process.exitCode=1; });
