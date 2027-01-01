import AppKit
import SwiftUI

private extension FishCategory {
    var waterTint: Color {
        switch self {
        case .command: Color(red: 0.52, green: 0.98, blue: 0.86)
        case .reminder: Color(red: 1, green: 0.78, blue: 0.51)
        case .task: Color(red: 0.62, green: 0.83, blue: 1)
        case .idea: Color(red: 0.91, green: 0.76, blue: 1)
        }
    }
}

private struct AnimalOutline: Shape {
    let category: FishCategory
    let right: Bool

    func path(in rect: CGRect) -> Path {
        if category != .command {
            let art = AnimalContours.badge(for: category)
            let layout = AnimalLayout(category: category)
            if layout.isCompact {
                let sx = rect.width / layout.size.width
                let sy = rect.height / layout.size.height
                return Path(art).applying(CGAffineTransform(a: sx, b: 0, c: 0, d: -sy,
                    tx: rect.midX - SwimMap.fishSize.width / 2 * sx,
                    ty: rect.midY + SwimMap.fishSize.height / 2 * sy))
            }
            return Path(art).applying(CGAffineTransform(a: rect.width / 172, b: 0, c: 0, d: -rect.height / 38,
                                                       tx: rect.minX, ty: rect.maxY - rect.height * 5 / 38))
        }
        let w = rect.width, h = rect.height
        var shape = Path()
        shape.move(to: CGPoint(x: 0, y: 1))
        shape.addLine(to: CGPoint(x: 19, y: h * 0.24))
        shape.addQuadCurve(to: CGPoint(x: 44, y: 0), control: CGPoint(x: 27, y: 0))
        shape.addLine(to: CGPoint(x: w - 27, y: 0))
        shape.addQuadCurve(to: CGPoint(x: w, y: h / 2), control: CGPoint(x: w - 8, y: 0))
        shape.addQuadCurve(to: CGPoint(x: w - 27, y: h), control: CGPoint(x: w - 8, y: h))
        shape.addLine(to: CGPoint(x: 44, y: h))
        shape.addQuadCurve(to: CGPoint(x: 19, y: h * 0.76), control: CGPoint(x: 27, y: h))
        shape.addLine(to: CGPoint(x: 0, y: h - 1))
        shape.addLine(to: CGPoint(x: 4, y: h / 2))
        shape.closeSubpath()
        return shape.applying(CGAffineTransform(a: right ? 1 : -1, b: 0, c: 0, d: 1,
                                                tx: right ? rect.minX : rect.maxX, ty: rect.minY))
    }
}

private struct AnimalTitle: View {
    let text: String
    let layout: AnimalLayout
    let color: Color

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: layout.isCompact ? 9.5 : 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .lineLimit(layout.lineLimit)
            .truncationMode(.tail)
            .fixedSize(horizontal: false, vertical: layout.isCompact)
            .frame(width: layout.titleSize.width, height: layout.titleSize.height)
    }
}

// Stationary artwork for the accessible fishing buttons.
struct FishBadge: View {
    let fish: Fish
    let right: Bool
    var selected = false

    var body: some View {
        let tint = fish.category.waterTint
        let layout = AnimalLayout(category: fish.category)
        let outline = AnimalOutline(category: fish.category, right: right)
        Group {
            if layout.isCompact {
                AnimalTitle(text: fish.title, layout: layout, color: selected ? .white : tint)
                    .offset(y: -layout.titleOffset)
            } else {
                HStack(spacing: 3) {
                    if fish.category == .command { Text(verbatim: right ? "><(" : "<°").fixedSize() }
                    Text(verbatim: fish.title).lineLimit(1).truncationMode(.tail)
                    if fish.category == .command { Text(verbatim: right ? "°>" : ")><").fixedSize() }
                }
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(selected ? Color.white : tint)
                .padding(.horizontal, 9)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .background(tint.opacity(selected ? 0.18 : 0.04), in: outline)
        .background(Color(red: 0.02, green: 0.105, blue: 0.15).opacity(0.93), in: outline)
        .overlay(outline.stroke(tint.opacity(selected ? 1 : 0.40),
                                              style: StrokeStyle(lineWidth: selected ? 2 : 1, lineJoin: .round)))
        .contentShape(Rectangle())
    }
}

private struct ReefGarden: View {
    var body: some View {
        Text(verbatim: #"""
             o    .   °       o
          \|/    o     \|/   ___
           |   \ | /    |  _/   \_
        ___|____\|/_____|_/_______\_
        """#)
        .font(.system(size: 9, weight: .bold, design: .monospaced))
        .foregroundStyle(Color(red: 0.55, green: 0.98, blue: 0.86))
        .frame(width: SwimMap.ornamentSize.width, height: SwimMap.ornamentSize.height)
        .background(Color(red: 0.04, green: 0.14, blue: 0.18).opacity(0.75),
                    in: RoundedRectangle(cornerRadius: 12))
    }
}

private enum AnimalContours {
    static func body(for category: FishCategory) -> CGPath {
        let path = CGMutablePath()
        switch category {
        case .task:
            path.addRoundedRect(in: CGRect(x: 43, y: -3, width: 86, height: 38), cornerWidth: 16, cornerHeight: 11)
        case .reminder:
            path.move(to: CGPoint(x: 45, y: 18))
            path.addQuadCurve(to: CGPoint(x: 66, y: 36), control: CGPoint(x: 45, y: 35))
            path.addLine(to: CGPoint(x: 106, y: 36))
            path.addQuadCurve(to: CGPoint(x: 127, y: 18), control: CGPoint(x: 127, y: 35))
            path.addQuadCurve(to: CGPoint(x: 111, y: 0), control: CGPoint(x: 126, y: 0))
            path.addLine(to: CGPoint(x: 61, y: 0))
            path.addQuadCurve(to: CGPoint(x: 45, y: 18), control: CGPoint(x: 46, y: 0))
            path.closeSubpath()
        case .idea:
            path.move(to: CGPoint(x: 17, y: 14))
            path.addQuadCurve(to: CGPoint(x: 63, y: 24), control: CGPoint(x: 45, y: 23))
            path.addQuadCurve(to: CGPoint(x: 158, y: 21), control: CGPoint(x: 121, y: 27))
            path.addQuadCurve(to: CGPoint(x: 158, y: 9), control: CGPoint(x: 171, y: 15))
            path.addQuadCurve(to: CGPoint(x: 58, y: 5), control: CGPoint(x: 111, y: 1))
            path.addQuadCurve(to: CGPoint(x: 17, y: 14), control: CGPoint(x: 32, y: 7))
            path.closeSubpath()
        case .command:
            break
        }
        return path
    }

    static func badge(for category: FishCategory) -> CGPath {
        let path = CGMutablePath()
        path.addPath(body(for: category))
        switch category {
        case .task:
            for x in [30.0, 126.0] {
                path.addEllipse(in: CGRect(x: x, y: 12, width: 16, height: 13))
            }
            for x in [42.0, 52.0, 112.0, 122.0] {
                path.addRoundedRect(in: CGRect(x: x, y: -5, width: 8, height: 10), cornerWidth: 4, cornerHeight: 4)
            }
        case .reminder:
            for x in [60.0, 72.0, 84.0, 96.0, 108.0] {
                path.move(to: CGPoint(x: x, y: 0))
                path.addQuadCurve(to: CGPoint(x: x + 9, y: -4), control: CGPoint(x: x + 4, y: -9))
            }
        case .idea:
            let wings = CGMutablePath()
            wings.move(to: CGPoint(x: 5, y: 14))
            wings.addQuadCurve(to: CGPoint(x: 58, y: 32), control: CGPoint(x: 46, y: 18))
            wings.addQuadCurve(to: CGPoint(x: 150, y: 14), control: CGPoint(x: 98, y: 28))
            wings.addQuadCurve(to: CGPoint(x: 61, y: -4), control: CGPoint(x: 105, y: 4))
            wings.addQuadCurve(to: CGPoint(x: 5, y: 14), control: CGPoint(x: 36, y: 8))
            wings.closeSubpath()
            path.addPath(wings)
        case .command: break
        }
        return path
    }
}

@MainActor
private final class ProjectedTitleLayer: CALayer {
    private let full = CALayer()
    private let strips = (0..<6).map { _ in CALayer() }
    private var previous: TitleProjection?

    init(image: CGImage?, scale: CGFloat) {
        super.init()
        for layer in [full] + strips {
            layer.anchorPoint = CGPoint(x: 0, y: 0.5)
            layer.contents = image
            layer.contentsScale = scale
            addSublayer(layer)
        }
    }

    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError("Use init(image:scale:)") }

    func project(_ projection: TitleProjection) {
        guard previous != projection else { return }
        previous = projection
        let count = projection.sliceCount
        full.isHidden = count != 1
        for strip in strips { strip.isHidden = count == 1 }
        for (index, layer) in (count == 1 ? [full] : strips).enumerated() {
            let (source, transform) = projection.slice(index)
            layer.bounds = CGRect(origin: .zero, size: source.size)
            layer.position = CGPoint(x: source.minX, y: 0).applying(transform)
            layer.contentsRect = CGRect(x: Double(index) / Double(count), y: 0, width: 1 / Double(count), height: 1)
            layer.setAffineTransform(CGAffineTransform(a: transform.a, b: transform.b, c: 0, d: 1, tx: 0, ty: 0))
        }
    }
}

@MainActor
private final class SwimmingSprite {
    let root = CALayer()
    let titleImage: CGImage?
    private let body = CALayer()
    private let tail = CAShapeLayer()
    private let fin = CAShapeLayer()
    private let hull = CAShapeLayer()
    private let eye = CAShapeLayer()
    private let profile = CAShapeLayer()
    private let title: ProjectedTitleLayer
    private let category: FishCategory
    private var limbs: [(layer: CAShapeLayer, side: Double, phase: Double)] = []
    private var lastBend = Double.nan

    init(category: FishCategory, tint: NSColor, title: CGImage?, scale: CGFloat) {
        self.category = category
        titleImage = title
        self.title = ProjectedTitleLayer(image: title, scale: scale)
        let bounds = CGRect(origin: .zero, size: SwimMap.fishSize)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        root.bounds = bounds
        body.bounds = bounds
        body.position = center
        root.addSublayer(body)

        if category != .command {
            buildAnimal(tint: tint)
            self.title.position = CGPoint(x: center.x, y: center.y + AnimalLayout(category: category).titleOffset)
            root.addSublayer(self.title)
            return
        }

        let tailPath = CGMutablePath()
        tailPath.move(to: CGPoint(x: 27, y: 12))
        tailPath.addQuadCurve(to: CGPoint(x: 2, y: 22), control: CGPoint(x: 17, y: 14))
        tailPath.addQuadCurve(to: CGPoint(x: 7, y: 10), control: CGPoint(x: 2, y: 16))
        tailPath.addQuadCurve(to: CGPoint(x: 2, y: -2), control: CGPoint(x: 2, y: 4))
        tailPath.addQuadCurve(to: CGPoint(x: 27, y: 8), control: CGPoint(x: 18, y: 6))
        tailPath.closeSubpath()
        tail.path = tailPath
        tail.fillColor = tint.withAlphaComponent(0.74).cgColor
        tail.bounds = CGRect(x: 0, y: -2, width: 29, height: 24)
        tail.anchorPoint = CGPoint(x: 27.0 / 29, y: 0.5)
        tail.position = CGPoint(x: 29, y: 15)
        body.addSublayer(tail)

        hull.fillColor = WaterView.fishBodyColor.cgColor
        hull.strokeColor = tint.withAlphaComponent(0.63).cgColor
        hull.lineWidth = 1
        body.addSublayer(hull)

        let finPath = CGMutablePath()
        finPath.move(to: CGPoint(x: 20, y: 9))
        finPath.addQuadCurve(to: CGPoint(x: 1, y: 0), control: CGPoint(x: 9, y: -2))
        finPath.addQuadCurve(to: CGPoint(x: 12, y: 9), control: CGPoint(x: 7, y: 9))
        finPath.closeSubpath()
        fin.path = finPath
        fin.fillColor = tint.withAlphaComponent(0.75).cgColor
        fin.bounds = CGRect(x: 0, y: -1, width: 21, height: 10)
        fin.anchorPoint = CGPoint(x: 20.0 / 21, y: 1)
        fin.position = CGPoint(x: 128, y: 8)
        body.addSublayer(fin)

        eye.path = CGPath(ellipseIn: CGRect(x: -2.25, y: -2.25, width: 4.5, height: 4.5), transform: nil)
        eye.fillColor = tint.cgColor
        body.addSublayer(eye)

        profile.path = CGPath(ellipseIn: CGRect(x: 64, y: 2, width: 44, height: 26), transform: nil)
        profile.fillColor = WaterView.fishBodyColor.cgColor
        profile.strokeColor = tint.withAlphaComponent(0.63).cgColor
        profile.lineWidth = 1
        root.insertSublayer(profile, below: body)
        self.title.position = center
        root.addSublayer(self.title)
    }

    private func buildAnimal(tint: NSColor) {
        func drawLimb(_ path: CGPath, at point: CGPoint, side: Double, phase: Double,
                      fill: Bool = false, width: CGFloat = 2.5) {
            let limb = CAShapeLayer()
            limb.path = path
            limb.position = point
            limb.fillColor = fill ? tint.withAlphaComponent(0.70).cgColor : nil
            limb.strokeColor = tint.withAlphaComponent(0.80).cgColor
            limb.lineWidth = width
            limb.lineJoin = .round
            limb.lineCap = .round
            body.addSublayer(limb)
            limbs.append((limb, side, phase))
        }
        switch category {
        case .task:
            for side in [-1.0, 1.0] {
                for i in 0..<3 {
                    let path = CGMutablePath()
                    path.move(to: .zero)
                    path.addLine(to: CGPoint(x: side * (12 + Double(i) * 3), y: -4 - Double(i)))
                    path.addLine(to: CGPoint(x: side * (19 + Double(i) * 3), y: -7 - Double(i)))
                    drawLimb(path, at: CGPoint(x: 86 + side * (32 - Double(i) * 5), y: 5),
                             side: side, phase: Double(i) * .pi / 1.5)
                }
                let claw = CGMutablePath()
                claw.move(to: .zero)
                claw.addQuadCurve(to: CGPoint(x: side * 23, y: 10), control: CGPoint(x: side * 10, y: 19))
                claw.addLine(to: CGPoint(x: side * 15, y: 8))
                claw.addLine(to: CGPoint(x: side * 20, y: 3))
                claw.addQuadCurve(to: .zero, control: CGPoint(x: side * 13, y: -4))
                claw.closeSubpath()
                drawLimb(claw, at: CGPoint(x: 86 + side * 32, y: 14), side: side, phase: .pi / 2, fill: true, width: 1)
            }
        case .reminder:
            for i in 0..<8 {
                let s = Double(i)
                let side = i < 4 ? -1.0 : 1.0
                let arm = CGMutablePath()
                arm.move(to: .zero)
                let curl = Double(i % 4)
                arm.addCurve(to: CGPoint(x: side * (11 - curl), y: -10),
                             control1: CGPoint(x: side * 2, y: -16),
                             control2: CGPoint(x: side * 12, y: -7 - curl))
                drawLimb(arm, at: CGPoint(x: 50 + s * 10.3, y: 4), side: side, phase: 0.48 * s,
                         width: i.isMultiple(of: 2) ? 3.3 : 2.5)
            }
        case .idea:
            for side in [-1.0, 1.0] {
                let wing = CGMutablePath()
                wing.move(to: CGPoint(x: 64, y: 0))
                wing.addQuadCurve(to: CGPoint(x: -28, y: side * 20), control: CGPoint(x: 21, y: side * 9))
                wing.addCurve(to: CGPoint(x: -63, y: 0), control1: CGPoint(x: -34, y: side * 15),
                              control2: CGPoint(x: -47, y: side * 5))
                wing.closeSubpath()
                drawLimb(wing, at: CGPoint(x: 86, y: 15), side: side, phase: side * 0.22, fill: true, width: 1)
            }
            let whip = CGMutablePath()
            whip.move(to: .zero)
            whip.addCurve(to: CGPoint(x: -23, y: -2), control1: CGPoint(x: -8, y: 1), control2: CGPoint(x: -16, y: 7))
            drawLimb(whip, at: CGPoint(x: 25, y: 14), side: 0, phase: .pi / 2, width: 1.6)
            profile.path = CGPath(ellipseIn: CGRect(x: 63, y: 4, width: 46, height: 22), transform: nil)
            profile.fillColor = WaterView.fishBodyColor.cgColor
            profile.strokeColor = tint.withAlphaComponent(0.70).cgColor
            root.insertSublayer(profile, below: body)
        case .command: break
        }

        hull.path = AnimalContours.body(for: category)
        hull.fillColor = WaterView.fishBodyColor.cgColor
        hull.strokeColor = tint.withAlphaComponent(0.72).cgColor
        hull.lineWidth = 1
        body.addSublayer(hull)
        let eyes = CGMutablePath()
        for x in (category == .idea ? [150.0, 155.0] : [52.0, 116.0]) {
            eyes.addEllipse(in: CGRect(x: x, y: category == .idea ? 18 : 25, width: 3, height: 3))
        }
        eye.path = eyes
        eye.fillColor = tint.cgColor
        body.addSublayer(eye)
    }

    private func bendBody(_ bend: Double) {
        guard lastBend != bend else { return }
        lastBend = bend
        func point(_ x: Double, _ y: Double) -> CGPoint {
            let u = min(1, abs(x - 86) / 56)
            return CGPoint(x: x, y: y + bend * u * u)
        }
        let path = CGMutablePath()
        path.move(to: point(24, 15))
        path.addCurve(to: point(62, 28), control1: point(34, 23), control2: point(48, 28))
        path.addQuadCurve(to: point(144, 28), control: point(103, 28))
        path.addQuadCurve(to: point(170, 15), control: point(161, 28))
        path.addQuadCurve(to: point(144, 2), control: point(161, 2))
        path.addQuadCurve(to: point(62, 2), control: point(103, 2))
        path.addCurve(to: point(24, 15), control1: point(48, 2), control2: point(34, 7))
        path.closeSubpath()
        hull.path = path
        tail.position = point(29, 15)
        fin.position = point(128, 8)
        eye.position = point(158, 15)
    }

    func update(_ pose: FishPose, in screen: CGRect) {
        root.position = CGPoint(x: pose.center.x - screen.minX, y: pose.center.y - screen.minY)
        root.opacity = Float(pose.opacity)
        root.setAffineTransform(CGAffineTransform(scaleX: pose.scale, y: pose.scale))
        let projection = pose.titleProjection
        title.project(projection)
        if category != .command {
            animateLimbs(pose)
            return
        }
        let side = pose.side
        let sideVisibility = min(1, abs(side) / 0.27)
        profile.opacity = Float(1 - sideVisibility)
        body.opacity = Float(sideVisibility)
        body.setAffineTransform(CGAffineTransform(a: side, b: side * pose.pitch, c: 0, d: 1, tx: 0, ty: 0))
        bendBody(projection.bend)
        tail.setAffineTransform(CGAffineTransform(rotationAngle: 0.20 * pose.tailStroke)
            .scaledBy(x: 0.86 + 0.14 * pose.tailStroke, y: 1))
        fin.setAffineTransform(CGAffineTransform(rotationAngle: 0.24 * pose.finStroke))
    }

    private func animateLimbs(_ pose: FishPose) {
        let direction = category == .idea ? pose.side : 1
        if category == .idea {
            let sideVisibility = min(1, abs(direction) / 0.27)
            profile.opacity = Float(1 - sideVisibility)
            body.opacity = Float(sideVisibility)
        }
        body.setAffineTransform(CGAffineTransform(a: direction, b: direction * pose.pitch, c: 0, d: 1, tx: 0, ty: 0))
        for (limb, side, phase) in limbs {
            let stroke = pose.tailStroke * cos(phase) + pose.finStroke * sin(phase)
            switch category {
            case .task:
                limb.setAffineTransform(CGAffineTransform(rotationAngle: side * 0.25 * stroke))
            case .reminder:
                limb.setAffineTransform(CGAffineTransform(rotationAngle: side * 0.20 * stroke)
                    .scaledBy(x: 1, y: 0.76 + 0.21 * stroke))
            case .idea:
                limb.setAffineTransform(CGAffineTransform(rotationAngle: side == 0 ? 0.23 * stroke : 0)
                    .scaledBy(x: 1, y: 0.82 + 0.18 * stroke))
            case .command: break
            }
        }
    }
}

@MainActor
final class WaterView: NSView {
    static let fishBodyColor = NSColor(srgbRed: 0.025, green: 0.11, blue: 0.15, alpha: 1)
    private var sprites: [Fish.ID: SwimmingSprite] = [:]
    private var visible: Set<Fish.ID> = []
    private var scale: CGFloat = 1
    var visibleSpriteCount: Int { visible.count }
    var hasArtwork: Bool { layer?.sublayers?.isEmpty == false }

    func center(of id: Fish.ID) -> CGPoint? {
        visible.contains(id) ? sprites[id]?.root.position : nil
    }

    func titleImage(of id: Fish.ID) -> CGImage? { sprites[id]?.titleImage }
    init(size: CGSize) {
        super.init(frame: CGRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.isOpaque = false
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { fatalError("Use init(size:)") }

    private func render<V: View>(_ view: V) -> CGImage? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        return renderer.cgImage
    }

    func configure(scale: CGFloat, ornament: CGRect?) {
        self.scale = scale
        layer?.sublayers = nil
        sprites.removeAll()
        visible.removeAll()
        if let ornament {
            let garden = CALayer()
            garden.contentsScale = scale
            garden.frame = ornament
            garden.contents = render(ReefGarden())
            layer?.addSublayer(garden)
        }
    }

    func drawFish(_ poses: [FishPose], fish: [Fish.ID: Fish], screen: CGRect) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var current = Set<Fish.ID>()
        for pose in poses where pose.swimmingBounds.intersects(screen) {
            guard let item = fish[pose.id] else { continue }
            let sprite: SwimmingSprite
            if let existing = sprites[pose.id] {
                sprite = existing
            } else {
                let title = AnimalTitle(text: item.title, layout: pose.layout, color: item.category.waterTint)
                sprite = SwimmingSprite(category: item.category, tint: NSColor(item.category.waterTint),
                                        title: render(title), scale: scale)
                sprites[pose.id] = sprite
            }
            if !visible.contains(pose.id) { layer?.addSublayer(sprite.root) }
            sprite.update(pose, in: screen)
            current.insert(pose.id)
        }
        for id in visible.subtracting(current) { sprites[id]?.root.removeFromSuperlayer() }
        visible = current
        CATransaction.commit()
    }
}

// The owning panel is restricted to the center of one fish. Keep mouse
// tracking local so ordinary desktop gestures go directly to their own windows.
@MainActor
final class DesktopFishTarget: NSView {
    var fishID: Fish.ID? {
        didSet { if oldValue != fishID { pressed = nil } }
    }
    let onCopy: (Fish.ID, CGPoint) -> Void
    private var pressed: (id: Fish.ID, point: CGPoint)?
    private var title: CGImage?
    private var projection: TitleProjection?
    private var scale = 1.0

    init(onCopy: @escaping (Fish.ID, CGPoint) -> Void) {
        self.onCopy = onCopy
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("Use init(onCopy:)") }

    override var isOpaque: Bool { true }

    func setTitle(_ image: CGImage?, pose: FishPose) {
        let next = pose.titleProjection
        guard title !== image || projection != next || scale != pose.scale else { return }
        title = image
        projection = next
        scale = pose.scale
        needsDisplay = true
    }

    override func draw(_ rect: NSRect) {
        WaterView.fishBodyColor.setFill()
        rect.fill()
        guard let title, let projection, let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.translateBy(x: bounds.midX, y: bounds.midY)
        context.scaleBy(x: scale, y: scale)
        let size = projection.size
        let imageBounds = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        for i in 0..<projection.sliceCount {
            let (source, transform) = projection.slice(i)
            context.saveGState()
            context.concatenate(transform)
            context.clip(to: source)
            context.draw(title, in: imageBounds)
            context.restoreGState()
        }
        context.restoreGState()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        pressed = nil
        if let fishID, let window {
            pressed = (fishID, window.convertPoint(toScreen: event.locationInWindow))
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let pressed, let window else { return }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        if hypot(point.x - pressed.point.x, point.y - pressed.point.y) > 4 { self.pressed = nil }
    }

    override func mouseUp(with event: NSEvent) {
        let click = pressed
        pressed = nil
        guard let click, click.id == fishID, let window, bounds.contains(convert(event.locationInWindow, from: nil)) else {
            return
        }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        guard hypot(point.x - click.point.x, point.y - click.point.y) <= 4 else { return }
        onCopy(click.id, point)
    }

    func cancelClick() { pressed = nil }
}

struct FishingTargets: View {
    let screen: CGRect
    let poses: [FishPose]
    let model: AquariumModel
    let pick: (Fish.ID) -> Void
    let cancel: () -> Void

    var body: some View {
        let matches = Dictionary(uniqueKeysWithValues: model.visibleFish.map { ($0.id, $0) })
        ZStack(alignment: .topLeading) {
            Color(red: 0, green: 0.07, blue: 0.12).opacity(0.38)
                .onTapGesture(perform: cancel)
                .accessibilityHidden(true)
            ForEach(poses, id: \.id) { pose in
                if let item = matches[pose.id], model.collection == .aquarium {
                    Button { pick(item.id) } label: {
                        FishBadge(fish: item, right: pose.facesRight, selected: model.selectedID == item.id)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: "\(item.title), \(item.category.title)"))
                    .accessibilityHint("Copy the saved text and exit fishing")
                    .disabled(model.editingFish != nil || model.isSaving)
                    .position(x: pose.center.x - screen.minX, y: screen.maxY - pose.center.y)
                }
            }
        }
        .frame(width: screen.width, height: screen.height)
    }
}
