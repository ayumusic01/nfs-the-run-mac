import AppKit
import CoreGraphics
import Foundation

// Usage: keyinject.swift <pid> <key> [hold_ms]
let args = CommandLine.arguments
guard args.count >= 3, let pid = Int32(args[1]) else {
  fputs("usage: keyinject <pid> <key> [hold_ms]\n", stderr)
  exit(2)
}
let map: [String: CGKeyCode] = [
  "enter": 36, "return": 36, "space": 49, "a": 0, "b": 11, "x": 7, "y": 16,
  "up": 126, "down": 125, "left": 123, "right": 124, "escape": 53,
  "z": 6, "c": 8, "shift": 56, "tab": 48,
]
guard let code = map[args[2].lowercased()] else {
  fputs("unknown key \(args[2])\n", stderr)
  exit(2)
}
let holdMs = args.count >= 4 ? Int(args[3]) ?? 150 : 150
let app = NSRunningApplication(processIdentifier: pid)
if app != nil {
  _ = app!.activate(options: [.activateAllWindows])
  usleep(100_000)
}
if CommandLine.arguments.contains("--check") {
  print("AXTrusted=\(AXIsProcessTrusted()) activated=\(app?.isActive ?? false)")
}
let src = CGEventSource(stateID: .hidSystemState)
guard let down = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true),
      let up = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false) else {
  fputs("CGEvent creation failed\n", stderr)
  exit(3)
}
down.post(tap: .cghidEventTap)
usleep(UInt32(holdMs * 1000))
up.post(tap: .cghidEventTap)
print("posted \(args[2]) to pid \(pid)")
