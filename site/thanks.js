// The thank-you page's Download button points at the same DMG as the home page (config.js).
(function () {
  var url = (window.KIPPLE_CONFIG || {}).downloadURL;
  if (!url || url.charAt(0) === "#") return;
  var links = document.querySelectorAll("[data-download]");
  for (var i = 0; i < links.length; i++) links[i].href = url;
})();
