/* The two links to fill in when the store and the DMG are live. Used by the home page and by /buy
   (the page the app's "Buy Kipple Pro" button opens). */
window.KIPPLE_CONFIG = {
  buyURL: "#pricing",      // e.g. your Whop checkout link: https://whop.com/checkout/...
  familyBuyURL: "#pricing", // the Family plan's checkout link (up to 3 Macs, $39)
  // Until launch: the testers' build (CI updates it on every push to main). At launch:
  // https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg (or the DMG on this site).
  downloadURL: "https://github.com/LoGiSTeRr/Kipple/releases/download/test-build/Kipple-test.dmg",
};
