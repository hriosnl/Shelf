import Cocoa
let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let count = info.filter { ($0[kCGWindowOwnerName as String] as? String) == "Shelf" }.count
print(count)