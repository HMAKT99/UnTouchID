#!/usr/bin/env swift
// Renders the TouchBridge app icon (1024x1024 PNG) with CoreGraphics.
// Usage: swift scripts/generate-icon.swift <output.png> [--full-bleed]
//   default      macOS style: rounded-square body on a transparent canvas
//   --full-bleed square, opaque (iOS / listings; the OS applies its own mask)
import AppKit
import CoreGraphics

let args = CommandLine.arguments
guard args.count >= 2 else { print("usage: generate-icon.swift <out.png> [--full-bleed]"); exit(1) }
let outPath = args[1]
let fullBleed = args.contains("--full-bleed")

let size = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

// Body: Apple's macOS grid puts an 824pt rounded square in a 1024 canvas.
let body: CGRect = fullBleed ? CGRect(x: 0, y: 0, width: size, height: size)
                             : CGRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = fullBleed ? CGPath(rect: body, transform: nil)
                         : CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

if !fullBleed {  // soft drop shadow, as macOS icons have
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.35))
    ctx.addPath(bodyPath); ctx.setFillColor(rgb(0x0B0B1A)); ctx.fillPath()
    ctx.restoreGState()
}

// Background: deep navy vertical gradient (brand colours from social preview).
ctx.saveGState()
ctx.addPath(bodyPath); ctx.clip()
let bg = CGGradient(colorsSpace: cs, colors: [rgb(0x1A2350), rgb(0x0A0B18)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
// Faint glow behind the print.
let glow = CGGradient(colorsSpace: cs, colors: [rgb(0x2A6BFF, 0.28), rgb(0x2A6BFF, 0)] as CFArray, locations: [0, 1])!
let c = CGPoint(x: body.midX, y: body.midY)
ctx.drawRadialGradient(glow, startCenter: c, startRadius: 0, endCenter: c, endRadius: body.width * 0.48, options: [])
ctx.restoreGState()

// Fingerprint: concentric ridges, each an arc with a gap, drawn as a stroke mask
// and filled with a green -> blue gradient.
let scale = body.width / 824
let ridges = 6
let spacing: CGFloat = 46 * scale
let lineW: CGFloat = 22 * scale
let fp = CGMutablePath()
for i in 0..<ridges {
    let r = spacing * (CGFloat(i) + 0.9)
    // Each ridge leaves a gap at the bottom, rotated a little per ring for an organic look.
    let gap: CGFloat = .pi * (0.30 + 0.05 * CGFloat(i % 3))
    let tilt: CGFloat = (i % 2 == 0 ? 1 : -1) * 0.12 * CGFloat(i) / CGFloat(ridges)
    let mid = -CGFloat.pi / 2 + tilt
    let ridge = CGMutablePath()
    ridge.addArc(center: c, radius: r, startAngle: mid + gap / 2, endAngle: mid - gap / 2 + 2 * .pi, clockwise: false)
    fp.addPath(ridge)  // separate subpath so arcs aren't joined
}
// Centre whorl.
let whorl = CGMutablePath()
whorl.addArc(center: c, radius: spacing * 0.2, startAngle: 0, endAngle: .pi * 1.4, clockwise: false)
fp.addPath(whorl)

ctx.saveGState()
ctx.addPath(fp.copy(strokingWithWidth: lineW, lineCap: .round, lineJoin: .round, miterLimit: 10))
ctx.clip()
let ink = CGGradient(colorsSpace: cs, colors: [rgb(0x3BE37A), rgb(0x2A8CFF)] as CFArray, locations: [0, 1])!
let span = spacing * CGFloat(ridges)
ctx.drawLinearGradient(ink, start: CGPoint(x: c.x - span, y: c.y + span), end: CGPoint(x: c.x + span, y: c.y - span), options: [])
ctx.restoreGState()

let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: outPath))
print("wrote \(outPath)")
