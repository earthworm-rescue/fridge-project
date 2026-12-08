// 공간 테마 배경 PNG 고치기 (docs/assets-spaces.md 4장).
// 빌드: swiftc -O tools/unflatten_png.swift -o /tmp/unflatten_png
// usage: unflatten in.png out.png opacity matte
// Figma MCP PNG export flattens a node with layer opacity `a` onto a dark matte (#1e1e1e = 30).
// out = a*src + (1-a)*matte  ->  src = (out - (1-a)*matte) / a.  Writes straight-alpha PNG with alpha = a.
// Then re-flattens the result onto the matte and reports the max difference vs the input.
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
let inURL = URL(fileURLWithPath: a[1]), outURL = URL(fileURLWithPath: a[2])
let op = Double(a[3])!, matte = Double(a[4])!
let src = CGImageSourceCreateWithURL(inURL as CFURL, nil)!
let im = CGImageSourceCreateImageAtIndex(src, 0, nil)!
let w = im.width, h = im.height
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(im, in: CGRect(x: 0, y: 0, width: w, height: h))
let d = ctx.data!.assumingMemoryBound(to: UInt8.self)
var buf = [UInt8](repeating: 0, count: w * h * 4)
let alpha = UInt8((op * 255).rounded())
let aEff = Double(alpha) / 255
var maxDiff = 0, clipped = 0
for i in 0..<(w * h) {
    precondition(d[i * 4 + 3] == 255, "input must be opaque")
    for c in 0..<3 {
        let o = Double(d[i * 4 + c])
        var s = (o - (1 - aEff) * matte) / aEff
        if s < 0 || s > 255 { clipped += 1; s = min(255, max(0, s)) }
        let v = UInt8(s.rounded())
        buf[i * 4 + c] = v
        let back = Int((aEff * Double(v) + (1 - aEff) * matte).rounded())
        maxDiff = max(maxDiff, abs(back - Int(o)))
    }
    buf[i * 4 + 3] = alpha
}
let provider = CGDataProvider(data: Data(buf) as CFData)!
let outIm = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: cs,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider,
                    decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, outIm, nil)
CGImageDestinationFinalize(dest)
print("\(a[2]) \(w)x\(h) alpha=\(alpha) maxDiff=\(maxDiff) clippedChannels=\(clipped)")
