/* The two links to fill in when the store and the DMG are live. Used by the home page and by /buy
   (the page the app's "Buy Kipple Pro" button opens). */
window.KIPPLE_CONFIG = {
  // true: Buy opens the checkout and Download serves the signed release. (false would hide both behind
  // "Coming soon".)
  launched: true,
  buyURL: "https://whop.com/checkout/ch_MtsxJn6V5RY6exf/",        // Kipple Pro, one Mac, $27
  familyBuyURL: "https://whop.com/checkout/ch_euy5Iwy3jityjNl/",  // Kipple Pro Family, up to 3 Macs, $39
  // The newest signed, notarized release (the release workflow uploads Kipple.dmg to it).
  downloadURL: "https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg",
};
