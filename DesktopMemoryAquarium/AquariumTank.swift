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

private struct FishOutline: Shape {
    let right: Bool

    func path(in rect: CGRect) -> Path {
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

// Shared by cached swimming artwork and the live, accessible fishing buttons.
struct FishBadge: View {
    let fish: Fish
    let right: Bool
    var selected = false

    var body: some View {
        let tint = fish.category.waterTint
        let outline = FishOutline(right: right)
        HStack(spacing: 3) {
            Text(verbatim: right ? "><(" : "<°").fixedSize()
            Text(verbatim: fish.title).lineLimit(1).truncationMode(.tail)
            Text(verbatim: right ? "°>" : ")><").fixedSize()
        }
        .font(.system(size: 12, weight: .semibold, design: .monospaced))
        .foregroundStyle(selected ? Color.white : tint)
        .padding(.horizontal, 9)
        .frame(width: SwimMap.fishSize.width, height: SwimMap.fishSize.height)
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

// The sprite's body pivots in screen coordinates. The text is a separate layer
// so it keeps its reading order and baseline throughout the turn.
@MainActor
private final class SwimmingSprite {
    let root = CALayer()
    let titleImage: CGImage?
    private let body = CALayer()
    private let tail = CAShapeLayer()
    private let fin = CAShapeLayer()

    init(tint: NSColor, title: CGImage?, scale: CGFloat) {
        titleImage = title
        let bounds = CGRect(origin: .zero, size: SwimMap.fishSize)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        root.bounds = bounds
        body.bounds = bounds
        body.position = center
        root.addSublayer(body)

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

        let hull = CAShapeLayer()
        let outline = CGMutablePath()
        outline.move(to: CGPoint(x: 24, y: 15))
        outline.addCurve(to: CGPoint(x: 62, y: 28), control1: CGPoint(x: 34, y: 23), control2: CGPoint(x: 48, y: 28))
        outline.addLine(to: CGPoint(x: 144, y: 28))
        outline.addQuadCurve(to: CGPoint(x: 170, y: 15), control: CGPoint(x: 161, y: 28))
        outline.addQuadCurve(to: CGPoint(x: 144, y: 2), control: CGPoint(x: 161, y: 2))
        outline.addLine(to: CGPoint(x: 62, y: 2))
        outline.addCurve(to: CGPoint(x: 24, y: 15), control1: CGPoint(x: 48, y: 2), control2: CGPoint(x: 34, y: 7))
        outline.closeSubpath()
        hull.path = outline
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

        let eye = CAShapeLayer()
        eye.path = CGPath(ellipseIn: CGRect(x: 156, y: 13, width: 4.5, height: 4.5), transform: nil)
        eye.fillColor = tint.cgColor
        body.addSublayer(eye)

        let text = CALayer()
        text.bounds = CGRect(x: 0, y: 0, width: 112, height: 22)
        text.position = center
        text.contentsScale = scale
        text.contents = title
        root.addSublayer(text)
    }

    func update(_ pose: FishPose, in screen: CGRect) {
        root.position = CGPoint(x: pose.center.x - screen.minX, y: pose.center.y - screen.minY)
        root.opacity = Float(pose.opacity)
        root.setAffineTransform(CGAffineTransform(scaleX: pose.scale, y: pose.scale))
        let face = pose.facesRight ? 1.0 : -1.0
        body.setAffineTransform(CGAffineTransform(rotationAngle: face * pose.pitch)
            .scaledBy(x: face, y: 1))
        tail.setAffineTransform(CGAffineTransform(rotationAngle: 0.20 * pose.tailStroke)
            .scaledBy(x: 0.86 + 0.14 * pose.tailStroke, y: 1))
        fin.setAffineTransform(CGAffineTransform(rotationAngle: 0.24 * pose.finStroke))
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
                let title = Text(verbatim: item.title)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(item.category.waterTint)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(width: 112, height: 22)
                sprite = SwimmingSprite(tint: NSColor(item.category.waterTint), title: render(title), scale: scale)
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

    init(onCopy: @escaping (Fish.ID, CGPoint) -> Void) {
        self.onCopy = onCopy
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("Use init(onCopy:)") }

    override var isOpaque: Bool { true }

    func setTitle(_ image: CGImage?) {
        guard title !== image else { return }
        title = image
        needsDisplay = true
    }

    override func draw(_ rect: NSRect) {
        WaterView.fishBodyColor.setFill()
        rect.fill()
        guard let title, let context = NSGraphicsContext.current?.cgContext else { return }
        context.draw(title, in: CGRect(x: bounds.midX - 56, y: bounds.midY - 11, width: 112, height: 22))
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
