/* Mandaza's shell for Tangles. By Luke Steuber. MIT.
   The one script the app adds to the game (scripts/export-tangles.py links it
   first in each page). It hands a finished board's picture to the app, which
   offers it through the system share sheet, where Save Image keeps it in
   Photos or the gallery. The web game offers the file with navigator.share on
   a phone and downloads it at a desk; Android's WebView has neither, and an
   iOS web view cannot download a blob on its own, so both routes go to the
   app here. Nothing in this file reaches the network. */
(function () {
  'use strict';
  // licenses.html's back link returns to the page it was opened from (the
  // board or a set), not always to the first board.
  document.addEventListener('click', event => {
    const back = event.target instanceof Element && event.target.closest('a[data-back]');
    if (back && history.length > 1) { event.preventDefault(); history.back(); }
  });
  const ios = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.mandazaTangles;
  const android = window.MandazaTangles && typeof window.MandazaTangles.share === 'function' ? window.MandazaTangles : null;
  if (!ios && !android) return;

  let next = 0;
  const waiting = new Map();
  // The app calls this when the share sheet has closed (iOS) or opened
  // (Android, which cannot tell). `error` is null, 'AbortError' when the
  // player closed the sheet without choosing, or another error name.
  window.__mandazaTangles = {
    done(id, error) {
      const w = waiting.get(id); if (!w) return; waiting.delete(id);
      if (!error) w.resolve(); else { const e = new Error(error === 'AbortError' ? 'Share canceled' : 'Share failed'); e.name = error; w.reject(e); }
    }
  };

  function readBase64(blob) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => { const s = String(reader.result); resolve(s.slice(s.indexOf(',') + 1)); };
      reader.onerror = () => reject(reader.error || new Error('Unreadable picture'));
      reader.readAsDataURL(blob);
    });
  }
  async function hand(blob, name) {
    const id = ++next, data = await readBase64(blob);
    const safe = String(name || 'tangles.png').replace(/[^A-Za-z0-9._-]+/g, '-').slice(0, 80) || 'tangles.png';
    return new Promise((resolve, reject) => {
      waiting.set(id, { resolve, reject });
      try {
        if (ios) ios.postMessage({ type: 'share', id, name: safe, data });
        else android.share(id, safe, data);
      } catch (error) { waiting.delete(id); reject(error); }
    });
  }
  const pictures = files => Array.isArray(files) && files.length === 1 && files[0] instanceof Blob && /^image\/png$/.test(files[0].type);

  // navigator.share: one PNG at a time, which is all Tangles offers.
  const canShare = data => !!data && pictures(data.files);
  try {
    Object.defineProperty(navigator, 'canShare', { configurable: true, value: canShare });
    Object.defineProperty(navigator, 'share', {
      configurable: true,
      value: data => canShare(data) ? hand(data.files[0], data.files[0].name) : Promise.reject(Object.assign(new TypeError('Only a picture can be shared here'), { name: 'TypeError' }))
    });
  } catch (_) { /* left as the web view made it */ }

  // The desk route: a download link to a blob. Its picture goes to the same
  // sheet, and the link itself never navigates.
  const blobs = new Map(), make = URL.createObjectURL.bind(URL), drop = URL.revokeObjectURL.bind(URL);
  URL.createObjectURL = function (object) { const url = make(object); if (object instanceof Blob) blobs.set(url, object); return url; };
  URL.revokeObjectURL = function (url) { blobs.delete(url); return drop(url); };
  const click = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () {
    const blob = this.hasAttribute('download') && blobs.get(this.href);
    if (!blob) return click.call(this);
    hand(blob, this.getAttribute('download')).catch(() => {});
  };
})();
