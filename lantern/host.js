// Loaded from the Web pack by JavaScriptBridge. All URLs are scoped to one
// visit. The same build works inside an itch iframe and on a local web server.
(() => {
  if (window.RoggeLantern) return;
  let active = null;

  function dispose() {
    const s = active;
    if (!s) return;
    active = null;
    s.frame.remove();
    s.fallback.remove();
    s.urls.forEach(url => URL.revokeObjectURL(url));
    s.canvas.inert = s.inert;
    s.canvas.focus({preventScroll:true});
  }

  function leave(source) {
    if (!active || active.frame.contentWindow !== source) return;
    const {done, cleared} = active;
    dispose();
    done(cleared);
  }

  function open(raw, done) {
    if (active) return false;
    const canvas = document.getElementById("canvas");
    const frame = document.createElement("iframe");
    const fallback = document.createElement("button");
    const urls = new Map();
    const data = JSON.parse(raw);
    active = {frame, fallback, urls, canvas, done, inert:canvas.inert, data, cleared:false};
    try {
      // Resolve the actual ES modules in dependency order, sharing a single
      // score module and preserving the same collision code used by Node tests.
      for (const name of ["score","trial","night","dance","bells","game"]) {
        if (!data.modules[name]) throw new Error("Missing Lantern module " + name);
        const source = data.modules[name].replace(/from ['"]\.\/(\w+)\.mjs['"]/g, (_, dep) => {
          if (!urls.has(dep)) throw new Error("Unresolved Lantern dependency " + dep);
          return 'from "' + urls.get(dep) + '"';
        });
        urls.set(name, URL.createObjectURL(new Blob([source], {type:"text/javascript"})));
      }
      const zh = data.lang === "zh_CN";
      frame.title = zh ? "千灯渡" : "Lanterns";
      frame.style.cssText = "position:fixed;inset:0;width:100%;height:100%;border:0;background:#0c1024;z-index:99990";
      frame.allowFullscreen = true;
      frame.srcdoc = data.html
        .replace('<link rel="stylesheet" href="style.css">', () => "<style>" + data.css + "</style>")
        .replaceAll("./title.woff", data.font).replaceAll("title.woff", data.font)
        .replaceAll("lantern.svg", data.lamp).replace("./game.mjs", urls.get("game"));
      // Remains reachable even if the browser refuses to boot a module.
      fallback.textContent = data.afterDemon ? (zh ? "返回结算" : "Back to results") : (zh ? "返回 ROGGE" : "Back to ROGGE");
      fallback.style.cssText = "position:fixed;left:12px;top:12px;z-index:99991;background:#10182c;color:#ffe1a6;padding:10px;border:1px solid";
      fallback.onclick = () => leave(frame.contentWindow);
      canvas.inert = true;
      if (document.fullscreenElement === canvas) document.exitFullscreen().catch(()=>{});
      document.body.append(frame, fallback);
      frame.focus();
      return true;
    } catch (error) {
      console.error("Lanterns",error);
      dispose();
      return false;
    }
  }
  window.RoggeLantern = {
    open, leave, dispose,
    clearTrial(source) {
      if (active?.data.afterDemon && source === active.frame.contentWindow) active.cleared = true;
    },
    get config() {return active?.data;},
    ready(source) {
      if (active && source === active.frame.contentWindow) {
        active.fallback.remove();
        source.focus();
      }
    }
  };
})();
