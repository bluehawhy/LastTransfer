import AppKit
import Foundation

// Applies a map-preserving charcoal/umber apocalypse grade to one 1028px OSM tile.
// Noise is derived from absolute map-pixel coordinates so neighboring tiles share it.
let args = CommandLine.arguments
let input = URL(fileURLWithPath: args[1])
let output = URL(fileURLWithPath: args[2])
let tileX = Double(args[3])!, tileY = Double(args[4])!
guard let image = NSImage(contentsOf: input), let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fatalError("decode failed") }
let rep = NSBitmapImageRep(cgImage: cg)
guard let data = rep.bitmapData else { fatalError("pixel buffer unavailable") }
let width = rep.pixelsWide, height = rep.pixelsHigh
let bytesPerPixel = rep.bitsPerPixel / 8, rowBytes = rep.bytesPerRow
@inline(__always) func clamp(_ n: Double) -> Double { max(0, min(1, n)) }
@inline(__always) func wave(_ x: Double, _ y: Double) -> Double {
  sin(x * 0.0043 + sin(y * 0.0061)) * cos(y * 0.0052 + cos(x * 0.0037))
}
for y in 0..<height {
  let gy = tileY * 1024 + Double(y)
  for x in 0..<width {
    let gx = tileX * 1024 + Double(x)
    let p = data.advanced(by: y * rowBytes + x * bytesPerPixel)
    let r = Double(p[0]) / 255, g = Double(p[1]) / 255, b = Double(p[2]) / 255
    let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    let terrain = 0.020 + 0.32 * pow(lum, 1.18)
    let roadAmber = clamp((r - g - 0.035) * 8.0) * clamp((g - b - 0.060) * 3.3)
    let haze = wave(gx, gy) * 0.020
    let grain = sin(gx * 0.19 + gy * 0.11) * cos(gy * 0.17 - gx * 0.07) * 0.004
    let red = clamp(terrain * (0.98 + 0.28 * (r - lum)) + 0.012 + roadAmber * 0.20 + haze + grain)
    let green = clamp(terrain * (0.91 + 0.22 * (g - lum)) + 0.005 + roadAmber * 0.09 + haze * 0.72 + grain)
    let blue = clamp(terrain * (0.74 + 0.20 * (b - lum)) - roadAmber * 0.025 + haze * 0.38 + grain * 0.7)
    p[0] = UInt8((red * 255).rounded())
    p[1] = UInt8((green * 255).rounded())
    p[2] = UInt8((blue * 255).rounded())
  }
}
guard let encoded = rep.representation(using: .png, properties: [:]) else { fatalError("encode failed") }
try! encoded.write(to: output)
