(() => {
  if (window !== window.top || !["127.0.0.1", "localhost"].includes(location.hostname)) return;

  const mac = navigator.platform.startsWith("Mac");
  const notice = document.createElement("div");
  notice.setAttribute("role", "status");
  notice.style.cssText = "position:fixed;top:18px;left:50%;transform:translateX(-50%);z-index:2147483647;padding:10px 16px;border-radius:8px;background:#17212b;color:white;font:14px system-ui;pointer-events:none";
  let timer;

  function show(message) {
    clearTimeout(timer);
    notice.textContent = message;
    (document.fullscreenElement || document.body).append(notice);
    timer = setTimeout(() => notice.remove(), 3000);
  }

  function send(text) {
    if (!document.hasFocus()) throw Error("Focus the desktop and try again");
    if (!text) throw Error("Copy a link or plain text first");
    return fetch("/text/insert", {
      method: "POST", headers: {"X-Text-Transfer": "1"}, body: text.replace(/\r\n?/g, "\n"),
      cache: "no-store", redirect: "error"
    });
  }

  // Option changes the character on macOS. Match the physical V key before Selkies sees it.
  window.addEventListener("keydown", async event => {
    if (!event.isTrusted || event.code !== "KeyV" || !event.altKey || event.shiftKey ||
        (mac ? !event.metaKey || event.ctrlKey : !event.ctrlKey || event.metaKey)) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (event.repeat || event.isComposing || !document.hasFocus()) return;
    notice.remove();
    if (!navigator.clipboard?.readText) return show("Open the local desktop in a browser with clipboard access");
    try {
      const response = await send(await navigator.clipboard.readText());
      if (response.status === 413) throw Error("Text exceeds 128 KiB");
      if (!response.ok) throw Error("Click the address bar or a text field and try again");
    } catch (error) {
      show(error.name === "NotAllowedError" ? "Allow clipboard access for this site, then try again" : error.message);
    }
  }, true);
})();
