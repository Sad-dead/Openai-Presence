(() => {
  // Browser mode intentionally reads no document text or conversation metadata.
  // Desktop UI Automation remains responsible for model and effort details.
  function detect(doc) {
    const stop = doc.querySelector('button[data-testid="stop-button"]');
    return {
      model: '',
      effort: '',
      action: stop?.getClientRects().length ? 'Generating a response' : 'Using ChatGPT'
    };
  }
  if (typeof module !== 'undefined') module.exports = detect;
  else {
    let port, timer;
    function refresh() {
      if (!port) {
        port = chrome.runtime.connect({name:'activity'});
        const current = port;
        port.onDisconnect.addListener(() => { void chrome.runtime.lastError; if (port === current) port = null; });
      }
      const active = document.visibilityState === 'visible' && document.hasFocus();
      port.postMessage(active ? {...detect(document), active} : {active:false});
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