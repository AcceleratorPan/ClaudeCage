(() => {
  if (window !== window.top || !["127.0.0.1", "localhost"].includes(location.hostname)) return;

  const mac = navigator.platform.startsWith("Mac");
  const button = document.createElement("button");
  button.id = "host-paste";
  button.type = "button";
  button.innerHTML = `<svg width="20" height="20" viewBox="0 0 24 24" fill="none"
    stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">
    <rect x="9" y="2" width="8" height="4" rx="1.5"/>
    <path d="M9 4H7a2 2 0 0 0-2 2v3M17 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-2"/>
    <path stroke="#ffcd73" d="M2 13.5h13m-4-4 4 4-4 4"/>
  </svg><span>Paste from ${mac ? "Mac" : "host"}</span>`;
  const style = document.createElement("style");
  style.textContent = `
    #host-paste { position:fixed; right:0; top:50%; transform:translateY(-50%); z-index:2147483647;
      display:flex; align-items:center; padding:11px 9px; cursor:pointer; pointer-events:auto;
      background:#17212b; color:white; border:1px solid #ffffff45; border-right:0;
      border-radius:10px 0 0 10px; box-shadow:0 2px 8px #0003; font:500 14px system-ui }
    #host-paste span { display:none; padding-left:8px }
    #host-paste:is(:hover,:focus-visible) span { display:block }
    #host-paste:focus-visible { outline:2px solid #ffcd73 }`;
  button.setAttribute("aria-label", button.textContent.trim());
  window.addEventListener("DOMContentLoaded", () => document.body.append(style, button));

  const notice = document.createElement("div");
  notice.setAttribute("role", "status");
  notice.style.cssText = "position:fixed;top:18px;left:50%;transform:translateX(-50%);z-index:2147483647;padding:10px 16px;border-radius:8px;background:#17212b;color:white;font:14px system-ui;pointer-events:none";
  const target = document.createElement("input");
  target.setAttribute("aria-label", "Paste host text");
  target.autocomplete = "off";
  target.style.cssText = "position:fixed;top:0;left:0;opacity:0;pointer-events:none";
  let timer, previous;

  function close() {
    clearTimeout(timer);
    notice.remove();
    if (target.isConnected) {
      target.remove();
      previous?.focus({preventScroll: true});
    }
  }

  function show(message, duration = 2500) {
    close();
    notice.textContent = message;
    document.body.append(notice);
    timer = setTimeout(close, duration);
  }

  button.onmousedown = event => event.preventDefault();
  button.onclick = event => {
    if (!event.isTrusted) return;
    show(`Press ${mac ? "⌘V" : "Ctrl+V"} to insert text · Esc to cancel`, 10000);
    previous = document.activeElement;
    document.body.append(target);
    target.focus({preventScroll: true});
  };

  // Only a real paste supplies data. Never request clipboard-read permission.
  window.addEventListener("paste", async event => {
    if (event.target !== target || !event.isTrusted) return;
    event.stopImmediatePropagation();
    event.preventDefault();
    const text = event.clipboardData.getData("text/plain");
    close();
    if (!text) return show("Paste plain text only");
    try {
      const response = await fetch("/text/insert", {
        method: "POST", headers: {"X-Text-Transfer": "1"}, body: text.replace(/\r\n?/g, "\n"),
        cache: "no-store", redirect: "error"
      });
      if (response.status === 413) throw Error("Text exceeds 128 KiB");
      if (!response.ok) throw Error("Click a supported desktop text field and try again");
      show("Text inserted", 1000);
    } catch (error) {
      show(error.message);
    }
  }, true);

  window.addEventListener("keydown", event => {
    if (event.target !== target) return;
    event.stopImmediatePropagation();
    if (event.code === "Escape") close();
    if (!(event.code === "KeyV" && (event.ctrlKey || event.metaKey))) event.preventDefault();
  }, true);
  window.addEventListener("blur", close);
  window.addEventListener("pointerdown", close, true);
})();
