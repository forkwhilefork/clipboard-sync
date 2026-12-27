// clipwatch: watch the macOS clipboard and push any new image to the VM,
// where `clipboard-recv` places it on the headless X clipboard that
// Claude Code reads with Ctrl+V.
//
//   swiftc -O -o ~/bin/clipwatch clipwatch.swift     (needs Xcode CLT)
//   ~/bin/clipwatch root@YOUR_VM
import AppKit
import Foundation

let host = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "root@YOUR_VM"
let pb = NSPasteboard.general
var lastCount = pb.changeCount
var lastHash = 0

func log(_ s: String) {
    let t = ISO8601DateFormatter().string(from: Date())
    FileHandle.standardError.write("\(t) \(s)\n".data(using: .utf8)!)
}

func currentPNG() -> Data? {
    // Images copied as data (screenshots, browsers) and image files copied
    // in Finder both load through NSImage; plain text yields nil.
    guard let types = pb.types else { return nil }
    let imageish = types.contains { [.png, .tiff, .fileURL].contains($0) || $0.rawValue.contains("image") }
    guard imageish, let img = NSImage(pasteboard: pb),
          let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { return nil }
    return png
}

func push(_ png: Data) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
    p.arguments = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=5", host, "clipboard-recv"]
    let input = Pipe(), output = Pipe()
    p.standardInput = input
    p.standardOutput = output
    p.standardError = output
    do { try p.run() } catch { log("ssh failed to start: \(error)"); return }
    input.fileHandleForWriting.write(png)
    try? input.fileHandleForWriting.close()
    p.waitUntilExit()
    let msg = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    log(p.terminationStatus == 0 ? "pushed \(png.count) bytes: \(msg)" : "push failed (\(p.terminationStatus)): \(msg)")
}

log("watching clipboard, pushing images to \(host)")
while true {
    Thread.sleep(forTimeInterval: 0.4)
    let c = pb.changeCount
    if c == lastCount { continue }
    lastCount = c
    guard let png = currentPNG() else { continue }
    let h = png.hashValue
    if h == lastHash { continue }
    lastHash = h
    push(png)
}
