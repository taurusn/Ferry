// Draws a test picture whose content no one could guess: a phrase in large letters and a shape, on a plain ground.
// Usage: swift spikes/code-photo/render.swift "<phrase>" <out.jpg> [width height]
import AppKit

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: render.swift <phrase> <out.jpg> [w h]"); exit(2) }
let phrase = args[1]
let out = URL(fileURLWithPath: args[2])
let w = args.count > 4 ? Int(args[3]) ?? 1600 : 1600
let h = args.count > 4 ? Int(args[4]) ?? 1200 : 1200

guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                                 hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(calibratedRed: 0.96, green: 0.90, blue: 0.62, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: w, height: h).fill()
// A purple triangle in the top left corner.
let tri = NSBezierPath()
tri.move(to: NSPoint(x: 80, y: h - 80))
tri.line(to: NSPoint(x: 380, y: h - 80))
tri.line(to: NSPoint(x: 230, y: h - 340))
tri.close()
NSColor(calibratedRed: 0.45, green: 0.2, blue: 0.6, alpha: 1).setFill()
tri.fill()
// As large as fits across, so a portrait picture still holds the whole phrase.
var fontSize = CGFloat(h) / 7
var s = NSAttributedString(string: phrase, attributes: [.font: NSFont.boldSystemFont(ofSize: fontSize), .foregroundColor: NSColor.black])
while s.size().width > CGFloat(w) * 0.9, fontSize > 8 {
    fontSize *= 0.92
    s = NSAttributedString(string: phrase, attributes: [.font: NSFont.boldSystemFont(ofSize: fontSize), .foregroundColor: NSColor.black])
}
let size = s.size()
s.draw(at: NSPoint(x: (CGFloat(w) - size.width) / 2, y: (CGFloat(h) - size.height) / 2 - CGFloat(h) / 10))
NSGraphicsContext.restoreGraphicsState()
guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) else { exit(1) }
try data.write(to: out)
print("\(out.path) \(data.count) bytes \(w)x\(h)")
