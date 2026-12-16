// [INPUT]: 依赖 AppKit (NSImage, NSFont)、CoreGraphics (CGContext, CGPath)、CoreText、Foundation 与 Core/StatusTrioModels
// [OUTPUT]: 提供 Status Trio 多样式菜单栏图标矢量渲染器 StatusTrioIconRenderer（2x 超采样与 Template 自适应）
// [POS]: Core 模块的菜单栏图标渲染子系统，几何与多样式设计致谢并改编自开源项目 lingyired/status-trio (Apache-2.0)
// [PROTOCOL]: Update this header on change, then check GEMINI.md
//
// Attribution:
// Status Trio — Copyright 2026 lingyired (https://github.com/lingyired/status-trio)
// Icon geometry, ring shapes (circle / roundedSquare / square), footer styles (dots / arc),
// and iPhone Duo combined status bar design adapted under the Apache License, Version 2.0.
// Modified for ClickAgain by QingTengStudio (2026).

import AppKit
import CoreGraphics
import CoreText
import Foundation

// ============================================================================
// 方形轮廓弧长采样器（源自 Status Trio SquarePerimeter，保证进度的视觉均匀性）
// ============================================================================

private struct RingSquarePerimeter: Sendable {
    enum Mode: Sendable {
        case roundedRectangle(cornerRadius: CGFloat)
        case sharp
    }

    let mode: Mode
    let points: [CGPoint]
    let distances: [CGFloat]
    let length: CGFloat

    init(mode: Mode, center: CGPoint, halfSide: CGFloat) {
        self.mode = mode
        let left = center.x - halfSide
        let right = center.x + halfSide
        let top = center.y - halfSide
        let bottom = center.y + halfSide

        var pts: [CGPoint] = []
        switch mode {
        case .roundedRectangle(let cornerRadius):
            let r = min(max(cornerRadius, 0), halfSide)
            let segs = 32
            pts.append(CGPoint(x: center.x, y: bottom))
            pts.append(CGPoint(x: left + r, y: bottom))
            for i in 1...segs {
                let angle = CGFloat.pi / 2 + CGFloat(i) / CGFloat(segs) * (.pi / 2)
                pts.append(CGPoint(x: left + r + r * cos(angle), y: bottom - r + r * sin(angle)))
            }
            pts.append(CGPoint(x: left, y: top + r))
            for i in 1...segs {
                let angle = CGFloat.pi + CGFloat(i) / CGFloat(segs) * (.pi / 2)
                pts.append(CGPoint(x: left + r + r * cos(angle), y: top + r + r * sin(angle)))
            }
            pts.append(CGPoint(x: right - r, y: top))
            for i in 1...segs {
                let angle = 1.5 * CGFloat.pi + CGFloat(i) / CGFloat(segs) * (.pi / 2)
                pts.append(CGPoint(x: right - r + r * cos(angle), y: top + r + r * sin(angle)))
            }
            pts.append(CGPoint(x: right, y: bottom - r))
            for i in 1...segs {
                let angle = CGFloat(i) / CGFloat(segs) * (.pi / 2)
                pts.append(CGPoint(x: right - r + r * cos(angle), y: bottom - r + r * sin(angle)))
            }
            pts.append(CGPoint(x: center.x, y: bottom))

        case .sharp:
            pts = [
                CGPoint(x: center.x, y: bottom),
                CGPoint(x: left, y: bottom),
                CGPoint(x: left, y: top),
                CGPoint(x: right, y: top),
                CGPoint(x: right, y: bottom),
                CGPoint(x: center.x, y: bottom),
            ]
        }

        var dists: [CGFloat] = [0]
        dists.reserveCapacity(pts.count)
        for i in 1..<pts.count {
            dists.append(dists[i - 1] + hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y))
        }
        self.points = pts
        self.distances = dists
        self.length = dists.last ?? 0
    }

    func point(atDistance distance: CGFloat) -> CGPoint {
        guard length > 0, points.count > 1 else { return .zero }
        var d = distance.truncatingRemainder(dividingBy: length)
        if d < 0 { d += length }

        var low = 0
        var high = distances.count - 1
        while low + 1 < high {
            let mid = (low + high) / 2
            if distances[mid] <= d { low = mid } else { high = mid }
        }
        let span = distances[high] - distances[low]
        let t = span > 0 ? (d - distances[low]) / span : 0
        return CGPoint(
            x: points[low].x + (points[high].x - points[low].x) * t,
            y: points[low].y + (points[high].y - points[low].y) * t
        )
    }

    func appendPath(from start: CGFloat, to end: CGFloat, into path: CGMutablePath) {
        guard end > start, length > 0 else { return }
        path.move(to: point(atDistance: start))
        switch mode {
        case .roundedRectangle:
            var d = start + 1.5
            while d < end {
                path.addLine(to: point(atDistance: d))
                d += 1.5
            }
        case .sharp:
            for (pt, dist) in zip(points, distances) where dist > start && dist < end {
                path.addLine(to: pt)
            }
        }
        path.addLine(to: point(atDistance: end))
    }
}

// ============================================================================
// Status Trio 多样式矢量渲染器（2x 超采样，Template 自适应深浅菜单栏）
// ============================================================================

enum StatusTrioIconRenderer {
    static let statusTrioRepositoryURL = URL(string: "https://github.com/lingyired/status-trio")!

    private static let canvasSize: CGFloat = 120
    private static let artworkCenterX: CGFloat = 59.5
    private static let batteryCenterY: CGFloat = 61.48715261785473
    private static let batteryCenter = CGPoint(x: artworkCenterX, y: batteryCenterY)
    private static let batteryRadius: CGFloat = 51.5
    private static let batteryStartAngle: CGFloat = 148.69008689281117 * .pi / 180
    private static let batterySweepAngle: CGFloat = 242.6198262143777 * .pi / 180
    private static let ringLineWidth: CGFloat = 10.0

    private static let roundedSquarePerimeter = RingSquarePerimeter(
        mode: .roundedRectangle(cornerRadius: 14),
        center: batteryCenter,
        halfSide: batteryRadius
    )
    private static let sharpSquarePerimeter = RingSquarePerimeter(
        mode: .sharp,
        center: batteryCenter,
        halfSide: batteryRadius
    )
    private static let squareBottomOpening: CGFloat = 80.0

    private static let wifiOuterCenter = CGPoint(x: artworkCenterX, y: 78.3)
    private static let wifiOuterRadius: CGFloat = 31.0
    private static let wifiOuterStart: CGFloat = 227.35 * .pi / 180
    private static let wifiOuterEnd: CGFloat = 312.65 * .pi / 180

    private static let wifiMiddleCenter = CGPoint(x: artworkCenterX, y: 78.89)
    private static let wifiMiddleRadius: CGFloat = 18.5
    private static let wifiMiddleStart: CGFloat = 227.5 * .pi / 180
    private static let wifiMiddleEnd: CGFloat = 312.5 * .pi / 180
    private static let wifiArcLineWidth: CGFloat = 7.8

    private static let circleVolumeDotCenters: [CGPoint] = [
        CGPoint(x: 33.0, y: 104.2),
        CGPoint(x: 50.5, y: 111.2),
        CGPoint(x: 68.5, y: 111.7),
        CGPoint(x: 86.0, y: 105.8),
    ]
    private static let volumeDotRadius: CGFloat = 6.0
    private static let volumeArcStartAngle: CGFloat = 121.82 * .pi / 180
    private static let volumeArcEndAngle: CGFloat = 59.12 * .pi / 180

    private static let inactiveTrackAlpha: CGFloat = 0.28

    /// 生成可直接用于菜单栏 `MenuBarExtra` 或设置页预览的高清 Template `NSImage`。
    static func renderTemplateImage(
        snapshot: StatusTrioSnapshot,
        options: StatusTrioIconOptions = .classicDuo,
        pointSize: CGFloat = 20,
        scale: CGFloat = 2
    ) -> NSImage {
        let safeSize = max(12, pointSize)
        let safeScale = max(1, scale)

        guard let cgImage = renderCGImage(
            snapshot: snapshot,
            options: options,
            pointSize: safeSize,
            scale: safeScale,
            supersample: 2
        ) else {
            let fallback = NSImage(systemSymbolName: "wifi", accessibilityDescription: "ClickAgain")
                ?? NSImage(size: NSSize(width: safeSize, height: safeSize))
            fallback.isTemplate = true
            return fallback
        }

        let image = NSImage(cgImage: cgImage, size: NSSize(width: safeSize, height: safeSize))
        image.isTemplate = true
        return image
    }

    static func renderCGImage(
        snapshot: StatusTrioSnapshot,
        options: StatusTrioIconOptions = .classicDuo,
        pointSize: CGFloat,
        scale: CGFloat,
        supersample: Int = 2
    ) -> CGImage? {
        let clampedSupersample = max(1, min(4, supersample))
        let workingScale = scale * CGFloat(clampedSupersample)
        let workingPixels = max(1, Int((pointSize * workingScale).rounded(.up)))

        guard let hiContext = makeContext(width: workingPixels, height: workingPixels) else {
            return nil
        }

        hiContext.scaleBy(x: workingScale, y: workingScale)
        draw(snapshot: snapshot, options: options, in: hiContext, pointSize: pointSize)

        guard let hiImage = hiContext.makeImage() else { return nil }
        guard clampedSupersample > 1 else { return hiImage }

        let finalPixels = max(1, Int((pointSize * scale).rounded(.up)))
        guard let finalContext = makeContext(width: finalPixels, height: finalPixels) else {
            return hiImage
        }
        finalContext.interpolationQuality = .high
        finalContext.draw(hiImage, in: CGRect(x: 0, y: 0, width: finalPixels, height: finalPixels))
        return finalContext.makeImage() ?? hiImage
    }

    // ========================================================================
    // 矢量绘制管线（y 轴向下，对齐 120×120 设计坐标系）
    // ========================================================================

    private static func draw(
        snapshot: StatusTrioSnapshot,
        options: StatusTrioIconOptions,
        in context: CGContext,
        pointSize: CGFloat
    ) {
        let activeColor = CGColor(gray: 0, alpha: 1.0)
        let inactiveColor = CGColor(gray: 0, alpha: inactiveTrackAlpha)

        context.saveGState()
        defer { context.restoreGState() }

        let unitScale = pointSize / canvasSize
        context.translateBy(x: 0, y: pointSize)
        context.scaleBy(x: unitScale, y: -unitScale)

        drawOuterRing(
            snapshot: snapshot,
            options: options,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
            in: context
        )

        drawCenterContent(
            snapshot: snapshot,
            content: options.centerContent,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
            in: context
        )

        drawFooter(
            snapshot: snapshot,
            shape: options.ringShape,
            style: options.footerStyle,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
            in: context
        )
    }

    // ------------------------------------------------------------------------
    // 1. 外环（支持圆形 / 圆角方形 / 直角方形，以及顶部充电闪电或电量数字缺口）
    // ------------------------------------------------------------------------

    private static func drawOuterRing(
        snapshot: StatusTrioSnapshot,
        options: StatusTrioIconOptions,
        activeColor: CGColor,
        inactiveColor: CGColor,
        in context: CGContext
    ) {
        let progress = snapshot.isBatteryPresent ? min(1.0, max(0.0, snapshot.batteryProgress)) : 1.0
        let showsBolt = options.topMarker == .chargingBolt && snapshot.isBatteryPresent && snapshot.isCharging
        let showsTopPercent = options.topMarker == .percentage && snapshot.isBatteryPresent
        let hasTopGap = showsBolt || showsTopPercent

        let topGapWidth: CGFloat = switch (options.ringShape, showsTopPercent) {
        case (.circle, true): 64.0
        case (.circle, false): 46.0
        case (_, true): 58.0
        case (_, false): 40.0
        }

        context.saveGState()
        context.setLineWidth(ringLineWidth)
        context.setLineCap(options.ringShape == .square ? .butt : .round)
        context.setLineJoin(options.ringShape == .square ? .miter : .round)
        context.setMiterLimit(10)

        context.setStrokeColor(inactiveColor)
        context.addPath(ringPath(shape: options.ringShape, from: 0, to: 1, hasTopGap: hasTopGap, topGapWidth: topGapWidth))
        context.strokePath()

        if progress > 0.001 {
            let drawProgress = hasTopGap
                ? splitFillProgress(forProgress: progress, shape: options.ringShape, topGapWidth: topGapWidth)
                : progress
            context.setStrokeColor(activeColor)
            context.addPath(ringPath(shape: options.ringShape, from: 0, to: drawProgress, hasTopGap: hasTopGap, topGapWidth: topGapWidth))
            context.strokePath()
        }
        context.restoreGState()

        if showsBolt {
            context.setFillColor(activeColor)
            context.addPath(chargingBoltPath(scale: 1.12))
            context.fillPath()
        } else if showsTopPercent {
            let label = "\(snapshot.batteryPercentage)"
            let topFontSize: CGFloat = label.count >= 3 ? 21.5 : 23.5
            let topY: CGFloat = options.ringShape == .circle ? 11.0 : 10.5
            drawCenteredText(
                label,
                at: CGPoint(x: artworkCenterX, y: topY),
                fontSize: topFontSize,
                color: activeColor,
                in: context
            )
        }
    }

    // ------------------------------------------------------------------------
    // 2. 中央槽位（Wi-Fi 信号 / 大号电量数字 / 实时输入法字符）
    // ------------------------------------------------------------------------

    private static func drawCenterContent(
        snapshot: StatusTrioSnapshot,
        content: TrioCenterContent,
        activeColor: CGColor,
        inactiveColor: CGColor,
        in context: CGContext
    ) {
        switch content {
        case .wifi:
            drawWiFiIndicator(
                state: snapshot.wifiState,
                activeColor: activeColor,
                inactiveColor: inactiveColor,
                in: context
            )

        case .batteryPercentage:
            let label = snapshot.isBatteryPresent ? "\(snapshot.batteryPercentage)" : "AC"
            let fontSize: CGFloat = label.count >= 3 ? 34 : 42
            drawCenteredText(
                label,
                at: CGPoint(x: artworkCenterX, y: batteryCenterY + 1.5),
                fontSize: fontSize,
                color: activeColor,
                in: context
            )

        case .inputSource:
            let label = snapshot.inputSourceBadge.isEmpty ? "A" : snapshot.inputSourceBadge
            let fontSize: CGFloat = label.count > 1 ? 34 : 44
            drawCenteredText(
                label,
                at: CGPoint(x: artworkCenterX, y: batteryCenterY + 1.0),
                fontSize: fontSize,
                color: activeColor,
                in: context
            )
        }
    }

    private static func drawWiFiIndicator(
        state: TrioWiFiState,
        activeColor: CGColor,
        inactiveColor: CGColor,
        in context: CGContext
    ) {
        let outerArc = arcPath(center: wifiOuterCenter, radius: wifiOuterRadius, start: wifiOuterStart, end: wifiOuterEnd)
        let middleArc = arcPath(center: wifiMiddleCenter, radius: wifiMiddleRadius, start: wifiMiddleStart, end: wifiMiddleEnd)
        let dotPath = wifiDotPath()

        context.saveGState()
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setLineWidth(wifiArcLineWidth)

        switch state {
        case .connected(let rawBars):
            let bars = min(3, max(0, rawBars))
            context.setStrokeColor(bars >= 3 ? activeColor : inactiveColor)
            context.addPath(outerArc)
            context.strokePath()

            context.setStrokeColor(bars >= 2 ? activeColor : inactiveColor)
            context.addPath(middleArc)
            context.strokePath()

            context.setFillColor(bars >= 1 ? activeColor : inactiveColor)
            context.addPath(dotPath)
            context.fillPath()

        case .disconnected:
            context.setStrokeColor(inactiveColor)
            context.addPath(outerArc)
            context.addPath(middleArc)
            context.strokePath()
            context.setFillColor(inactiveColor)
            context.addPath(dotPath)
            context.fillPath()

        case .off:
            context.setStrokeColor(inactiveColor)
            context.addPath(outerArc)
            context.addPath(middleArc)
            context.strokePath()
            context.setFillColor(inactiveColor)
            context.addPath(dotPath)
            context.fillPath()

            let slash = CGMutablePath()
            slash.move(to: CGPoint(x: 39, y: 46))
            slash.addLine(to: CGPoint(x: 81, y: 79))
            context.setLineWidth(6.5)
            context.setStrokeColor(activeColor)
            context.addPath(slash)
            context.strokePath()

        case .noInternet:
            context.setStrokeColor(inactiveColor)
            context.addPath(outerArc)
            context.addPath(middleArc)
            context.strokePath()
            context.setFillColor(inactiveColor)
            context.addPath(dotPath)
            context.fillPath()

            let stem = CGMutablePath()
            stem.move(to: CGPoint(x: artworkCenterX, y: 53.5))
            stem.addLine(to: CGPoint(x: artworkCenterX, y: 66.5))
            context.setLineWidth(6.0)
            context.setStrokeColor(activeColor)
            context.addPath(stem)
            context.strokePath()

            context.setFillColor(activeColor)
            context.fillEllipse(in: CGRect(x: artworkCenterX - 3.2, y: 72.5, width: 6.4, height: 6.4))
        }
        context.restoreGState()
    }

    // ------------------------------------------------------------------------
    // 3. 底部音量指示器（支持四点圆点/方形刻度 与 连续弧条/直条）
    // ------------------------------------------------------------------------

    private static func drawFooter(
        snapshot: StatusTrioSnapshot,
        shape: TrioRingShape,
        style: TrioFooterStyle,
        activeColor: CGColor,
        inactiveColor: CGColor,
        in context: CGContext
    ) {
        let bottomEdgeY = batteryCenterY + batteryRadius + ringLineWidth / 2

        switch style {
        case .dots:
            let activeCount = min(4, max(0, snapshot.volumeSteps))
            switch shape {
            case .circle:
                for (index, center) in circleVolumeDotCenters.enumerated() {
                    context.setFillColor(index < activeCount ? activeColor : inactiveColor)
                    context.fillEllipse(in: CGRect(
                        x: center.x - volumeDotRadius,
                        y: center.y - volumeDotRadius,
                        width: volumeDotRadius * 2,
                        height: volumeDotRadius * 2
                    ))
                }
            case .roundedSquare:
                let y = bottomEdgeY - volumeDotRadius
                for (index, base) in circleVolumeDotCenters.enumerated() {
                    context.setFillColor(index < activeCount ? activeColor : inactiveColor)
                    context.fillEllipse(in: CGRect(
                        x: base.x - volumeDotRadius,
                        y: y - volumeDotRadius,
                        width: volumeDotRadius * 2,
                        height: volumeDotRadius * 2
                    ))
                }
            case .square:
                let side = volumeDotRadius * 2
                let y = bottomEdgeY - side
                for (index, base) in circleVolumeDotCenters.enumerated() {
                    context.setFillColor(index < activeCount ? activeColor : inactiveColor)
                    context.fill(CGRect(x: base.x - side / 2, y: y, width: side, height: side))
                }
            }

        case .arc:
            let barStroke: CGFloat = 8.5
            let progress = snapshot.volumeSteps == 0 ? 0.0 : min(1.0, max(0.0, snapshot.volumeScalar))
            context.saveGState()
            context.setLineWidth(barStroke)
            context.setLineCap(shape == .square ? .butt : .round)

            switch shape {
            case .circle:
                let track = CGMutablePath()
                track.addArc(
                    center: batteryCenter,
                    radius: batteryRadius,
                    startAngle: volumeArcStartAngle,
                    endAngle: volumeArcEndAngle,
                    clockwise: true
                )
                context.setStrokeColor(inactiveColor)
                context.addPath(track)
                context.strokePath()

                if progress > 0.001 {
                    let sweep = volumeArcStartAngle - volumeArcEndAngle
                    let endAngle = volumeArcStartAngle - sweep * CGFloat(progress)
                    let fill = CGMutablePath()
                    fill.addArc(
                        center: batteryCenter,
                        radius: batteryRadius,
                        startAngle: volumeArcStartAngle,
                        endAngle: endAngle,
                        clockwise: true
                    )
                    context.setStrokeColor(activeColor)
                    context.addPath(fill)
                    context.strokePath()
                }

            case .roundedSquare, .square:
                let leftX = batteryCenter.x + batteryRadius * cos(volumeArcStartAngle)
                let rightX = batteryCenter.x + batteryRadius * cos(volumeArcEndAngle)
                let midY = bottomEdgeY - barStroke / 2

                let track = CGMutablePath()
                track.move(to: CGPoint(x: leftX, y: midY))
                track.addLine(to: CGPoint(x: rightX, y: midY))
                context.setStrokeColor(inactiveColor)
                context.addPath(track)
                context.strokePath()

                if progress > 0.001 {
                    let fill = CGMutablePath()
                    fill.move(to: CGPoint(x: leftX, y: midY))
                    fill.addLine(to: CGPoint(x: leftX + (rightX - leftX) * CGFloat(progress), y: midY))
                    context.setStrokeColor(activeColor)
                    context.addPath(fill)
                    context.strokePath()
                }
            }
            context.restoreGState()
        }
    }

    // ========================================================================
    // CoreText 居中文字与几何路径辅助
    // ========================================================================

    private static func drawCenteredText(
        _ text: String,
        at center: CGPoint,
        fontSize: CGFloat,
        color: CGColor,
        in context: CGContext
    ) {
        let baseFont = NSFont.systemFont(ofSize: fontSize, weight: .bold)
        let roundedDescriptor = baseFont.fontDescriptor.withDesign(.rounded) ?? baseFont.fontDescriptor
        let font = NSFont(descriptor: roundedDescriptor, size: fontSize) ?? baseFont

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(cgColor: color) ?? NSColor.black,
        ]
        let attrString = NSAttributedString(string: text, attributes: attributes)
        let line = CTLineCreateWithAttributedString(attrString)
        let bounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])

        context.saveGState()
        context.setFillColor(color)
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(
            x: center.x - bounds.midX,
            y: center.y + bounds.midY
        )
        CTLineDraw(line, context)
        context.restoreGState()
    }

    private static func ringVisibleLength(shape: TrioRingShape) -> CGFloat {
        switch shape {
        case .circle:
            batteryRadius * batterySweepAngle
        case .roundedSquare:
            max(1, roundedSquarePerimeter.length - squareBottomOpening)
        case .square:
            max(1, sharpSquarePerimeter.length - squareBottomOpening)
        }
    }

    private static func splitFillProgress(forProgress progress: Double, shape: TrioRingShape, topGapWidth: CGFloat) -> Double {
        let gapFraction = Double(topGapWidth / ringVisibleLength(shape: shape))
        let visibleLength = max(0.01, 1.0 - gapFraction)
        let visibleCoord = min(visibleLength, progress * visibleLength)
        let halfVisible = visibleLength / 2.0
        return visibleCoord <= halfVisible ? visibleCoord : (visibleCoord + gapFraction)
    }

    private static func ringPath(
        shape: TrioRingShape,
        from start: Double,
        to end: Double,
        hasTopGap: Bool,
        topGapWidth: CGFloat
    ) -> CGPath {
        let clampedStart = min(1.0, max(0.0, start))
        let clampedEnd = min(1.0, max(0.0, end))
        guard clampedEnd > clampedStart else { return CGMutablePath() }

        let gapFraction = hasTopGap ? Double(topGapWidth / ringVisibleLength(shape: shape)) : 0
        let gapStart = (1.0 - gapFraction) / 2.0
        let gapEnd = gapStart + gapFraction

        switch shape {
        case .circle:
            let path = CGMutablePath()
            if !hasTopGap {
                path.addPath(arcPath(
                    center: batteryCenter,
                    radius: batteryRadius,
                    start: batteryStartAngle + batterySweepAngle * CGFloat(clampedStart),
                    end: batteryStartAngle + batterySweepAngle * CGFloat(clampedEnd)
                ))
                return path
            }
            let firstEnd = min(clampedEnd, gapStart)
            if firstEnd > clampedStart {
                path.addPath(arcPath(
                    center: batteryCenter,
                    radius: batteryRadius,
                    start: batteryStartAngle + batterySweepAngle * CGFloat(clampedStart),
                    end: batteryStartAngle + batterySweepAngle * CGFloat(firstEnd)
                ))
            }
            let secondStart = max(clampedStart, gapEnd)
            if clampedEnd > secondStart {
                path.addPath(arcPath(
                    center: batteryCenter,
                    radius: batteryRadius,
                    start: batteryStartAngle + batterySweepAngle * CGFloat(secondStart),
                    end: batteryStartAngle + batterySweepAngle * CGFloat(clampedEnd)
                ))
            }
            return path

        case .roundedSquare, .square:
            let perimeter = (shape == .roundedSquare) ? roundedSquarePerimeter : sharpSquarePerimeter
            let startOffset = squareBottomOpening / 2
            let visible = ringVisibleLength(shape: shape)
            func dist(_ progress: Double) -> CGFloat {
                startOffset + visible * CGFloat(progress)
            }

            let path = CGMutablePath()
            if !hasTopGap {
                perimeter.appendPath(from: dist(clampedStart), to: dist(clampedEnd), into: path)
                return path
            }
            let firstEnd = min(clampedEnd, gapStart)
            if firstEnd > clampedStart {
                perimeter.appendPath(from: dist(clampedStart), to: dist(firstEnd), into: path)
            }
            let secondStart = max(clampedStart, gapEnd)
            if clampedEnd > secondStart {
                perimeter.appendPath(from: dist(secondStart), to: dist(clampedEnd), into: path)
            }
            return path
        }
    }

    private static func arcPath(center: CGPoint, radius: CGFloat, start: CGFloat, end: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
        return path
    }

    private static func wifiDotPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: artworkCenterX, y: 69.9))
        path.addCurve(to: CGPoint(x: 66.5, y: 73.0), control1: CGPoint(x: 61.0, y: 69.9), control2: CGPoint(x: 65.2, y: 70.8))
        path.addCurve(to: CGPoint(x: 66.5, y: 75.0), control1: CGPoint(x: 66.7, y: 73.8), control2: CGPoint(x: 66.7, y: 74.3))
        path.addCurve(to: CGPoint(x: artworkCenterX, y: 80.95), control1: CGPoint(x: 63.8, y: 78.8), control2: CGPoint(x: 61.15, y: 80.95))
        path.addCurve(to: CGPoint(x: 52.5, y: 75.0), control1: CGPoint(x: 57.85, y: 80.95), control2: CGPoint(x: 55.2, y: 78.8))
        path.addCurve(to: CGPoint(x: 52.5, y: 73.0), control1: CGPoint(x: 52.3, y: 74.3), control2: CGPoint(x: 52.3, y: 73.8))
        path.addCurve(to: CGPoint(x: artworkCenterX, y: 69.9), control1: CGPoint(x: 53.8, y: 70.8), control2: CGPoint(x: 58.0, y: 69.9))
        path.closeSubpath()
        return path
    }

    private static func chargingBoltPath(scale: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 62.1, y: 2.2))
        path.addQuadCurve(to: CGPoint(x: 62.6, y: 3.3), control: CGPoint(x: 62.8, y: 2.5))
        path.addLine(to: CGPoint(x: 61.2, y: 7.8))
        path.addLine(to: CGPoint(x: 65.9, y: 7.8))
        path.addQuadCurve(to: CGPoint(x: 67.3, y: 8.6), control: CGPoint(x: 66.9, y: 7.8))
        path.addQuadCurve(to: CGPoint(x: 67.0, y: 10.0), control: CGPoint(x: 67.6, y: 9.3))
        path.addLine(to: CGPoint(x: 57.0, y: 21.3))
        path.addQuadCurve(to: CGPoint(x: 55.6, y: 21.6), control: CGPoint(x: 56.4, y: 22.0))
        path.addQuadCurve(to: CGPoint(x: 55.3, y: 20.5), control: CGPoint(x: 55.0, y: 21.3))
        path.addLine(to: CGPoint(x: 57.4, y: 14.1))
        path.addLine(to: CGPoint(x: 52.9, y: 14.1))
        path.addQuadCurve(to: CGPoint(x: 51.6, y: 13.3), control: CGPoint(x: 52.0, y: 14.1))
        path.addQuadCurve(to: CGPoint(x: 51.9, y: 12.0), control: CGPoint(x: 51.3, y: 12.6))
        path.addLine(to: CGPoint(x: 61.1, y: 2.7))
        path.addQuadCurve(to: CGPoint(x: 62.1, y: 2.2), control: CGPoint(x: 61.6, y: 2.1))
        path.closeSubpath()

        guard scale != 1 else { return path }
        let pivot = CGPoint(x: artworkCenterX, y: 2.1)
        var transform = CGAffineTransform(
            a: scale,
            b: 0,
            c: 0,
            d: scale,
            tx: pivot.x * (1 - scale),
            ty: pivot.y * (1 - scale)
        )
        return path.copy(using: &transform) ?? path
    }

    private static func makeContext(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }
}
