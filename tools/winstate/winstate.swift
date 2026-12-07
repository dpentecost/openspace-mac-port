// Logs once per second: unix time, frontmost app, and for each OpenSpace window whether it
// is on screen, its bounds, and how many on-screen windows of other apps lie above it
// (layer=<n> added in P3b).
// usage: winstate [seconds]   (P0: measurement-condition logger; no screen recording needed)
//        winstate --screens   one line per display: name, frame (global, top-left origin as
//                             CGWindow bounds), refresh rate, scale, main (P2a step 9)
// Each window entry names the display that holds its centre (screen=<n>, as --screens).
import AppKit
import CoreGraphics
setvbuf(stdout, nil, _IOLBF, 0)
_ = NSApplication.shared
// NSScreen frames have a bottom-left origin on the main screen; CGWindow bounds top-left.
let mainH = NSScreen.screens.first?.frame.height ?? 0
func topLeft(_ f: NSRect) -> CGRect { CGRect(x: f.minX, y: mainH - f.maxY, width: f.width, height: f.height) }
func screenOf(_ r: CGRect) -> String {
    let c = CGPoint(x: r.midX, y: r.midY)
    for (i, s) in NSScreen.screens.enumerated() where topLeft(s.frame).contains(c) { return "\(i)" }
    return "none"
}
if CommandLine.arguments.dropFirst().first == "--screens" {
    for (i, s) in NSScreen.screens.enumerated() {
        let f = topLeft(s.frame)
        let id = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        let mode = CGDisplayCopyDisplayMode(id)
        print("screen=\(i) name=\"\(s.localizedName)\" frame=\(Int(f.width))x\(Int(f.height))@\(Int(f.minX)),\(Int(f.minY)) " +
              "refresh_hz=\(mode?.refreshRate ?? 0) max_fps=\(s.maximumFramesPerSecond) " +
              "scale=\(s.backingScaleFactor) main=\(CGDisplayIsMain(id) != 0) displayID=\(id)")
    }
    exit(0)
}
let secs = CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) ?? 3600 : 3600
for _ in 0..<secs {
    let front = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
    let all = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]) ?? []
    let every = (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]]) ?? []
    var out: [String] = []
    // OpenSpace's windows at the normal level (0), floating (3, "floating": true) and SGCT's
    // full screen (25, NSMainMenuWindowLevel + 1) (P3b: the last two were not seen before)
    for w in every where (w[kCGWindowOwnerName as String] as? String) == "OpenSpace"
                        && [0, 3, 25].contains((w[kCGWindowLayer as String] as? Int) ?? -1) {
        let num = w[kCGWindowNumber as String] as? Int ?? -1
        let on = (w[kCGWindowIsOnscreen as String] as? Bool) ?? false
        let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
        let r = CGRect(x: b["X"] as? Double ?? 0, y: b["Y"] as? Double ?? 0,
                       width: b["Width"] as? Double ?? 0, height: b["Height"] as? Double ?? 0)
        // on-screen windows above it (front-to-back order) that overlap it
        var above = 0, covered = 0.0
        for o in all {
            if (o[kCGWindowNumber as String] as? Int) == num { break }
            // other apps' windows from the normal level up to the full-screen level; the
            // Window Server's own (cursor, rims) do not count
            let layer = (o[kCGWindowLayer as String] as? Int) ?? -1
            let owner = (o[kCGWindowOwnerName as String] as? String) ?? ""
            guard layer >= 0, layer <= 25, owner != "Window Server",
                  let ob = o[kCGWindowBounds as String] as? [String: Any] else { continue }
            let orr = CGRect(x: ob["X"] as? Double ?? 0, y: ob["Y"] as? Double ?? 0,
                             width: ob["Width"] as? Double ?? 0, height: ob["Height"] as? Double ?? 0)
            // P7 step 5: on macOS 27.0 Notification Center keeps an empty, see-through window
            // over the whole of a display (layer 21, named "Notification Center"); it does not
            // slow OpenSpace (frame times and shots as P6's), so it is not cover. Its banners
            // and every other window still count.
            if owner == "Notification Center", layer == 21,
               NSScreen.screens.contains(where: { topLeft($0.frame) == orr }) { continue }
            let i = r.intersection(orr)
            if !i.isNull && i.width * i.height > 0 { above += 1; covered = max(covered, i.width * i.height / (r.width * r.height)) }
        }
        out.append("win=\(num) onscreen=\(on) \(Int(r.width))x\(Int(r.height))@\(Int(r.minX)),\(Int(r.minY)) screen=\(screenOf(r)) above=\(above) maxcover=\(String(format: "%.2f", covered)) layer=\((w[kCGWindowLayer as String] as? Int) ?? -1)")
    }
    // seconds since the last keyboard, mouse or trackpad input (P2a step 9: is the cap
    // state tied to someone using the Mac?)
    let anyInput = CGEventType(rawValue: ~0)!
    let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    print(String(format: "%.1f", Date().timeIntervalSince1970), String(format: "idle=%.0f", idle), "front=\(front)", out.isEmpty ? "no-window" : out.joined(separator: " "))
    Thread.sleep(forTimeInterval: 1)
}
