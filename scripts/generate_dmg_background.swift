// [INPUT]: 依赖 Foundation、AppKit、CoreGraphics 与 ImageIO (144 DPI Retina PNG 输出)
// [OUTPUT]: 生成 640x372pt (@2x 1280x744px, 144DPI) 高级简洁 DMG 安装器背景图：纯灰画布、双瓷白承托方片、细引导箭头与单行安装提示
// [POS]: scripts 模块的 DMG 视觉资产生成器，由 package_dmg.sh 调用，布局与 create-dmg 图标坐标严格对齐
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// ============================================================================
// 画布与布局常量（逻辑点坐标，左上角原点，与 Finder 图标坐标完全一致）
// ============================================================================

let logicalWidth: CGFloat = 640
let logicalHeight: CGFloat = 372
let scale: CGFloat = 2
let pixelWidth = Int(logicalWidth * scale)
let pixelHeight = Int(logicalHeight * scale)

// 与 package_dmg.sh 中 create-dmg 参数保持一致：
//   --window-size 640 400（内容区 640x372）
//   --icon-size 96
//   --icon "ClickAgain.app" 170 150      （左：图标中心，实测 create-dmg 坐标为图标中心）
//   --app-drop-link 470 150              （右：Applications 别名图标中心）
let tileSide: CGFloat = 148
let tileRadius: CGFloat = 33
let tileCenters = [
    CGPoint(x: 170, y: 160),   // 左：应用图标承托方片（图标中心 170/150，下缘留白容纳 Finder 标签）
    CGPoint(x: 470, y: 160)    // 右：Applications 拖放目标方片
]

let arrowY: CGFloat = 150       // 与图标光学中心水平对齐
let arrowDotX: CGFloat = 258
let arrowLineStartX: CGFloat = 266
let arrowLineEndX: CGFloat = 377
let arrowTipX: CGFloat = 385

let captionY: CGFloat = 256
let captionText = "拖移至「应用程序」完成安装"

let outputPath: String = {
    if CommandLine.arguments.count > 1, !CommandLine.arguments[1].isEmpty {
        return CommandLine.arguments[1]
    }
    return "build/dmg-background.png"
}()

// ============================================================================
// 绘图辅助工具
// ============================================================================

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(
        colorSpace: CGColorSpaceCreateDeviceRGB(),
        components: [r / 255.0, g / 255.0, b / 255.0, a]
    )!
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// ============================================================================
// 离屏 2x Retina CGContext 渲染（翻转坐标系以便直接使用左上角坐标）
// ============================================================================

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: pixelWidth,
    height: pixelHeight,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("无法创建 CGContext")
}

// 缩放至 @2x 并翻转为左上角原点
ctx.translateBy(x: 0, y: CGFloat(pixelHeight))
ctx.scaleBy(x: scale, y: -scale)
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.setAllowsFontSmoothing(true)
ctx.setShouldSmoothFonts(true)

// 1. 纯灰画布（Apple 营销灰，克制无渐变、无光晕）
ctx.setFillColor(rgba(245, 245, 247, 1.0))
ctx.fill(CGRect(x: 0, y: 0, width: logicalWidth, height: logicalHeight))

// 2. 双承托瓷白方片（唯一结构元素：极轻投影、无描边，还原纸面质感）
for center in tileCenters {
    let tileRect = CGRect(
        x: center.x - tileSide / 2,
        y: center.y - tileSide / 2,
        width: tileSide,
        height: tileSide
    )
    let tilePath = roundedRectPath(tileRect, radius: tileRadius)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: rgba(15, 23, 42, 0.055))
    ctx.addPath(tilePath)
    ctx.setFillColor(rgba(255, 255, 255, 1.0))
    ctx.fillPath()
    ctx.restoreGState()
}

// 3. 细引导箭头：起点圆点 + 主线 + 右向箭头（单色中性灰，无徽章无渐变）
ctx.saveGState()
ctx.setStrokeColor(rgba(60, 60, 67, 0.30))
ctx.setFillColor(rgba(60, 60, 67, 0.30))
ctx.setLineWidth(1.5)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)

let dotRect = CGRect(x: arrowDotX - 2.25, y: arrowY - 2.25, width: 4.5, height: 4.5)
ctx.fillEllipse(in: dotRect)

ctx.move(to: CGPoint(x: arrowLineStartX, y: arrowY))
ctx.addLine(to: CGPoint(x: arrowLineEndX, y: arrowY))
ctx.move(to: CGPoint(x: arrowLineEndX - 7.5, y: arrowY - 5))
ctx.addLine(to: CGPoint(x: arrowTipX, y: arrowY))
ctx.addLine(to: CGPoint(x: arrowLineEndX - 7.5, y: arrowY + 5))
ctx.strokePath()
ctx.restoreGState()

// ============================================================================
// 单行安装提示（唯一文字，系统字体内建光学尺寸与字距）
// ============================================================================

let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx

let captionAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 12.5, weight: .regular),
    .foregroundColor: NSColor(
        calibratedRed: 60 / 255.0, green: 60 / 255.0, blue: 67 / 255.0, alpha: 0.55
    ),
    .kern: 0.2,
]
let captionStr = NSAttributedString(string: captionText, attributes: captionAttrs)
let captionSize = captionStr.size()
captionStr.draw(at: CGPoint(x: (logicalWidth - captionSize.width) / 2, y: captionY))

NSGraphicsContext.restoreGraphicsState()

// ============================================================================
// 写出带 144 DPI 元数据的 Retina PNG（确保 Finder 以 640x372pt 高清渲染）
// ============================================================================

guard let cgImage = ctx.makeImage() else {
    fatalError("无法导出 CGImage")
}

let outURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(
    at: outURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)

guard let destination = CGImageDestinationCreateWithURL(
    outURL as CFURL,
    UTType.png.identifier as CFString,
    1,
    nil
) else {
    fatalError("无法创建 PNG 目标文件")
}

let pngProperties: [CFString: Any] = [
    kCGImagePropertyDPIWidth: 144,
    kCGImagePropertyDPIHeight: 144,
]
CGImageDestinationAddImage(destination, cgImage, pngProperties as CFDictionary)
guard CGImageDestinationFinalize(destination) else {
    fatalError("写入 PNG 失败")
}

print("已生成高级简洁 DMG 背景图：\(outURL.path) (\(pixelWidth)x\(pixelHeight) @2x 144DPI)")
