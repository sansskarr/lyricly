import CoreGraphics
import Foundation
let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
for w in list where (w[kCGWindowOwnerName as String] as? String) == "Lyricly" {
    let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
    print("pid", w[kCGWindowOwnerPID as String] ?? "", "onscreen", w[kCGWindowIsOnscreen as String] ?? false, "layer", w[kCGWindowLayer as String] ?? "", "size", b["Width"] ?? "", b["Height"] ?? "")
}
let front = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
print("front-most on-screen owners:", front.prefix(6).compactMap { $0[kCGWindowOwnerName as String] as? String })
