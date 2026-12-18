// The thank-you page's Download button points at the same DMG as the home page (config.js). Before launch
// (launched: false) there's no release a real key works in yet, so it says so instead.
(function () {
  var config = window.KIPPLE_CONFIG || {};
  var links = document.querySelectorAll("[data-download]");
  if (config.launched === false) {
    for (var i = 0; i < links.length; i++) {
      var soon = document.createElement("span");
      soon.className = links[i].className + " soon";
      soon.setAttribute("aria-disabled", "true");
      soon.textContent = "Download: coming very soon";
      links[i].parentNode.replaceChild(soon, links[i]);
    }
    return;
  }
  var url = config.downloadURL;
  if (!url || url.charAt(0) === "#") return;
  for (var j = 0; j < links.length; j++) links[j].href = url;
})();
