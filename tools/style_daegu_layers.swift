import AppKit
import Foundation

// Split an OSM raster tile into a shared apocalypse ground and exact,
// independently renderable water, road, and building overlays.
let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let textureURL = URL(fileURLWithPath: CommandLine.arguments[2])
let tileX = Int(CommandLine.arguments[3])!
let tileY = Int(CommandLine.arguments[4])!
let outputDirectory = URL(fileURLWithPath: CommandLine.arguments[5], isDirectory: true)
guard let inputImage = NSImage(contentsOf: inputURL),
      let inputCG = inputImage.cgImage(forProposedRect: nil, context: nil, hints: nil),
      let textureImage = NSImage(contentsOf: textureURL),
      let textureCG = textureImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
else { fatalError("could not decode source or texture") }

let source = NSBitmapImageRep(cgImage: inputCG)
let texture = NSBitmapImageRep(cgImage: textureCG)
guard let sourceBytes = source.bitmapData, let textureBytes = texture.bitmapData else {
  fatalError("pixel buffer unavailable")
}
let width = source.pixelsWide, height = source.pixelsHigh
let sourceBpp = source.bitsPerPixel / 8
let textureBpp = texture.bitsPerPixel / 8

func makeOutput() -> NSBitmapImageRep {
  NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: width * 4,
    bitsPerPixel: 32
  )!
}
let ground = makeOutput()
let water = makeOutput()
let roads = makeOutput()
let buildings = makeOutput()
let groundBytes = ground.bitmapData!
let waterBytes = water.bitmapData!
let roadBytes = roads.bitmapData!
let buildingBytes = buildings.bitmapData!
let groundRow = ground.bytesPerRow
let waterRow = water.bytesPerRow
let roadRow = roads.bytesPerRow
let buildingRow = buildings.bytesPerRow
let textureWidth = texture.pixelsWide
let textureHeight = texture.pixelsHigh

@inline(__always) func clamp(_ value: Double) -> Double { min(1, max(0, value)) }
@inline(__always) func put(_ bytes: UnsafeMutablePointer<UInt8>, _ row: Int, _ x: Int, _ y: Int,
                           _ r: Double, _ g: Double, _ b: Double, _ a: Double) {
  let p = bytes.advanced(by: y * row + x * 4)
  p[0] = UInt8((clamp(r) * 255).rounded())
  p[1] = UInt8((clamp(g) * 255).rounded())
  p[2] = UInt8((clamp(b) * 255).rounded())
  p[3] = UInt8((clamp(a) * 255).rounded())
}
@inline(__always) func pixel(_ bytes: UnsafeMutablePointer<UInt8>, _ bpp: Int, _ row: Int,
                             _ x: Int, _ y: Int) -> (Double, Double, Double) {
  let p = bytes.advanced(by: y * row + x * bpp)
  return (Double(p[0]) / 255, Double(p[1]) / 255, Double(p[2]) / 255)
}
@inline(__always) func hash(_ x: Int, _ y: Int, _ seed: Int) -> Double {
  var value = UInt64(bitPattern: Int64(x &* 374761393 &+ y &* 668265263 &+ seed &* 1442695041))
  value = (value ^ (value >> 13)) &* 1274126177
  value = value ^ (value >> 16)
  return Double(value & 0xffff) / 65535
}
@inline(__always) func buildingCandidate(_ x: Int, _ y: Int) -> Bool {
  if x < 0 || y < 0 || x >= width || y >= height { return false }
  let map = pixel(sourceBytes, sourceBpp, source.bytesPerRow, x, y)
  let luminance = map.0 * 0.2126 + map.1 * 0.7152 + map.2 * 0.0722
  let saturation = max(map.0, map.1, map.2) - min(map.0, map.1, map.2)
  return saturation < 0.06 && luminance > 0.57 && luminance < 0.90
}
@inline(__always) func roadCandidate(_ x: Int, _ y: Int) -> Int {
  if x < 0 || y < 0 || x >= width || y >= height { return 0 }
  let map = pixel(sourceBytes, sourceBpp, source.bytesPerRow, x, y)
  let bright = map.0 > 0.965 && map.1 > 0.945 && map.2 > 0.90
  let warm = map.0 > 0.91 && map.0 - map.2 > 0.09 && map.1 - map.2 > 0.015
  return warm ? 2 : bright ? 1 : 0
}

var buildingMask = [UInt8](repeating: 0, count: width * height)
for y in 1..<(height - 1) {
  for x in 1..<(width - 1) where buildingCandidate(x, y) {
    var support = 0
    for dy in -1...1 { for dx in -1...1 where (dx != 0 || dy != 0) {
      if buildingCandidate(x + dx, y + dy) { support += 1 }
    }}
    // Remove thin land/road borders while keeping the filled OSM roof shapes.
    if support >= 3 { buildingMask[y * width + x] = 1 }
  }
}

for y in 0..<height {
  for x in 0..<width {
    let map = pixel(sourceBytes, sourceBpp, source.bytesPerRow, x, y)
    let worldX = tileX * 1024 + x - 2
    let worldY = tileY * 1024 + y - 2
    // Shear the shared material gently in world coordinates. This keeps every
    // adjacent tile seamless without repeating the same 1 km texture square.
    let textureX = worldX + worldY * 373 / 1024
    let textureY = worldY + worldX * 227 / 1024
    let tx = ((textureX % textureWidth) + textureWidth) % textureWidth
    let ty = ((textureY % textureHeight) + textureHeight) % textureHeight
    let tex = pixel(textureBytes, textureBpp, texture.bytesPerRow, tx, ty)
    let luminance = map.0 * 0.2126 + map.1 * 0.7152 + map.2 * 0.0722
    let worldSeedX = worldX / 3
    let worldSeedY = worldY / 3

    // Park/woodland blocks retain a subdued olive tint over the same material.
    let greenLand = clamp((map.1 - map.0 - 0.012) * 5.0) * clamp((map.1 - map.2 + 0.015) * 3.0)
    let landMix = greenLand * 0.16
    put(groundBytes, groundRow, x, y,
        tex.0 * (1 - landMix) + 0.17 * landMix,
        tex.1 * (1 - landMix) + 0.20 * landMix,
        tex.2 * (1 - landMix) + 0.11 * landMix, 1)

    // OSM water is blue-dominant. Its footprint remains exact while its surface
    // uses the same dark, smoky palette as the overview artwork.
    let waterMask = clamp((map.2 - map.0 - 0.008) * 9) * clamp((map.2 - map.1 - 0.002) * 8)
    if waterMask > 0.025 {
      let ripple = hash(worldSeedX, worldSeedY, 51) * 0.10
      put(waterBytes, waterRow, x, y,
          0.035 + ripple * 0.15, 0.12 + ripple * 0.38, 0.15 + ripple * 0.52, waterMask)
    } else {
      put(waterBytes, waterRow, x, y, 0, 0, 0, 0)
    }

    // Neutral gray filled polygons are OSM building footprints. Dark roof
    // variation, concrete seams, and a one-sided rim add shallow rooftop relief.
    let buildingInterior = buildingMask[y * width + x] == 1
    if buildingInterior {
      let grain = (hash(worldSeedX, worldSeedY, 103) - 0.5) * 0.11
      let roofTone = clamp(0.19 + (luminance - 0.72) * 0.74 + grain + tex.0 * 0.08)
      let seam = (worldX % 43 == 0 || worldY % 37 == 0) ? 0.075 : 0.0
      let rim = (map.0 - map.1).magnitude < 0.01 ? 0.0 : 0.035
      put(buildingBytes, buildingRow, x, y,
          (roofTone + seam + rim) * 0.78,
          (roofTone * 0.91 + seam) * 0.72,
          (roofTone * 0.80 + seam * 0.8) * 0.68, 0.98)
    } else if x >= 3 && y >= 3 && buildingMask[(y - 3) * width + x - 3] == 1 {
      put(buildingBytes, buildingRow, x, y, 0.035, 0.031, 0.025, 0.42)
    } else {
      put(buildingBytes, buildingRow, x, y, 0, 0, 0, 0)
    }

    // Bright OSM strokes and warm major-road fills are retained as a separate
    // asphalt layer, with restrained rust-colored shoulders and worn centers.
    var roadKind = roadCandidate(x, y)
    if roadKind == 0 {
      for dy in -2...2 { for dx in -2...2 where roadKind == 0 {
        roadKind = roadCandidate(x + dx, y + dy)
      }}
    }
    let roadMask = roadKind > 0 && !buildingInterior && waterMask < 0.1
    if roadMask {
      let wear = hash(worldX / 3, worldY / 3, 211) * 0.065
      if roadKind == 2 {
        put(roadBytes, roadRow, x, y,
            0.406 + wear * 1.4, 0.1995 + wear * 0.63, 0.078 + wear * 0.195, 0.94)
      } else {
        put(roadBytes, roadRow, x, y,
            0.182 + tex.0 * 0.182 + wear * 1.4,
            0.1365 + tex.1 * 0.126 + wear * 0.84,
            0.0936 + tex.2 * 0.0936 + wear * 0.468, 0.96)
      }
    } else {
      put(roadBytes, roadRow, x, y, 0, 0, 0, 0)
    }
  }
}

let layers: [(String, NSBitmapImageRep)] = [
  ("ground", ground), ("water", water), ("roads", roads), ("buildings", buildings)
]
for (name, image) in layers {
  let directory = outputDirectory.appendingPathComponent(name, isDirectory: true)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  guard let data = image.representation(using: .png, properties: [:]) else {
    fatalError("PNG encode failed for \(name)")
  }
  try data.write(to: directory.appendingPathComponent("\(tileX)_\(tileY).png"))
}
