// The app links here (kippleclean.app/buy), so the checkout link lives in one place (config.js) and can change
// without an app update.
(function () {
  // kippleclean.app/buy?plan=family opens the Family checkout (up to 3 Macs).
  var config = window.KIPPLE_CONFIG || {};
  var family = /[?&]plan=family\b/.test(location.search);
  var url = (family ? config.familyBuyURL : config.buyURL) || "#pricing";
  location.replace(url.charAt(0) === "#" ? "index.html" + url : url);
})();
