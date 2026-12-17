#!/usr/bin/env swift
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct FontSpec {
    let name: String
    let fontSize: CGFloat
    let chars: [Character]
    let tracking: Int
    let padX: Int
    let extraHeightTop: Int
    let extraHeightBottom: Int
    let lineHeightOverride: Int?
}

func loadFont(size: CGFloat) -> CTFont {
    let paths = [
        "/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf",
        "/System/Library/Fonts/Supplemental/DIN Alternate Bold.ttf",
    ]
    for p in paths {
        let url = URL(fileURLWithPath: p) as CFURL
        if let descs = CTFontManagerCreateFontDescriptorsFromURL(url) as? [CTFontDescriptor],
           let first = descs.first {
            return CTFontCreateWithFontDescriptor(first, size, nil)
        }
    }
    return CTFontCreateWithName("AvenirNextCondensed-Bold" as CFString, size, nil)
}

struct GlyphBitmap {
    let scalar: UInt32
    let ch: Character
    let width: Int
    let height: Int
    let xoffset: Int
    let yoffset: Int
    let xadvance: Int
    let rgba: [UInt8] // width * height * 4
}

func renderGlyph(font: CTFont, ch: Character, capH: Int, lineH: Int, baselineFromTop: Int, tracking: Int) -> GlyphBitmap {
    let scalar = ch.unicodeScalars.first!.value
    var uniChar = UniChar(scalar)
    var glyph: CGGlyph = 0
    CTFontGetGlyphsForCharacters(font, &uniChar, &glyph, 1)

    var adv = CGSize.zero
    CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &adv, 1)
    let bbox = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)

    if ch == " " {
        let advInt = max(3, Int(round(adv.width)) + tracking)
        return GlyphBitmap(scalar: scalar, ch: ch, width: 1, height: 1, xoffset: 0, yoffset: 0, xadvance: advInt, rgba: [0, 0, 0, 0])
    }

    // Measure tight pixel bounds by rendering into a scratch canvas
    let canvasW = max(16, Int(ceil(max(adv.width, bbox.maxX - min(0, bbox.minX)))) + 16)
    let canvasH = lineH + 16
    let originX: CGFloat = 6.0 - min(0.0, floor(bbox.minX))
    // CoreGraphics y=0 is bottom; we want baseline at baselineFromTop from top of lineH
    // Add 8px top padding in scratch canvas
    let baselineY_CG = CGFloat(canvasH - 8 - baselineFromTop)

    var buf = [UInt8](repeating: 0, count: canvasW * canvasH * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: &buf,
        width: canvasW,
        height: canvasH,
        bitsPerComponent: 8,
        bytesPerRow: canvasW * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.setAllowsFontSmoothing(false)
    ctx.setShouldSmoothFonts(false)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))

    var pos = CGPoint(x: originX, y: baselineY_CG)
    CTFontDrawGlyphs(font, &glyph, &pos, 1, ctx)

    // For colon in ClockDigits, center it vertically within the cap height!
    var minX = canvasW
    var maxX = -1
    var minY = canvasH
    var maxY = -1
    for y in 0..<canvasH {
        for x in 0..<canvasW {
            let a = buf[(y * canvasW + x) * 4 + 3]
            if a >= 40 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
    }

    if maxX < minX || maxY < minY {
        let advInt = max(3, Int(round(adv.width)) + tracking)
        return GlyphBitmap(scalar: scalar, ch: ch, width: 1, height: 1, xoffset: 0, yoffset: 0, xadvance: advInt, rgba: [0, 0, 0, 0])
    }

    let gw = maxX - minX + 1
    let gh = maxY - minY + 1
    var cropped = [UInt8](repeating: 0, count: gw * gh * 4)
    for y in 0..<gh {
        for x in 0..<gw {
            let srcIdx = ((minY + y) * canvasW + (minX + x)) * 4
            let a = buf[srcIdx + 3]
            let dstIdx = (y * gw + x) * 4
            // Keep crisp anti-aliasing (drop ultra-faint halo < 28 so 2-bit MIP doesn't thicken)
            let outA: UInt8 = a < 28 ? 0 : a
            cropped[dstIdx + 0] = outA > 0 ? 255 : 0
            cropped[dstIdx + 1] = outA > 0 ? 255 : 0
            cropped[dstIdx + 2] = outA > 0 ? 255 : 0
            cropped[dstIdx + 3] = outA
        }
    }

    // In scratch canvas, top of lineH is at y = 8
    var yoff = minY - 8
    if ch == ":" {
        // Visually center colon in cap height
        let capTop = baselineFromTop - capH
        yoff = capTop + (capH - gh) / 2
    }
    let xoff = max(0, minX - Int(round(originX)))
    let advInt = max(gw + xoff + 1, Int(round(adv.width)) + tracking)

    return GlyphBitmap(
        scalar: scalar,
        ch: ch,
        width: gw,
        height: gh,
        xoffset: xoff,
        yoffset: yoff,
        xadvance: advInt,
        rgba: cropped
    )
}

func buildFont(spec: FontSpec, outDir: URL) throws {
    let font = loadFont(size: spec.fontSize)
    let capH = Int(ceil(CTFontGetCapHeight(font)))
    let descH = Int(ceil(CTFontGetDescent(font)))
    let baselineFromTop = capH + spec.extraHeightTop
    let lineH = spec.lineHeightOverride ?? (baselineFromTop + max(0, descH - 1) + spec.extraHeightBottom)

    var glyphs: [GlyphBitmap] = []
    for ch in spec.chars {
        let g = renderGlyph(
            font: font,
            ch: ch,
            capH: capH,
            lineH: lineH,
            baselineFromTop: baselineFromTop,
            tracking: spec.tracking
        )
        glyphs.append(g)
    }

    // Pack glyphs in a horizontal strip (or multi-row if wide)
    let maxAtlasW = 512
    var curX = 1
    var curY = 1
    var rowH = 0
    var placements: [(GlyphBitmap, Int, Int)] = []
    for g in glyphs {
        if curX + g.width + 2 > maxAtlasW {
            curX = 1
            curY += rowH + 2
            rowH = 0
        }
        placements.append((g, curX, curY))
        curX += g.width + 2
        if g.height > rowH { rowH = g.height }
    }
    let atlasW = min(maxAtlasW, max(curX + 1, placements.map { $0.1 + $0.0.width + 1 }.max() ?? 16))
    let atlasH = curY + rowH + 2

    var atlas = [UInt8](repeating: 0, count: atlasW * atlasH * 4)
    for (g, px, py) in placements {
        for y in 0..<g.height {
            for x in 0..<g.width {
                let src = (y * g.width + x) * 4
                let dst = ((py + y) * atlasW + (px + x)) * 4
                atlas[dst + 0] = g.rgba[src + 0]
                atlas[dst + 1] = g.rgba[src + 1]
                atlas[dst + 2] = g.rgba[src + 2]
                atlas[dst + 3] = g.rgba[src + 3]
            }
        }
    }

    // Write PNG
    let cs = CGColorSpaceCreateDeviceRGB()
    let provider = CGDataProvider(data: Data(atlas) as CFData)!
    let cgImg = CGImage(
        width: atlasW,
        height: atlasH,
        bitsPerComponent: 8,
        bitsPerPixel: 32,
        bytesPerRow: atlasW * 4,
        space: cs,
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
        provider: provider,
        decode: nil,
        shouldInterpolate: false,
        intent: .defaultIntent
    )!

    let pngURL = outDir.appendingPathComponent("\(spec.name).png")
    let dest = CGImageDestinationCreateWithURL(pngURL as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, cgImg, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "gen_fonts", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed writing \(pngURL.path)"])
    }

    // Write BMFont .fnt
    var lines: [String] = []
    lines.append("info face=\"\(spec.name)\" size=\(lineH) bold=1 italic=0 charset=\"\" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0")
    lines.append("common lineHeight=\(lineH) base=\(baselineFromTop) scaleW=\(atlasW) scaleH=\(atlasH) pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4")
    lines.append("page id=0 file=\"\(spec.name).png\"")
    lines.append("chars count=\(placements.count)")
    for (g, px, py) in placements {
        lines.append("char id=\(g.scalar) x=\(px) y=\(py) width=\(g.width) height=\(g.height) xoffset=\(g.xoffset) yoffset=\(g.yoffset) xadvance=\(g.xadvance) page=0 chnl=15")
    }
    let fntURL = outDir.appendingPathComponent("\(spec.name).fnt")
    try (lines.joined(separator: "\n") + "\n").write(to: fntURL, atomically: true, encoding: .utf8)

    // Print diagnostics
    print("Generated \(spec.name): lineHeight=\(lineH) base=\(baselineFromTop) capH=\(capH) atlas=\(atlasW)x\(atlasH)")
    func sampleWidth(_ s: String) -> Int {
        var total = 0
        for c in s {
            if let g = glyphs.first(where: { $0.ch == c }) {
                total += g.xadvance
            }
        }
        return total
    }
    if spec.name == "ClockDigits" {
        print("  width('20:41')=\(sampleWidth("20:41")) width('00:00')=\(sampleWidth("00:00"))")
    } else if spec.name == "StepDigits" {
        print("  width('8552')=\(sampleWidth("8552")) width('12345')=\(sampleWidth("12345")) width('6.8')=\(sampleWidth("6.8"))")
    } else if spec.name == "SmallFont" {
        print("  width('WED, DEC 16')=\(sampleWidth("WED, DEC 16")) width('THU, DEC 17')=\(sampleWidth("THU, DEC 17")) width('66/100')=\(sampleWidth("66/100")) width('km')=\(sampleWidth("km")) width('mi')=\(sampleWidth("mi"))")
    }
}

let outDir = URL(fileURLWithPath: "/Users/arijeet.bhakat/personallab/hobby/garmin/tactical-arc/resources/fonts")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let specs = [
    FontSpec(
        name: "ClockDigits",
        fontSize: 80,
        chars: Array("0123456789:"),
        tracking: 1,
        padX: 1,
        extraHeightTop: 0,
        extraHeightBottom: 0,
        lineHeightOverride: 60
    ),
    FontSpec(
        name: "StepDigits",
        fontSize: 27,
        chars: Array("0123456789."),
        tracking: 1,
        padX: 1,
        extraHeightTop: 0,
        extraHeightBottom: 0,
        lineHeightOverride: 21
    ),
    FontSpec(
        name: "SmallFont",
        fontSize: 17,
        chars: Array(" 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz,./:-%"),
        tracking: 0,
        padX: 1,
        extraHeightTop: 1,
        extraHeightBottom: 1,
        lineHeightOverride: nil
    )
]

for s in specs {
    try buildFont(spec: s, outDir: outDir)
}
