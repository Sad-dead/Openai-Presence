(() => {
  const modelPattern = /^(?:GPT[- ]?\d+(?:\.\d+)*[a-z]?|o\d+)(?:[- ](?:mini|nano|pro|codex|thinking|instant)){0,2}$/i;
  function detect(doc, location) {
    const label = selector => {
      const element = doc.querySelector(selector);
      if (!element || element.closest('article,[data-message-id],[contenteditable=true]') || !element.getClientRects().length) return '';
      return (element.textContent || '').trim();
    };
    const model = label('button[data-testid="model-switcher-dropdown-button"]');
    const effort = label('button[data-testid="reasoning-effort-selector"]');
    const stop = doc.querySelector('button[data-testid="stop-button"]');
    const action = location.hash.startsWith('#settings') || location.pathname.startsWith('/settings') ? 'In settings'
      : stop?.getClientRects().length ? 'Generating a response'
      : location.pathname.startsWith('/gpts') ? 'Exploring GPTs'
      : /^\/(?:c|uc)\//.test(location.pathname) ? 'Chatting' : 'Using ChatGPT';
    return {model: modelPattern.test(model) ? model : '', effort: /^(Low|Medium|High|Extra high)$/.test(effort) ? effort : '', action};
  }
  if (typeof module !== 'undefined') module.exports = detect;
  else {
    let port, timer;
    function refresh() {
      if (document.visibilityState === 'unloaded') return;
      if (!port) {
        port = chrome.runtime.connect({name:'activity'});
        const current = port;
        port.onDisconnect.addListener(() => { void chrome.runtime.lastError; if (port === current) port = null; });
      }
      port.postMessage(detect(document, location));
      clearInterval(timer);
      timer = setInterval(refresh, 3500);
    }
    window.addEventListener('focus', refresh);
    window.addEventListener('blur', refresh);
    document.addEventListener('visibilitychange', refresh);
    window.addEventListener('pagehide', () => { clearInterval(timer); port?.disconnect(); port=null; });
    window.addEventListener('pageshow', refresh);
    refresh();
  }
})();
