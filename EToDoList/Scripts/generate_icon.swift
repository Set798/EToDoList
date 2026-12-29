import AppKit
import Foundation

guard let outputPath = CommandLine.arguments.last, !outputPath.isEmpty else {
    fatalError("Usage: swift generate_icon.swift <output.iconset>")
}
let outputDirectory = URL(fileURLWithPath: outputPath, isDirectory: true)
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

let iconFiles: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func renderIcon(pixels: Int) -> Data {
    let size = CGFloat(pixels)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        fatalError("Unable to create bitmap")
    }

    NSGraphicsContext.saveGraphicsState()
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
        fatalError("Unable to create graphics context")
    }
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    context.cgContext.clear(CGRect(x: 0, y: 0, width: size, height: size))

    let canvas = CGRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.085
    let iconRect = canvas.insetBy(dx: inset, dy: inset)
    let cornerRadius = iconRect.width * 0.225
    let backgroundPath = NSBezierPath(roundedRect: iconRect, xRadius: cornerRadius, yRadius: cornerRadius)

    // 柔和投影
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = size * 0.028
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.014)
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.20)
    shadow.set()
    color(0xF6F5F1).setFill()
    backgroundPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // 低饱和暖白背景
    let gradient = NSGradient(starting: color(0xFCFBF8), ending: color(0xE9E8E3))
    gradient?.draw(in: backgroundPath, angle: -90)

    color(0x000000, alpha: 0.06).setStroke()
    backgroundPath.lineWidth = max(size * 0.006, 0.5)
    backgroundPath.stroke()

    let width = iconRect.width
    let height = iconRect.height
    let circleX = iconRect.minX + width * 0.285
    let lineStartX = iconRect.minX + width * 0.445
    let lineEndX = iconRect.minX + width * 0.765
    let rowCenters = [
        iconRect.minY + height * 0.715,
        iconRect.minY + height * 0.5,
        iconRect.minY + height * 0.285,
    ]
    let radius = width * 0.075
    let accent = color(0x557A95)
    let ink = color(0x3E454E)

    // 三行清单：第一行已完成，其余两行待办
    for (index, centerY) in rowCenters.enumerated() {
        let circleRect = CGRect(x: circleX - radius, y: centerY - radius, width: radius * 2, height: radius * 2)
        let circlePath = NSBezierPath(ovalIn: circleRect)
        let isDone = index == 0

        if isDone {
            accent.setFill()
            circlePath.fill()

            let check = NSBezierPath()
            check.move(to: CGPoint(x: circleX - radius * 0.42, y: centerY + radius * 0.02))
            check.line(to: CGPoint(x: circleX - radius * 0.10, y: centerY - radius * 0.32))
            check.line(to: CGPoint(x: circleX + radius * 0.46, y: centerY + radius * 0.36))
            check.lineWidth = max(radius * 0.24, 1)
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            NSColor.white.setStroke()
            check.stroke()
        } else {
            ink.withAlphaComponent(0.38).setStroke()
            circlePath.lineWidth = max(width * 0.022, 0.8)
            circlePath.stroke()
        }

        let linePath = NSBezierPath()
        linePath.move(to: CGPoint(x: lineStartX, y: centerY))
        linePath.line(to: CGPoint(x: index == 2 ? lineEndX - width * 0.12 : lineEndX, y: centerY))
        linePath.lineWidth = max(width * 0.060, 1.5)
        linePath.lineCapStyle = .round
        ink.withAlphaComponent(isDone ? 0.88 : (index == 1 ? 0.62 : 0.42)).setStroke()
        linePath.stroke()
    }

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("Unable to encode PNG")
    }
    return png
}

for file in iconFiles {
    let data = renderIcon(pixels: file.pixels)
    try data.write(to: outputDirectory.appendingPathComponent(file.name))
}
