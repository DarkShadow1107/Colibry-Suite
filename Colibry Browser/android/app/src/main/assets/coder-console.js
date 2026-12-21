// Installed only on the short-lived preview origin. No native messaging or tab access.
(() => {
  const send = window.fetch.bind(window);
  let left = 250;
  const log = (level, values) => {
    if (--left < 0) return;
    try {
      const text = values.map(v => typeof v === 'object' ? JSON.stringify(v) : String(v)).join(' ');
      send('/.coder/log?' + encodeURIComponent(`${level} · ${text}`.slice(0, 1200)), {
        cache: 'no-store', credentials: 'omit'
      }).catch(() => {});
    } catch { /* Logging must never interrupt the preview. */ }
  };
  for (const key of ['log', 'info', 'warn', 'error']) {
    const original = console[key].bind(console);
    console[key] = (...values) => { log(key, values); original(...values); };
  }
  addEventListener('error', event => log('error', [event.message, event.filename, event.lineno]));
  addEventListener('unhandledrejection', event => log('error', [String(event.reason)]));
  // CSP limits resource requests. Also turn off peer connections in this window.
  for (const key of ['RTCPeerConnection', 'mozRTCPeerConnection', 'WebTransport']) {
    try { Object.defineProperty(window, key, {value:undefined, configurable:false, writable:false}); } catch {}
  }
})();
