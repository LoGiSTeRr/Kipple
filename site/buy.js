// The app links here (kippleclean.app/buy), so the checkout link lives in one place (config.js) and can change
// without an app update.
(function () {
  var url = (window.KIPPLE_CONFIG || {}).buyURL || "#pricing";
  location.replace(url.charAt(0) === "#" ? "index.html" + url : url);
})();
