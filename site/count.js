// Counts visits, for us only: which page, where the visit came from, and a few clicks (demo, download, checkout). No
// cookies, nothing is stored on your computer, no outside service. What the server keeps: server/admin/count.js, and in
// plain words kippleclean.app/privacy.
(function () {
  if (location.hostname !== "kippleclean.app" || navigator.webdriver) return;
  try { if (localStorage.getItem("kippleMe")) return; } catch (e) { /* storage is off: count as usual */ } // our own browsers (set by /admin)

  var query = new URLSearchParams(location.search);
  function send(kind, more) {
    var data = Object.assign({ k: kind, p: location.pathname }, more);
    try {
      var text = JSON.stringify(data);
      if (!(navigator.sendBeacon && navigator.sendBeacon("/api/hit", text))) fetch("/api/hit", { method: "POST", body: text, keepalive: true }).catch(function () {});
    } catch (e) { /* the page matters, the count doesn't */ }
  }

  var from = "";
  try { from = new URL(document.referrer).hostname.replace(/^www\./, ""); } catch (e) { /* opened directly */ }
  var where = {
    r: from === location.hostname ? "" : from, t: navigator.maxTouchPoints > 1 ? 1 : 0,
    us: query.get("utm_source") || query.get("ref") || "", um: query.get("utm_medium") || "", uc: query.get("utm_campaign") || "", ut: query.get("utm_term") || "",
  };
  send("view", where);

  // The app's Buy button opens /buy, which goes on to the checkout at once.
  if (/^\/buy(\.html)?$/.test(location.pathname)) return send("buy", where);
  // The checkout sends buyers to the thank-you page. The key email links there too, without either of these.
  if (/^\/thank-you/.test(location.pathname) && (/(^|\.)whop\.com$/.test(from) || /[?&](payment|receipt|membership|checkout)[a-z_]*=/.test(location.search))) send("paid", where);

  var played = false;
  document.addEventListener("click", function (e) {
    var at = e.target && e.target.closest ? e.target : null;
    if (!at) return;
    if (!played && at.closest("[data-demo]")) { played = true; send("demo", where); }
    var link = at.closest("a[href]");
    if (!link || !/^https?:$/.test(link.protocol)) return;
    if (/\.dmg$/.test(link.pathname)) return send("download", where);
    if (/(^|\.)whop\.com$/.test(link.hostname) && /^\/checkout\//.test(link.pathname)) return send("buy", where);
    if (link.hostname !== location.hostname) send("exit", Object.assign({ d: link.hostname.replace(/^www\./, "") }, where));
  }, true);

  // How long the page was really on screen.
  var since = document.visibilityState === "visible" ? Date.now() : 0;
  function pause() {
    if (!since) return;
    var seconds = Math.round((Date.now() - since) / 1000);
    since = 0;
    if (seconds > 0) send("leave", { s: seconds });
  }
  document.addEventListener("visibilitychange", function () { if (document.visibilityState === "visible") since = since || Date.now(); else pause(); });
  addEventListener("pagehide", pause);
})();
