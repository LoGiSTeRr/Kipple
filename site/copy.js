// A Copy button on every command in the guides. Without a script the page simply has no button.
(function () {
  if (!(navigator.clipboard && navigator.clipboard.writeText)) return;
  document.querySelectorAll(".gbody pre:not(.out)").forEach(function (pre) {
    var box = document.createElement("div"), button = document.createElement("button"), back;
    box.className = "gcode";
    button.type = "button";
    button.textContent = "Copy";
    button.setAttribute("aria-live", "polite");
    pre.replaceWith(box);
    box.append(pre, button);
    button.addEventListener("click", function () {
      // Without the last line break: pasted into Terminal, that would run the command before anyone has read it.
      navigator.clipboard.writeText(pre.textContent.replace(/\n+$/, "")).then(function () { say("Copied"); }, function () {
        getSelection().selectAllChildren(pre); // not allowed to copy: mark it, so one key press does it
        say("Press ⌘C");
      });
    });
    function say(text) {
      button.textContent = text;
      clearTimeout(back);
      back = setTimeout(function () { button.textContent = "Copy"; }, 2000);
    }
  });
})();
