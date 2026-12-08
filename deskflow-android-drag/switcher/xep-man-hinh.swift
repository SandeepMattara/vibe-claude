// Dat man hinh "SideScreen" (tablet) ngoai cung ben phai, can mep tren.
// Thoat voi ma 2 neu chua thay man hinh SideScreen.
import AppKit
import CoreGraphics

var ids = [CGDirectDisplayID](repeating: 0, count: 16)
var n: UInt32 = 0
CGGetActiveDisplayList(16, &ids, &n)
let active = Array(ids.prefix(Int(n)))

func name(_ id: CGDirectDisplayID) -> String {
  NSScreen.screens.first {
    ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id
  }?.localizedName ?? ""
}

guard let tablet = active.first(where: { name($0).localizedCaseInsensitiveContains("SideScreen") }) else {
  print("SideScreen display not found")
  exit(2)
}
let others = active.filter { $0 != tablet }
let rightEdge = others.map { CGDisplayBounds($0).maxX }.max() ?? 0
let top = others.map { CGDisplayBounds($0).minY }.min() ?? 0

let b = CGDisplayBounds(tablet)
if b.minX == rightEdge && b.minY == top {
  print("already rightmost at x=\(Int(rightEdge))")
  exit(0)
}
var cfg: CGDisplayConfigRef?
CGBeginDisplayConfiguration(&cfg)
CGConfigureDisplayOrigin(cfg, tablet, Int32(rightEdge), Int32(top))
let ok = CGCompleteDisplayConfiguration(cfg, .permanently) == .success
print(ok ? "moved SideScreen to x=\(Int(rightEdge))" : "failed to move")
exit(ok ? 0 : 1)
