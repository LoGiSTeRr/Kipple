// The app links here (kippleclean.app/buy), so the checkout link lives in one place (config.js) and can change
// without an app update. Before launch (launched: false) there is nothing a key could unlock yet, so it goes to
// the pricing section's "Coming soon" instead of the checkout.
(function () {
  // kippleclean.app/buy?plan=family opens the Family checkout (up to 3 Macs).
  var config = window.KIPPLE_CONFIG || {};
  if (config.launched === false) {
    location.replace("index.html#pricing");
    return;
  }
  var family = /[?&]plan=family\b/.test(location.search);
  var url = (family ? config.familyBuyURL : config.buyURL) || "#pricing";
  location.replace(url.charAt(0) === "#" ? "index.html" + url : url);
})();
