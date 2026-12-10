import AppKit
import Foundation

// Composites one shared apocalypse ground texture beneath exact OSM geometry.
// Absolute tile coordinates keep the ground texture continuous across all 40x22 tiles.
let args = CommandLine.arguments
let input = URL(fileURLWithPath: args[1])
let textureURL = URL(fileURLWithPath: args[2])
let output = URL(fileURLWithPath: args[3])
let tileX = Int(args[4])!, tileY = Int(args[5])!
guard let mapImage = NSImage(contentsOf: input),
      let mapCG = mapImage.cgImage(forProposedRect: nil, context: nil, hints: nil),
      let textureImage = NSImage(contentsOf: textureURL),
      let textureCG = textureImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
else { fatalError("could not decode map or texture") }
let map = NSBitmapImageRep(cgImage: mapCG)
let texture = NSBitmapImageRep(cgImage: textureCG)
guard let data = map.bitmapData, let texData = texture.bitmapData else { fatalError("pixel buffer unavailable") }
let width = map.pixelsWide, height = map.pixelsHigh
let bpp = map.bitsPerPixel / 8, row = map.bytesPerRow
let tbpp = texture.bitsPerPixel / 8, trow = texture.bytesPerRow
@inline(__always) func clamp(_ n: Double) -> Double { max(0, min(1, n)) }
@inline(__always) func luminance(_ x: Int, _ y: Int) -> Double {
  let px = data.advanced(by: y * row + x * bpp)
  return (0.2126 * Double(px[0]) + 0.7152 * Double(px[1]) + 0.0722 * Double(px[2])) / 255
}
for y in 1..<(height - 1) {
  for x in 1..<(width - 1) {
    let mapPixel = data.advanced(by: y * row + x * bpp)
    let worldX = tileX * 1024 + x - 2
    let worldY = tileY * 1024 + y - 2
    let tx = ((worldX % 1024) + 1024) % 1024
    let ty = ((worldY % 1024) + 1024) % 1024
    let texPixel = texData.advanced(by: ty * trow + tx * tbpp)
    let r = Double(mapPixel[0]) / 255, g = Double(mapPixel[1]) / 255, b = Double(mapPixel[2]) / 255
    let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    let roadAmber = clamp((r - g - 0.035) * 8.0) * clamp((g - b - 0.060) * 3.3)
    let dx = abs(luminance(x + 1, y) - luminance(x - 1, y))
    let dy = abs(luminance(x, y + 1) - luminance(x, y - 1))
    let mapEdge = clamp((dx + dy - 0.008) * 14.0)
    let mapFill = clamp((lum - 0.935) * 15.0)
    let mapShadow = clamp((0.90 - lum) * 1.5)
    let water = clamp((b - r - 0.025) * 3.0)
    let vegetation = clamp((g - r - 0.018) * 3.0)
    let tr = Double(texPixel[0]) / 255, tg = Double(texPixel[1]) / 255, tb = Double(texPixel[2]) / 255
    let red = clamp(tr * 0.65 + mapFill * 0.26 - mapShadow * 0.08 + mapEdge * 0.25 + roadAmber * 0.28 + water * 0.04)
    let green = clamp(tg * 0.68 + mapFill * 0.21 - mapShadow * 0.07 + mapEdge * 0.20 + roadAmber * 0.12 + water * 0.07 + vegetation * 0.04)
    let blue = clamp(tb * 0.62 + mapFill * 0.13 - mapShadow * 0.05 + mapEdge * 0.11 - roadAmber * 0.02 + water * 0.18)
    mapPixel[0] = UInt8((red * 255).rounded())
    mapPixel[1] = UInt8((green * 255).rounded())
    mapPixel[2] = UInt8((blue * 255).rounded())
  }
}
guard let encoded = map.representation(using: .png, properties: [:]) else { fatalError("PNG encode failed") }
try! encoded.write(to: output)
