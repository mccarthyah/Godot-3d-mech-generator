#!/usr/bin/env python3
"""Adds test tools to a Godot Web export so it can be checked on a phone.

- A small corner label shows the build id, so you can tell which build you're running.
- "Reset cache" refetches the game files with cache 'reload', so the next load
  gets the new ones, then reloads the page. Saved game data is not touched.
- Adding ?debug to the URL loads Eruda, a mobile DevTools console.

Usage: inject_test_tools.py build/web/index.html <build-id>
"""
import pathlib
import re
import sys

SNIPPET = r"""
<script>
(function () {
  var BUILD = "__BUILD__";
  var FILES = ["index.js", "index.wasm", "index.pck"];

  var box = document.createElement("div");
  box.style.cssText = "position:fixed;left:4px;top:4px;z-index:9999;font:12px system-ui,sans-serif;" +
    "color:#fff;background:rgba(0,0,0,.55);padding:3px 6px;border-radius:6px;";
  box.appendChild(document.createTextNode("build " + BUILD + " "));
  var button = document.createElement("button");
  button.textContent = "Reset cache";
  button.style.cssText = "font:12px system-ui,sans-serif;margin-left:4px;";
  button.onclick = resetCache;
  box.appendChild(button);
  document.body.appendChild(box);

  async function resetCache() {
    button.disabled = true;
    try {
      if ("serviceWorker" in navigator) {
        var regs = await navigator.serviceWorker.getRegistrations();
        for (var reg of regs) await reg.unregister();
      }
      if ("caches" in window) {
        for (var key of await caches.keys()) await caches.delete(key);
      }
      // Refresh the browser's copy of the big files, then reload the page.
      await Promise.all(FILES.map(function (name) {
        return fetch(name, { cache: "reload" });
      }));
    } catch (err) {
      console.warn("Reset cache:", err);
    }
    location.replace(location.pathname + "?v=" + Date.now());
  }

  if (location.search.indexOf("debug") !== -1) {
    var script = document.createElement("script");
    script.src = "https://cdn.jsdelivr.net/npm/eruda";
    script.onload = function () { window.eruda.init(); };
    document.body.appendChild(script);
  }
})();
</script>
"""


def inject(html: str, build_id: str) -> str:
    if "__BUILD_TOOLS__" in html:
        return html
    snippet = SNIPPET.replace("__BUILD__", re.sub(r"[^0-9A-Za-z._-]", "", build_id) or "unknown")
    if "</body>" not in html:
        raise SystemExit("index.html has no </body> to inject before")
    return html.replace("</body>", "<!-- __BUILD_TOOLS__ -->" + snippet + "</body>", 1)


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    path = pathlib.Path(sys.argv[1])
    path.write_text(inject(path.read_text(encoding="utf-8"), sys.argv[2]), encoding="utf-8")
    print("injected test tools for build", sys.argv[2])


if __name__ == "__main__":
    main()
