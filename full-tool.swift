import Foundation
let a = CommandLine.arguments, u = URL(fileURLWithPath: a[2])
func say(_ e: Error) { let n = e as NSError; let p = n.userInfo[NSUnderlyingErrorKey] as? NSError
  print("FAILED: \(n.localizedDescription) [\(n.domain) \(n.code)\(p.map { ", \($0.domain) \($0.code)" } ?? "")]") }
switch a[1] {
case "remove": do { try FileManager.default.removeItem(at: u); print("removed") } catch { say(error) }
case "trash": do { var r: NSURL?; try FileManager.default.trashItem(at: u, resultingItemURL: &r); print("in the Trash: \(r?.path ?? "?")") } catch { say(error) }
case "reserve":
  let fd = open(a[2], O_CREAT | O_RDWR, 0o644), want = off_t(a[3])!
  var f = fstore_t(fst_flags: UInt32(F_ALLOCATEALL), fst_posmode: Int32(F_PEOFPOSMODE), fst_offset: 0, fst_length: want, fst_bytesalloc: 0)
  let r = fcntl(fd, F_PREALLOCATE, &f); print("reserve \(want): \(r == 0 ? "ok" : String(cString: strerror(errno))) got \(f.fst_bytesalloc), resize \(ftruncate(fd, want) == 0 ? "ok" : String(cString: strerror(errno)))"); close(fd)
case "free":
  let v = try! u.resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
  print("free \(v.volumeAvailableCapacity ?? -1) bytes, available incl. purgeable \(v.volumeAvailableCapacityForImportantUsage ?? -1)")
default: break }
