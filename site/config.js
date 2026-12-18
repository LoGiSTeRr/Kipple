/* The two links to fill in when the store and the DMG are live. Used by the home page and by /buy
   (the page the app's "Buy Kipple Pro" button opens). */
window.KIPPLE_CONFIG = {
  // false until Kipple 1.0 is out (signed, notarized, on GitHub Releases): Buy and Download show "Coming soon"
  // instead of selling a key that only works in a release. Flip to true on launch day, with downloadURL below.
  launched: false,
  buyURL: "https://whop.com/checkout/ch_MtsxJn6V5RY6exf/",        // Kipple Pro, one Mac, $27
  familyBuyURL: "https://whop.com/checkout/ch_euy5Iwy3jityjNl/",  // Kipple Pro Family, up to 3 Macs, $39
  // Until launch: the testers' build (CI updates it on every push to main). At launch:
  // https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg (or the DMG on this site).
  downloadURL: "https://github.com/LoGiSTeRr/Kipple/releases/download/test-build/Kipple-test.dmg",
};
