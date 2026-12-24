/* The two links to fill in when the store and the DMG are live. Used by the home page and by /buy
   (the page the app's "Buy Kipple Pro" button opens). */
window.KIPPLE_CONFIG = {
  // true: Buy opens the checkout and Download serves the newest release. (false would hide both behind
  // "Coming soon".)
  launched: true,
  buyURL: "https://whop.com/checkout/ch_MtsxJn6V5RY6exf/",        // Kipple Pro, one Mac, $27
  familyBuyURL: "https://whop.com/checkout/ch_euy5Iwy3jityjNl/",  // Kipple Pro Family, up to 3 Macs, $39
  // The newest release. Until the signed 1.0.0 it's the early version (branch early-dmg, not notarized); 1.0.0 takes
  // its place by itself. The site's notes about the first open are between <!-- early --> and <!-- /early -->: the
  // Go live workflow removes them.
  downloadURL: "https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg",
};
