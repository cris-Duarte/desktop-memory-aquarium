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

// AppKit coordinates grow upward. Only composited positions and opacity change
// during a swim. Render text again on a title, direction, or backing scale change.
@MainActor
final class WaterView: NSView {
    private struct Artwork: Hashable {
        let id: Fish.ID
        let right: Bool
    }

    private let water = CALayer()
    private var fishLayers: [Fish.ID: CALayer] = [:]
    private var artwork: [Artwork: CGImage] = [:]
    private var directions: [Fish.ID: Bool] = [:]
    private var scale: CGFloat = 1

    init(size: CGSize) {
        super.init(frame: CGRect(origin: .zero, size: size))
        water.masksToBounds = true
        layer = water
        wantsLayer = true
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
        water.sublayers = nil
        fishLayers.removeAll()
        directions.removeAll()
        artwork.removeAll()
        if let ornament {
            let garden = CALayer()
            garden.contentsScale = scale
            garden.frame = ornament
            garden.contents = render(ReefGarden())
            water.addSublayer(garden)
        }
    }

    func drawFish(_ poses: [FishPose], fish: [Fish.ID: Fish], screen: CGRect) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var current = Set<Fish.ID>()
        for pose in poses where pose.bounds.intersects(screen) {
            guard let item = fish[pose.id] else { continue }
            current.insert(pose.id)
            let sprite: CALayer
            if let existing = fishLayers[pose.id] {
                sprite = existing
            } else {
                sprite = CALayer()
                sprite.contentsScale = scale
                sprite.bounds = CGRect(origin: .zero, size: SwimMap.fishSize)
                water.addSublayer(sprite)
                fishLayers[pose.id] = sprite
            }
            if directions[pose.id] != pose.facesRight {
                let key = Artwork(id: pose.id, right: pose.facesRight)
                if artwork[key] == nil {
                    artwork[key] = render(FishBadge(fish: item, right: pose.facesRight))
                }
                sprite.contents = artwork[key]
                directions[pose.id] = pose.facesRight
            }
            sprite.position = CGPoint(x: pose.center.x - screen.minX, y: pose.center.y - screen.minY)
            sprite.opacity = Float(pose.opacity)
            sprite.transform = CATransform3DMakeScale(pose.scale, pose.scale, 1)
        }
        for id in fishLayers.keys where !current.contains(id) {
            fishLayers.removeValue(forKey: id)?.removeFromSuperlayer()
            directions.removeValue(forKey: id)
        }
        CATransaction.commit()
    }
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
                    .accessibilityHint("Open fish details")
                    .position(x: pose.center.x - screen.minX, y: screen.maxY - pose.center.y)
                }
            }
        }
        .frame(width: screen.width, height: screen.height)
    }
}
