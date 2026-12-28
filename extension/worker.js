chrome.runtime.onConnect.addListener(port => {
  const sender = port.sender;
  if (port.name !== 'activity' || sender.frameId !== 0 || sender.origin !== 'https://chatgpt.com' || !sender.tab) { port.disconnect(); return; }
  let native, closed = false, sequence = 0, retryAt = 0, delay = 1000;
  const browser = /Edg\//.test(navigator.userAgent) ? 'msedge' : 'chrome';
  function closeHost() { if (native) native.disconnect(); native = null; }
  port.onDisconnect.addListener(() => { closed = true; closeHost(); });
  port.onMessage.addListener(async message => {
    const revision = ++sequence;
    try {
      const [tab, win] = await Promise.all([chrome.tabs.get(sender.tab.id), chrome.windows.get(sender.tab.windowId)]);
      if (closed || revision !== sequence) return;
      if (!tab || win.closed) { closeHost(); return; }
      if (!native) {
        if (Date.now() < retryAt) return;
        const connectedAt = Date.now();
        native = chrome.runtime.connectNative('local.openai_presence');
        const current = native;
        current.onDisconnect.addListener(() => {
          void chrome.runtime.lastError;
          if (current !== native) return;
          native = null;
          delay = Date.now() - connectedAt > 5000 ? 1000 : Math.min(delay * 2, 30000);
          retryAt = Date.now() + delay;
        });
      }
      const {model, effort, action} = message;
      native.postMessage({browser, active:true, model, effort, action});
    } catch { if (revision === sequence) closeHost(); }
  });
});

