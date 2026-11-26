// Helpers injected into the Gemini tab (built-in browser) via javascript_tool.
//
// Why: the "Download full size" button starts a real browser download, and the built-in browser then
// shows a save dialog. Instead, the page re-requests the chat's own preview URL (rd-gg-dl on
// googleusercontent, allowed by Gemini's CSP) with the size parameter "=s0" — that returns the
// original generated resolution (1024x1024 for 1:1, 768x1376 for 9:16) — and hands it back as a
// data: URL. javascript_tool saves such a big result into tool-results/*.txt, and
// `py tools/art/assemble_b64.py <key> <file>` writes art_src/<folder>/<key>.jpg. No download at all.
//
// Per image:
//   1. __prep(); __type(prompt) -> remembers existing images, puts the prompt into the box
//   2. tabs_select the Gemini tab, then press Enter with the computer tool. A click or Enter only
//      registers while the tab is fronted and painting; a JS button.click() is ignored by Gemini.
//   3. await __waitFull()    -> waits for the new image, returns 'data:image/jpeg;base64,...'
//      'NOT READY' = still generating (call again) or Gemini refused: __status().last holds the reply
//      ("I seem to be encountering an error" is transient — send the same prompt again).
// Image generation needs the "Изображения" tool with the Flash model: with 3.1 Pro the tool is greyed out.
(() => {
  const images = () => [...document.querySelectorAll('img')]
    .filter((i) => i.naturalWidth >= 512 && i.src.startsWith('blob:'));
  const bases = () => [...new Set(performance.getEntriesByType('resource')
    .map((e) => e.name).filter((n) => /rd-gg-dl\//.test(n)).map((n) => n.split('=s')[0]))];

  window.__count = () => images().length;
  window.__bases = bases;
  window.__focus = () => {
    const e = document.querySelector('rich-textarea .ql-editor, div[contenteditable=true]');
    if (e) e.focus();
    return !!e;
  };
  // Puts the prompt into the box without typing it key by key (the editor accepts insertText).
  window.__type = (text) => {
    if (!window.__focus()) return false;
    document.execCommand('selectAll');
    document.execCommand('insertText', false, text);
    return document.querySelector('rich-textarea .ql-editor, div[contenteditable=true]').innerText.length;
  };
  // Enter sometimes doesn't submit: if the text is still in the box, press the send button.
  window.__send = async () => {
    await new Promise((r) => setTimeout(r, 800));
    const ed = document.querySelector('rich-textarea .ql-editor, div[contenteditable=true]');
    if (ed && ed.innerText.trim().length > 0) {
      const btn = document.querySelector('button[aria-label*="Отправить"], button.send-button, button[aria-label*="Send"]');
      if (btn) { btn.click(); return 'clicked send'; }
      return 'no send button';
    }
    return 'sent';
  };
  window.__prep = () => {
    performance.setResourceTimingBufferSize(50000);
    window.__seen = new Set(bases());
    window.__n0 = window.__count();
    return window.__focus();
  };
  window.__fetchFull = async (base) => {
    let url = base + '=s0?alr=yes';
    // Sometimes the server first answers with text/plain holding the next URL — follow it.
    for (let hop = 0; hop < 5; hop++) {
      const r = await fetch(url, { credentials: 'include' });
      const b = await r.blob();
      if (b.type.startsWith('image/')) {
        return await new Promise((res) => {
          const fr = new FileReader();
          fr.onload = () => res(fr.result);
          fr.readAsDataURL(b);
        });
      }
      const t = (await b.text()).trim();
      if (!t.startsWith('https://')) return 'UNEXPECTED ' + b.type + ' ' + t.slice(0, 80);
      url = t;
    }
    return 'TOO MANY HOPS';
  };
  // javascript_tool gives up after 45 s, so wait at most 30 s per call and call again on 'NOT READY'.
  window.__waitFull = async (timeout = 30000) => {
    const t0 = Date.now();
    let fresh = [];
    while (Date.now() - t0 < timeout) {
      fresh = bases().filter((b) => !window.__seen.has(b));
      if (fresh.length && window.__count() > window.__n0) break;
      await new Promise((r) => setTimeout(r, 1000));
    }
    if (!fresh.length) return 'NOT READY';
    // Newest first. Signed lh3 URLs refuse "=s0" (CORS), their work.fife twins redirect fine.
    for (const b of fresh.reverse()) {
      try {
        const d = await window.__fetchFull(b);
        if (d.startsWith('data:image')) return d;
      } catch (e) { /* try the next one */ }
    }
    return 'FETCH FAILED';
  };
  // Fallback when googleusercontent refuses every fetch: the chat already holds the image at full size as a
  // blob: <img>, so re-encode the newest one through a canvas (JPEG q=0.95, a touch lossier than the original).
  window.__canvasLast = (quality = 0.95) => {
    const im = images().at(-1);
    if (!im) return 'NO IMAGE';
    const c = document.createElement('canvas');
    c.width = im.naturalWidth;
    c.height = im.naturalHeight;
    c.getContext('2d').drawImage(im, 0, 0);
    return c.toDataURL('image/jpeg', quality);
  };
  // What the chat is doing right now: generating (stop button), images so far, Gemini's last reply.
  window.__status = () => ({
    url: location.href,
    imgs: window.__count(),
    stop: !!document.querySelector('button[aria-label*="Остановить"], button[aria-label*="Stop"]'),
    last: [...document.querySelectorAll('model-response')].at(-1)?.innerText.slice(-200),
  });
  // One call per prompt: window.__jobs = {key: prompt} is injected from `py tools/art/jobs.py --json`.
  window.__go = async (key) => {
    window.__prep();
    const n = window.__type(window.__jobs[key]);
    return [n, await window.__send()];
  };
  return 'bridge ready';
})();
