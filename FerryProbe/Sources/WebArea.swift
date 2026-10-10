import AppKit
import WebKit

/// Element rectangles reported by the page, in CSS px from the web view's top-left (page zoom is 1).
struct WebRects {
    var elements: [(String, CGRect)]
    var page: [(String, JSONValue)]
}

/// Area 2. The page logs DOM events and posts them as JSON strings to the "probe" handler.
@MainActor
final class WebArea: NSObject, WKScriptMessageHandler {
    let webView: WKWebView
    var onRects: ((WebRects) -> Void)?
    private(set) var lastRects: WebRects?
    private(set) var loaded = false

    static let elementIDs = ["input", "textarea", "editable", "wheelpad"]

    override init() {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 400, height: 200), configuration: config)
        super.init()
        controller.add(self, name: "probe")
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false
        webView.isInspectable = true
        webView.setAccessibilityIdentifier("probe.web")
        webView.loadHTMLString(Self.html, baseURL: nil)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? String else {
            ProbeLog.shared.write("web", "bad_message", ["reason": "body is not a string"])
            return
        }
        guard body.hasPrefix("{\"type\":\""),
              let data = body.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = obj["type"] as? String
        else {
            ProbeLog.shared.write("web", "bad_message", ["reason": "not a JSON object starting with type", "body": .string(String(body.prefix(500)))])
            return
        }
        if type == "rects" {
            let rects = Self.parseRects(obj)
            lastRects = rects
            onRects?(rects)
            return
        }
        if type == "loaded" { loaded = true }
        ProbeLog.shared.writeBody(area: "web", type: type, body: body)
    }

    private static func parseRects(_ obj: [String: Any]) -> WebRects {
        var elements: [(String, CGRect)] = []
        let els = obj["elements"] as? [String: Any] ?? [:]
        for id in elementIDs {
            guard let r = els[id] as? [String: Any] else { continue }
            func d(_ k: String) -> CGFloat { CGFloat((r[k] as? NSNumber)?.doubleValue ?? 0) }
            elements.append((id, CGRect(x: d("x"), y: d("y"), width: d("w"), height: d("h"))))
        }
        var page: [(String, JSONValue)] = []
        for k in ["innerWidth", "innerHeight", "dpr", "scrollX", "scrollY"] {
            if let n = obj[k] as? NSNumber { page.append((k, .num(n.doubleValue))) }
        }
        return WebRects(elements: elements, page: page)
    }

    func requestRects() {
        webView.evaluateJavaScript("window.probeRects && window.probeRects(); true", completionHandler: nil)
    }

    /// Moves DOM focus; `done` gets whether document.activeElement is now that element.
    func focus(_ id: String, done: @escaping (Bool) -> Void) {
        webView.evaluateJavaScript("window.probeFocus ? window.probeFocus('\(id)') : false") { result, _ in
            done((result as? Bool) ?? false)
        }
    }

    func clear(done: @escaping () -> Void) {
        webView.evaluateJavaScript("window.probeClear ? window.probeClear() : false") { _, _ in done() }
    }

    static let html = #"""
    <!doctype html>
    <html><head><meta charset="utf-8">
    <style>
      :root { color-scheme: light dark; --line: #8a8a8a66; --muted: #8a8a8a; }
      html, body { margin: 0; height: 100%; overflow: hidden; }
      body { font: 12px -apple-system, system-ui, sans-serif; display: grid; grid-template-columns: 1fr 190px; grid-template-rows: 100%; gap: 10px; padding: 2px; box-sizing: border-box; }
      .col { display: flex; flex-direction: column; gap: 4px; min-width: 0; min-height: 0; }
      label { color: var(--muted); font-size: 11px; margin-top: 2px; }
      input, textarea, #editable { font: 15px -apple-system, system-ui, sans-serif; box-sizing: border-box; width: 100%;
        border: 1px solid var(--line); border-radius: 6px; padding: 5px 7px; background: Canvas; color: CanvasText; }
      input { height: 30px; }
      textarea { height: 66px; resize: none; }
      #editable { height: 66px; overflow: auto; outline: none; }
      #editable:focus, input:focus, textarea:focus { border-color: AccentColor; box-shadow: 0 0 0 2px color-mix(in srgb, AccentColor 35%, transparent); }
      #wheelpad { flex: 1 1 0; min-height: 0; overflow: auto; border: 1px dashed var(--line); border-radius: 6px; }
      #wheelpad .inner { height: 3000px; width: 1500px;
        background-image: repeating-linear-gradient(0deg, transparent 0 49px, var(--line) 49px 50px), repeating-linear-gradient(90deg, transparent 0 49px, var(--line) 49px 50px); }
    </style></head>
    <body>
      <div class="col">
        <label for="input">input#input</label>
        <input id="input" type="text" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false">
        <label for="textarea">textarea#textarea</label>
        <textarea id="textarea" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
        <label>div#editable (contenteditable)</label>
        <div id="editable" contenteditable="true" autocorrect="off" autocapitalize="off" spellcheck="false"></div>
      </div>
      <div class="col">
        <label>div#wheelpad (scrolls)</label>
        <div id="wheelpad"><div class="inner"></div></div>
      </div>
    <script>
    (function () {
      'use strict';
      var H = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.probe;
      function send(o) { if (H) { H.postMessage(JSON.stringify(o)); } }
      var CAP = 2000;
      function tid(t) {
        while (t && t.nodeType !== 1) { t = t.parentNode; }
        if (!t) { return null; }
        var el = t.closest ? t.closest('[id]') : null;
        return el ? el.id : t.tagName.toLowerCase();
      }
      function mods(e) {
        var m = [];
        if (e.shiftKey) { m.push('shift'); }
        if (e.ctrlKey) { m.push('control'); }
        if (e.altKey) { m.push('option'); }
        if (e.metaKey) { m.push('command'); }
        return m;
      }
      function jsTs(e) { return Math.round((performance.timeOrigin + e.timeStamp) * 1000) / 1000; }
      function capped(s) {
        s = s == null ? '' : String(s);
        var cps = Array.from(s);
        return { value: cps.length > CAP ? cps.slice(0, CAP).join('') : s, truncated: cps.length > CAP, length: s.length };
      }
      function fieldOf(t) {
        while (t && t.nodeType !== 1) { t = t.parentNode; }
        if (!t) { return null; }
        if (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA') { return t; }
        var ce = t.closest ? t.closest('[contenteditable="true"]') : null;
        return ce || t;
      }
      function valueFields(t) {
        var el = fieldOf(t);
        if (!el) { return {}; }
        if (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA') {
          var c = capped(el.value);
          return { value: c.value, length: c.length, truncated: c.truncated };
        }
        if (el.isContentEditable) {
          var v = capped(el.innerText), tc = capped(el.textContent);
          return { value: v.value, length: v.length, truncated: v.truncated, textContent: tc.value };
        }
        return {};
      }
      function assign(a, b) { for (var k in b) { a[k] = b[k]; } return a; }

      ['keydown', 'keyup'].forEach(function (n) {
        document.addEventListener(n, function (e) {
          send({ type: n, target: tid(e.target), key: e.key, code: e.code, keyCode: e.keyCode, location: e.location,
                 repeat: e.repeat, isComposing: e.isComposing, modifiers: mods(e), js_ts: jsTs(e) });
        }, true);
      });
      document.addEventListener('beforeinput', function (e) {
        send({ type: 'beforeinput', target: tid(e.target), inputType: e.inputType, data: e.data,
               isComposing: e.isComposing, js_ts: jsTs(e) });
      }, true);
      document.addEventListener('input', function (e) {
        send(assign({ type: 'input', target: tid(e.target), inputType: e.inputType, data: e.data,
                      isComposing: e.isComposing, js_ts: jsTs(e) }, valueFields(e.target)));
      }, true);
      ['compositionstart', 'compositionupdate', 'compositionend'].forEach(function (n) {
        document.addEventListener(n, function (e) {
          send({ type: n, target: tid(e.target), data: e.data, js_ts: jsTs(e) });
        }, true);
      });
      ['focusin', 'focusout'].forEach(function (n) {
        document.addEventListener(n, function (e) { send({ type: n, target: tid(e.target) }); }, true);
      });

      // Wheel. The DOM has no phase, so the page guesses: a gap of more than 300 ms
      // starts a gesture ("began"), later events are "changed", and 300 ms of quiet
      // emits a synthetic wheel_end with phase "ended".
      var lastWheel = 0, wheelTimer = null, burst = null;
      window.addEventListener('wheel', function (e) {
        var now = performance.now();
        var gap = lastWheel ? now - lastWheel : null;
        lastWheel = now;
        var began = gap === null || gap > 300;
        if (began || !burst) { burst = { events: 0, sumX: 0, sumY: 0 }; }
        burst.events += 1; burst.sumX += e.deltaX; burst.sumY += e.deltaY;
        send({ type: 'wheel', target: tid(e.target), deltaX: e.deltaX, deltaY: e.deltaY, deltaZ: e.deltaZ,
               deltaMode: e.deltaMode, wheelDeltaX: e.wheelDeltaX, wheelDeltaY: e.wheelDeltaY,
               directionInvertedFromDevice: (typeof e.webkitDirectionInvertedFromDevice === 'boolean') ? e.webkitDirectionInvertedFromDevice : null,
               phase: began ? 'began' : 'changed', gap_ms: gap === null ? null : Math.round(gap * 10) / 10,
               clientX: e.clientX, clientY: e.clientY, modifiers: mods(e), js_ts: jsTs(e) });
        clearTimeout(wheelTimer);
        wheelTimer = setTimeout(function () {
          var b = burst; burst = null;
          var pad = document.getElementById('wheelpad');
          send({ type: 'wheel_end', phase: 'ended', guess: true, events: b.events, sumX: b.sumX, sumY: b.sumY,
                 wheelpad_scrollTop: pad.scrollTop, wheelpad_scrollLeft: pad.scrollLeft });
        }, 300);
      }, { capture: true, passive: true });

      function ptr(n, e, extra) {
        send(assign({ type: n, target: tid(e.target), pointerId: e.pointerId, pointerType: e.pointerType, isPrimary: e.isPrimary,
                      button: e.button, buttons: e.buttons, detail: e.detail, clientX: e.clientX, clientY: e.clientY,
                      screenX: e.screenX, screenY: e.screenY, modifiers: mods(e), js_ts: jsTs(e) }, extra || {}));
      }
      document.addEventListener('pointerdown', function (e) { ptr('pointerdown', e); }, true);
      document.addEventListener('pointerup', function (e) { ptr('pointerup', e); }, true);
      // pointermove: at most 30 per second; "skipped" counts the moves dropped since the
      // previous logged one, and the last move of a burst is always logged.
      var lastMove = 0, skipped = 0, pendingMove = null, moveTimer = null;
      document.addEventListener('pointermove', function (e) {
        var now = performance.now();
        if (now - lastMove < 1000 / 30) {
          skipped += 1;
          pendingMove = e;
          if (!moveTimer) {
            moveTimer = setTimeout(function () {
              moveTimer = null;
              if (pendingMove) { lastMove = performance.now(); ptr('pointermove', pendingMove, { skipped: skipped - 1, trailing: true }); skipped = 0; pendingMove = null; }
            }, 1000 / 30);
          }
          return;
        }
        lastMove = now; pendingMove = null;
        ptr('pointermove', e, { skipped: skipped });
        skipped = 0;
      }, true);
      ['click', 'dblclick', 'auxclick'].forEach(function (n) {
        document.addEventListener(n, function (e) {
          send({ type: n, target: tid(e.target), detail: e.detail, button: e.button, buttons: e.buttons,
                 clientX: e.clientX, clientY: e.clientY, screenX: e.screenX, screenY: e.screenY, modifiers: mods(e), js_ts: jsTs(e) });
        }, true);
      });
      document.addEventListener('contextmenu', function (e) {
        e.preventDefault();
        send({ type: 'contextmenu', target: tid(e.target), detail: e.detail, button: e.button,
               clientX: e.clientX, clientY: e.clientY, modifiers: mods(e), js_ts: jsTs(e) });
      }, true);

      function rects() {
        var els = {};
        ['input', 'textarea', 'editable', 'wheelpad'].forEach(function (id) {
          var r = document.getElementById(id).getBoundingClientRect();
          els[id] = { x: r.left, y: r.top, w: r.width, h: r.height };
        });
        return { type: 'rects', elements: els, innerWidth: window.innerWidth, innerHeight: window.innerHeight,
                 dpr: window.devicePixelRatio, scrollX: window.scrollX, scrollY: window.scrollY };
      }
      window.probeRects = function () { send(rects()); return true; };
      window.probeFocus = function (id) {
        var el = document.getElementById(id);
        if (!el) { return false; }
        el.focus();
        if (el.isContentEditable) {
          var r = document.createRange(); r.selectNodeContents(el); r.collapse(false);
          var s = window.getSelection(); s.removeAllRanges(); s.addRange(r);
        } else if (el.setSelectionRange) {
          var n = el.value.length; el.setSelectionRange(n, n);
        }
        return document.activeElement === el;
      };
      window.probeClear = function () {
        document.getElementById('input').value = '';
        document.getElementById('textarea').value = '';
        document.getElementById('editable').innerHTML = '';
        var pad = document.getElementById('wheelpad'); pad.scrollTop = 0; pad.scrollLeft = 0;
        clearTimeout(wheelTimer); wheelTimer = null; burst = null; lastWheel = 0;
        clearTimeout(moveTimer); moveTimer = null; pendingMove = null; skipped = 0;
        return true;
      };
      window.addEventListener('error', function (e) {
        send({ type: 'js_error', message: String(e.message), line: e.lineno });
      });
      window.addEventListener('load', function () {
        send({ type: 'loaded', userAgent: navigator.userAgent });
        send(rects());
      });
    })();
    </script>
    </body></html>
    """#
}
