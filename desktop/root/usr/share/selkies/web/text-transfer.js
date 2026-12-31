(() => {
  if (window !== window.top || !["127.0.0.1", "localhost"].includes(location.hostname)) return;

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

  async function transfer(action, body) {
    const response = await fetch("/text/" + action, {
      method: "POST", headers: {"X-Text-Transfer": "1"}, body,
      cache: "no-store", redirect: "error"
    });
    if (response.status === 413) throw Error("Text exceeds 128 KiB");
    if (!response.ok) throw Error(action === "copy"
      ? "Copy text in the desktop first"
      : "Click a supported desktop text field and try again");
    return response.text();
  }

  async function copy() {
    try {
      const text = transfer("copy");
      if (window.ClipboardItem) {
        const blob = text.then(value => new Blob([value], {type: "text/plain"}));
        await navigator.clipboard.write([new ClipboardItem({"text/plain": blob})]);
      } else {
        await navigator.clipboard.writeText(await text);
      }
      show("Desktop text copied to host");
    } catch (error) {
      show(error.message);
    }
  }

  // Only a real paste supplies data. Never request clipboard-read permission.
  window.addEventListener("paste", async event => {
    if (!target.isConnected || !event.isTrusted) return;
    event.stopImmediatePropagation();
    event.preventDefault();
    const text = event.clipboardData.getData("text/plain");
    close();
    if (!text) return show("Paste plain text only");
    try {
      await transfer("insert", text.replace(/\r\n?/g, "\n"));
      show("Text inserted", 1000);
    } catch (error) {
      show(error.message);
    }
  }, true);

  window.addEventListener("keydown", event => {
    if (!event.isTrusted || event.isComposing) return;
    if (target.isConnected) {
      event.stopImmediatePropagation();
      if (event.code === "Escape") close();
      if (!(event.code === "KeyV" && (event.ctrlKey || event.metaKey))) event.preventDefault();
      return;
    }
    const directPaste = event.metaKey && event.shiftKey && event.code === "KeyV";
    if (!directPaste && !(event.ctrlKey && event.altKey && ["KeyC", "KeyV"].includes(event.code))) return;
    event.stopImmediatePropagation();
    if (!directPaste) event.preventDefault();
    if (event.repeat) return;
    if (event.code === "KeyC") return copy();
    show("Paste host text with ⌘V or Ctrl+V · Esc to cancel", 10000);
    previous = document.activeElement;
    document.body.append(target);
    target.focus({preventScroll: true});
  }, true);
  window.addEventListener("blur", close);
  window.addEventListener("pointerdown", close, true);
})();
