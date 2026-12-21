// Isolated Gecko content script. Only the native session can request a snapshot.
(() => {
  if (window !== window.top || browser.extension?.inIncognitoContext) return;
  const excluded = [
    'script', 'style', 'noscript', 'template', 'svg', 'iframe', 'object',
    'input', 'textarea', 'option', 'select', 'button', 'form', 'dialog',
    '[hidden]', '[inert]', '[aria-hidden="true"]', '[role="textbox"]',
    '[contenteditable]', '[autocomplete]', '[data-private]', 'nav', 'footer', '[role="navigation"]'
  ].join(',');

  function snapshot(approvedTab) {
    if ((!approvedTab && document.visibilityState !== 'visible') || !document.body ||
        location.protocol !== 'https:' || location.username || location.password) return '';
    const title = document.title.trim().slice(0, 200);
    if (/access denied|zugriff verweigert|just a moment|captcha|verify you are human/i.test(title)) return '';
    const output = [];
    let length = 0, visited = 0;
    function append(text) {
      if (length >= 80000 || (text === '\n' && (!length || output[output.length - 1] === '\n'))) return;
      const part = text.slice(0, 80000 - length);
      length += part.length;
      output.push(part);
    }
    function walk(node, depth) {
      if (depth > 100 || length >= 80000 || ++visited > 50000) return;
      if (node.nodeType === Node.TEXT_NODE) {
        const text = node.data.slice(0, 80000).replace(/\s+/g, ' ').trim();
        if (text) append(text + ' ');
        return;
      }
      if (node.nodeType !== Node.ELEMENT_NODE || node.matches(excluded) || node.isContentEditable) return;
      const style = getComputedStyle(node);
      if (style.display === 'none' || style.visibility !== 'visible' ||
          style.contentVisibility === 'hidden' || style.opacity === '0') return;
      const block = /^(block|list-item|table-row|flex|grid)$/.test(style.display) || node.tagName === 'BR';
      if (block) append('\n');
      if (style.display === 'table-cell' && node.previousElementSibling) append('| ');
      for (let child = node.firstChild; child && visited < 50000 && length < 80000; child = child.nextSibling) {
        if (node.tagName === 'DETAILS' && !node.open && child.tagName !== 'SUMMARY') continue;
        walk(child, depth + 1);
      }
      if (block) append('\n');
    }
    walk(document.body, 0);
    const body = output.join('').replace(/ *\n+/g, '\n').trim();
    if (!body || (body.length < 800 && /access denied|zugriff verweigert|verify you are human|checking your browser/i.test(body))) return '';
    // Also scrub common credentials printed as plain text outside form controls.
    return (title ? `${title}\n${body}` : body)
      .replace(/\b(?:password|passcode|authorization|set-cookie|cookie|(?:access|refresh|id)[_-]?token|api[_-]?key)\s*[:=][^\n]*/gi, '[redacted]')
      .replace(/\bBearer\s+\S+|\beyJ[\w-]+\.[\w-]+\.[\w-]+/gi, '[redacted]')
      .replace(/(https?:\/\/[^\s?#]+)[?#][^\s]*/gi, '$1')
      .slice(0, 80000);
  }

  let port;
  function connect() {
    if (port) return;
    const channel = browser.runtime.connectNative('colibry_page');
    port = channel;
    channel.onMessage.addListener(({ request, approvedTab }) => {
      if (port !== channel || typeof request !== 'string') return;
      channel.postMessage({ request, url: location.href.split('#')[0], text: snapshot(approvedTab === true) });
    });
    channel.onDisconnect.addListener(() => { if (port === channel) port = null; });
  }
  window.addEventListener('pageshow', connect);
  window.addEventListener('pagehide', () => { port?.disconnect(); port = null; });
  connect();
})();
