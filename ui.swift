// Looks at and presses things in another app's windows, for the lab's screenshots.
import AppKit
import ApplicationServices
let a = CommandLine.arguments
func attr(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil }
func str(_ e: AXUIElement, _ k: String) -> String { if let s = attr(e, k) as? String { return s }; if let n = attr(e, k) as? NSNumber { return n.stringValue }; return "" }
func frame(_ e: AXUIElement) -> CGRect {
  var p = CGPoint.zero, s = CGSize.zero
  if let v = attr(e, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
  if let v = attr(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &s) }
  return CGRect(origin: p, size: s) }
func label(_ e: AXUIElement) -> String { [str(e, kAXTitleAttribute), str(e, kAXDescriptionAttribute), str(e, kAXValueAttribute), str(e, kAXHelpAttribute)].filter { !$0.isEmpty }.joined(separator: " | ") }
var count = 0
func walk(_ e: AXUIElement, _ d: Int, _ visit: (AXUIElement, Int) -> Bool) -> Bool {
  count += 1; if count > 6000 || d > 25 { return false }
  if visit(e, d) { return true }
  for c in (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] { if walk(c, d + 1, visit) { return true } }
  return false }
func click(_ p: CGPoint, _ n: Int = 1) {
  for i in 1...n { for t in [CGEventType.leftMouseDown, .leftMouseUp] { let ev = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!; ev.setIntegerValueField(.mouseEventClickState, value: Int64(i)); ev.post(tap: .cghidEventTap); usleep(60_000) } } }
if a[1] == "trusted" { print("accessibility:", AXIsProcessTrusted()); exit(0) }
if a[1] == "move" { let p = CGPoint(x: Double(a[2])!, y: Double(a[3])!); CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap); exit(0) }
if a[1] == "click" { click(CGPoint(x: Double(a[2])!, y: Double(a[3])!), a.count > 4 ? Int(a[4])! : 1); exit(0) }
if a[1] == "optclick" { let p = CGPoint(x: Double(a[2])!, y: Double(a[3])!)
  func opt(_ down: Bool) { let ev = CGEvent(keyboardEventSource: nil, virtualKey: 58, keyDown: down)!; ev.type = .flagsChanged; ev.flags = down ? .maskAlternate : []; ev.post(tap: .cghidEventTap); usleep(500_000) }
  opt(true); for t in [CGEventType.leftMouseDown, .leftMouseUp] { let ev = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!; ev.flags = .maskAlternate; ev.post(tap: .cghidEventTap); usleep(80_000) }; opt(false); exit(0) }
if a[1] == "rclick" { let p = CGPoint(x: Double(a[2])!, y: Double(a[3])!); for t in [CGEventType.rightMouseDown, .rightMouseUp] { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .right)!.post(tap: .cghidEventTap); usleep(80_000) }; exit(0) }
if a[1] == "type" { for c in a[2].utf16 { for down in [true, false] { let ev = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)!; var u = c; ev.keyboardSetUnicodeString(stringLength: 1, unicodeString: &u); ev.post(tap: .cghidEventTap); usleep(8_000) } }; exit(0) }
if a[1] == "key" { var f: CGEventFlags = []; if a.count > 3 { if a[3].contains("c") { f.insert(.maskCommand) }; if a[3].contains("s") { f.insert(.maskShift) }; if a[3].contains("o") { f.insert(.maskAlternate) } }
  for down in [true, false] { let ev = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(a[2])!, keyDown: down)!; ev.flags = f; ev.post(tap: .cghidEventTap); usleep(40_000) }; exit(0) }
guard let r = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == a[2] || $0.bundleIdentifier == a[2] }) else { print("not running: \(a[2])"); exit(1) }
r.activate(options: [.activateAllWindows]); usleep(300_000)
let app = AXUIElementCreateApplication(r.processIdentifier)
switch a[1] {
case "dump":
  for w in (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
    count = 0; var n = 0; let limit = a.count > 3 ? Int(a[3])! : 200
    _ = walk(w, 0) { e, d in let l = label(e), role = str(e, kAXRoleAttribute); if !l.isEmpty || role == "AXButton" || role == "AXWindow" { let f = frame(e); n += 1
      print(String(repeating: " ", count: d) + "\(role) [\(Int(f.midX)),\(Int(f.midY))] \(l.prefix(160).replacingOccurrences(of: "\n", with: " "))") }; return n > limit } }
case "menus":
  if let bar = attr(app, kAXMenuBarAttribute) { _ = walk(bar as! AXUIElement, 0) { e, d in let t = str(e, kAXTitleAttribute); if !t.isEmpty { print(String(repeating: " ", count: d) + t) }; return false } }
case "menu":
  let want = a[3]
  if let bar = attr(app, kAXMenuBarAttribute) { let ok = walk(bar as! AXUIElement, 0) { e, _ in guard str(e, kAXRoleAttribute) == "AXMenuItem", str(e, kAXTitleAttribute).range(of: want, options: .regularExpression) != nil else { return false }
    print("menu \(str(e, kAXTitleAttribute)): \(AXUIElementPerformAction(e, kAXPressAction as CFString) == .success ? "ok" : "failed")"); return true }; if !ok { print("no menu item \(want)") } }
case "press":
  var done = false
  for w in (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] where !done { count = 0
    done = walk(w, 0) { e, _ in let l = label(e); guard !l.isEmpty, l.range(of: a[3], options: .regularExpression) != nil, frame(e).width > 0 else { return false }
      let ok = AXUIElementPerformAction(e, kAXPressAction as CFString) == .success; if !ok { let f = frame(e); click(CGPoint(x: f.midX, y: f.midY)) }
      print("pressed \(l.prefix(80)): \(ok ? "ok" : "by clicking")"); return true } }
  if !done { print("nothing called \(a[3])") }
case "popup": // popup <app> <text on the pop-up button> <menu item>
  var btn: AXUIElement?
  for w in (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] where btn == nil { count = 0
    _ = walk(w, 0) { e, _ in guard ["AXPopUpButton", "AXMenuButton"].contains(str(e, kAXRoleAttribute)), label(e).range(of: a[3], options: .regularExpression) != nil else { return false }; btn = e; return true } }
  guard let b = btn else { print("no pop-up \(a[3])"); break }
  AXUIElementSetMessagingTimeout(b, 2)
  if AXUIElementPerformAction(b, kAXPressAction as CFString) != .success { usleep(200_000) }
  usleep(900_000); var hit = false; count = 0
  _ = walk(b, 0) { e, _ in guard str(e, kAXRoleAttribute) == "AXMenuItem" else { return false }; let l = str(e, kAXTitleAttribute); if !l.isEmpty { print("  choice: \(l)") }
    guard !hit, l.range(of: a[4], options: .regularExpression) != nil else { return false }
    hit = AXUIElementPerformAction(e, kAXPressAction as CFString) == .success; return false }
  print("popup \(a[4]): \(hit ? "ok" : "not found")")
case "texts": // only the words on screen, top to bottom
  for w in (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] { count = 0; var rows: [(CGFloat, CGFloat, String)] = []
    _ = walk(w, 0) { e, _ in let r = str(e, kAXRoleAttribute); guard ["AXStaticText", "AXButton", "AXCheckBox", "AXHeading", "AXLink", "AXTextField", "AXCell", "AXRadioButton", "AXPopUpButton"].contains(r) else { return false }
      let l = label(e); if !l.isEmpty { let f = frame(e); rows.append((f.minY, f.minX, "\(r == "AXStaticText" ? "" : r + " ")\(l.prefix(300).replacingOccurrences(of: "\n", with: " / "))")) }; return false }
    print("window \(str(w, kAXTitleAttribute))"); for r in rows.sorted(by: { ($0.0, $0.1) < ($1.0, $1.1) }) { print("  \(Int(r.0)),\(Int(r.1)) \(r.2)") } }
default: break }
