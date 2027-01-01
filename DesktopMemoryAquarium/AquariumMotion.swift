import CoreGraphics
import Foundation

struct SwimClock {
    private var accumulated: Duration = .zero
    private var startedAt: ContinuousClock.Instant?

    mutating func setRunning(_ running: Bool, at now: ContinuousClock.Instant = .now) {
        if running, startedAt == nil {
            startedAt = now
        } else if !running, let startedAt {
            accumulated += startedAt.duration(to: now)
            self.startedAt = nil
        }
    }

    func seconds(at now: ContinuousClock.Instant = .now) -> Double {
        let elapsed = accumulated + (startedAt?.duration(to: now) ?? .zero)
        let parts = elapsed.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

// All geometry is in AppKit screen points, including negative display origins.
struct WaterScreen: Equatable {
    enum Edge { case left, right, bottom }
    let frame: CGRect
    let usable: CGRect
    let dock: Edge?

    init(frame: CGRect, visible: CGRect) {
        self.frame = frame
        usable = visible.insetBy(dx: 5, dy: 5)
        if visible.minX - frame.minX > 8 { dock = .left }
        else if frame.maxX - visible.maxX > 8 { dock = .right }
        else if visible.minY - frame.minY > 8 { dock = .bottom }
        else { dock = nil }
    }
}

struct Scenery: Equatable, Sendable {
    var folders: [CGPoint] = []
    var obstacles: [CGPoint] = []

    var iconBounds: [CGRect] { (obstacles + folders).map(Self.iconArea) }

    static func iconArea(_ point: CGPoint) -> CGRect {
        CGRect(x: point.x - 58, y: point.y - 64, width: 116, height: 110)
    }
}

struct SwimMap: Equatable {
    static let fishSize = CGSize(width: 172, height: 30)
    static let swimmingSize = CGSize(width: 176, height: 42)
    static let ornamentSize = CGSize(width: 162, height: 54)
    static let interval = 1.0 / 30.0

    struct Site: Equatable {
        let center: CGPoint
        let screen: Int
        let reef: WaterScreen.Edge?
        let shelter: CGPoint?
        var exits: [Int] = []
    }

    private(set) var sites: [Site] = []
    private(set) var ornaments: [CGRect] = []
    private(set) var crabSites: Set<Int> = []

    init(screens: [WaterScreen], scenery: Scenery, decorate: Bool) {
        // Finder reports anchor points. Leave clearance for the icon AND its label.
        let icons = scenery.iconBounds
        var rocks = icons
        var grids: [[Int]] = []
        for (screenIndex, screen) in screens.enumerated() {
            let area = screen.usable
            if decorate, area.width > 360, area.height > 170 {
                let size = Self.ornamentSize
                for x in [area.minX + 8, area.maxX - size.width - 8] {
                    let rect = CGRect(origin: CGPoint(x: x, y: area.minY + 4), size: size)
                    if !rocks.contains(where: { $0.intersects(rect) }) {
                        ornaments.append(rect)
                        rocks.append(rect)
                        break
                    }
                }
            }
            let columns = max(0, Int(area.width / 196))
            let rows = max(0, Int(area.height / 48))
            var grid = [Int](repeating: -1, count: rows * columns)
            for row in 0..<rows {
                for column in 0..<columns {
                    let point = CGPoint(
                        x: area.minX + area.width * (CGFloat(column) + 0.5) / CGFloat(columns),
                        y: area.minY + area.height * (CGFloat(row) + 0.5) / CGFloat(rows)
                    )
                    guard Self.clear(point, point, rocks) else { continue }
                    let reef = (row == 0 && screen.dock == .bottom)
                        || (column == 0 && screen.dock == .left)
                        || (column == columns - 1 && screen.dock == .right)
                    let shelter = scenery.folders.filter { folder in
                        guard area.contains(folder), point.distance(to: folder) < 234 else { return false }
                        // A dive can enter its own folder, never an intervening file or decoration.
                        let destination = Scenery.iconArea(folder)
                        let others = rocks.filter { $0 != destination }
                        return Self.clear(point, folder, others)
                    }.min { point.distance(to: $0) < point.distance(to: $1) }
                    let index = sites.count
                    let cell = row * columns + column
                    grid[cell] = index
                    sites.append(Site(center: point, screen: screenIndex, reef: reef ? screen.dock : nil,
                                      shelter: shelter))
                    let footprint = Self.corridor(from: point, to: point)
                    let nearIcon = icons.contains { $0.insetBy(dx: -108, dy: -47).intersects(footprint) }
                    let freeEdge = (screen.dock == nil || icons.isEmpty)
                        && (row == 0 || column == 0 || column == columns - 1)
                    if reef || nearIcon || freeEdge { crabSites.insert(index) }
                    if column > 0 { join(grid[cell - 1], index, rocks) }
                    if row > 0 {
                        join(grid[cell - columns], index, rocks)
                        if column > 0 { join(grid[cell - columns - 1], index, rocks) }
                        if column + 1 < columns { join(grid[cell - columns + 1], index, rocks) }
                    }
                }
            }
            grids.append(grid.filter { $0 >= 0 })
        }

        // Two displays can be offset or stacked. A corner or gap is never a portal.
        for i in screens.indices {
            for j in 0..<i {
                let a = screens[i], b = screens[j]
                for side in [true, false] {
                    let first = side ? a : b, second = side ? b : a
                    let left = grids[side ? i : j], right = grids[side ? j : i]
                    if abs(first.frame.maxX - second.frame.minX) < 1,
                       second.usable.minX - first.usable.maxX < 20 {
                        bridge(left, right, horizontal: true, rocks: rocks)
                    }
                    if abs(first.frame.maxY - second.frame.minY) < 1,
                       second.usable.minY - first.usable.maxY < 70 {
                        bridge(left, right, horizontal: false, rocks: rocks)
                    }
                }
            }
        }
        // Include short connections between nearby pieces of shoreline.
        let shoreline = crabSites
        for index in sites.indices where !shoreline.contains(index) {
            let neighbors = sites[index].exits.filter { shoreline.contains($0) }
            if neighbors.count >= 2, neighbors.contains(where: { sites[$0].reef != nil }) {
                crabSites.insert(index)
            }
        }
        let connectedTracks = crabSites
        crabSites = connectedTracks.filter { index in
            sites[index].exits.contains { connectedTracks.contains($0) }
        }
    }

    private static func clear(_ a: CGPoint, _ b: CGPoint, _ rocks: [CGRect]) -> Bool {
        let swept = corridor(from: a, to: b)
        return !rocks.contains { $0.intersects(swept) }
    }

    // The full body, tail and sway fit inside this rectangle for the entire leg.
    static func corridor(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(x: min(a.x,b.x), y: min(a.y,b.y), width: abs(a.x-b.x), height: abs(a.y-b.y))
            .insetBy(dx: -swimmingSize.width / 2 - 6, dy: -swimmingSize.height / 2 - 2)
    }

    // Keep the frozen position whenever possible. Make a whole, clickable
    // target for fish crossing a screen seam or obscured by the search panel.
    func fishingTargets(_ poses: [FishPose], on screen: WaterScreen, avoiding panel: CGRect) -> [FishPose] {
        var placed: [FishPose] = []
        var displaced: [FishPose] = []
        let excluded = panel.insetBy(dx: -12, dy: -12)
        func fits(_ bounds: CGRect) -> Bool {
            screen.usable.contains(bounds) && !excluded.intersects(bounds)
                && !placed.contains { $0.bounds.insetBy(dx: -4, dy: -4).intersects(bounds) }
        }
        for pose in poses where screen.frame.contains(pose.center) {
            if fits(pose.bounds) { placed.append(pose) }
            else { displaced.append(pose) }
        }
        for var pose in displaced {
            let from = pose.center
            var distance = CGFloat.infinity
            for site in sites where screen.usable.contains(site.center) {
                let d = from.distance(to: site.center)
                guard d < distance else { continue }
                let box = pose.bounds.offsetBy(dx: site.center.x - pose.center.x, dy: site.center.y - pose.center.y)
                if fits(box) {
                    pose.center = site.center
                    distance = d
                }
            }
            // All IDs stay in search even on a screen with no free space.
            if distance.isFinite { placed.append(pose) }
        }
        return placed
    }

    private mutating func join(_ a: Int, _ b: Int, _ rocks: [CGRect]) {
        guard a >= 0, b >= 0, Self.clear(sites[a].center, sites[b].center, rocks) else { return }
        sites[a].exits.append(b)
        sites[b].exits.append(a)
    }

    private mutating func bridge(_ first: [Int], _ second: [Int], horizontal: Bool, rocks: [CGRect]) {
        for i in first {
            let a = sites[i].center
            let candidates = second.filter {
                let b = sites[$0].center
                return horizontal
                    ? (b.x - a.x < 320 && abs(b.y - a.y) < 24)
                    : (b.y - a.y < 140 && abs(b.x - a.x) < 98)
            }
            if let nearest = candidates.min(by: { a.distance(to: sites[$0].center) < a.distance(to: sites[$1].center) }) {
                join(i, nearest, rocks)
            }
        }
    }
}

private extension CGPoint {
    func distance(to point: CGPoint) -> CGFloat { hypot(point.x - x, point.y - y) }
    func interpolated(to other: CGPoint, fraction t: Double) -> CGPoint {
        CGPoint(x: x + (other.x - x) * t, y: y + (other.y - y) * t)
    }
}

struct SwimTurn: Equatable {
    let fromRight: Bool
    let progress: Double

    static let duration = 0.92

    var side: Double {
        let t = min(1, max(0, progress))
        let eased = t * t * (3 - 2 * t)
        return (fromRight ? 1 : -1) * cos(.pi * eased)
    }

    var width: Double { hypot(side, 0.24 * sqrt(max(0, 1 - side * side))) }
    var bend: Double { 4.8 * sin(.pi * progress) }

    func offset(arcSign: Double) -> CGPoint {
        let envelope = sin(.pi * progress)
        return CGPoint(x: (fromRight ? 1 : -1) * 15 * envelope * envelope,
                       y: arcSign * 6 * sin(2 * .pi * progress) * envelope)
    }
}

// Local coordinates use the title center as their origin. Swimming artwork
// and the bounded desktop receiver both draw from this projection.
struct TitleProjection: Equatable {
    let size: CGSize
    let width: Double
    let bend: Double
    let lean: Double

    var sliceCount: Int { abs(bend) > 0.25 ? 6 : 1 }

    func slice(_ index: Int) -> (source: CGRect, transform: CGAffineTransform) {
        let step = size.width / Double(sliceCount)
        let left = -size.width / 2 + Double(index) * step
        let right = left + step
        let y = baseline(left)
        let slope = (baseline(right) - y) / step
        return (CGRect(x: left, y: -size.height / 2, width: step, height: size.height),
                CGAffineTransform(a: width, b: slope, c: 0, d: 1, tx: 0, ty: y - slope * left))
    }

    private func baseline(_ x: Double) -> Double {
        let normalized = x / (size.width / 2)
        return bend * normalized * normalized + lean * x * width
    }
}

struct AnimalLayout {
    let size: CGSize
    let titleSize: CGSize
    let copySize: CGSize
    let titleOffset: CGFloat
    let lineLimit: Int

    init(category: FishCategory) {
        switch category {
        case .task:
            size = CGSize(width: 114, height: 42)
            titleSize = CGSize(width: 56, height: 36)
            copySize = CGSize(width: 60, height: 34)
            titleOffset = 1
            lineLimit = 3
        case .reminder:
            size = CGSize(width: 102, height: 42)
            titleSize = CGSize(width: 54, height: 36)
            copySize = CGSize(width: 58, height: 34)
            titleOffset = 3
            lineLimit = 3
        case .command, .idea:
            size = SwimMap.fishSize
            titleSize = CGSize(width: 112, height: 22)
            copySize = CGSize(width: 120, height: 14)
            titleOffset = 0
            lineLimit = 1
        }
    }

    var isCompact: Bool { lineLimit > 1 }
}

struct FishPose: Equatable {
    let id: Fish.ID
    var center: CGPoint
    let facesRight: Bool
    var opacity: Double
    var scale: Double
    var pitch = 0.0
    var tailStroke = 0.0
    var finStroke = 0.0
    var turn: SwimTurn?
    var category: FishCategory = .command
    var side: Double { turn?.side ?? (facesRight ? 1 : -1) }
    var layout: AnimalLayout { AnimalLayout(category: category) }
    var titleProjection: TitleProjection {
        TitleProjection(size: layout.titleSize, width: turn?.width ?? 1, bend: turn?.bend ?? 0, lean: pitch)
    }
    var titleCenter: CGPoint {
        CGPoint(x: center.x, y: center.y + layout.titleOffset * scale)
    }
    var swimmingBounds: CGRect {
        let size = layout.isCompact ? layout.size : SwimMap.swimmingSize
        return centeredBounds(CGSize(width: size.width * (turn?.width ?? 1), height: size.height))
    }
    var copyFrame: CGRect {
        let width = (layout.copySize.width * (turn?.width ?? 1) * scale).rounded(.down)
        let height = (layout.copySize.height * scale).rounded(.down)
        let anchor = titleCenter
        return CGRect(x: (anchor.x - width / 2).rounded(), y: (anchor.y - height / 2).rounded(),
                      width: width, height: height)
    }
    var bounds: CGRect {
        centeredBounds(layout.size)
    }

    private func centeredBounds(_ size: CGSize) -> CGRect {
        return CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                      width: size.width, height: size.height)
    }
}

// The queue advances once at the midpoint of each dive. Search never uses this queue.
struct DepthOrder {
    static let turn = 5.0
    private(set) var order: [Fish.ID]
    let count: Int
    private var lastTurn = 0

    init(ids: [Fish.ID], capacity: Int) {
        order = ids
        count = min(ids.count, max(0, capacity))
    }

    mutating func advance(to time: Double) {
        guard count > 0, count < order.count else { return }
        let turn = Int(time / Self.turn)
        guard turn > lastTurn else { return }
        let steps = (turn - lastTurn) % order.count
        order = Array(order.dropFirst(steps)) + order.prefix(steps)
        lastTurn = turn
    }

    func visibility(at slot: Int, time: Double) -> Double {
        guard count < order.count else { return 1 }
        let phase = time.truncatingRemainder(dividingBy: Self.turn)
        if slot == 0 && phase > Self.turn - 1 { return Self.turn - phase }
        if slot == count - 1 && lastTurn > 0 { return min(1, phase) }
        return 1
    }
}

struct AquariumMotion {
    private struct Swimmer {
        var site: Int
        var target: Int
        var right: Bool
        var start: Double = 0
        var duration: Double
        var hiding = false
        var visits = 0
        var reefSteps = 0
        var startPitch = 0.0
        var targetPitch = 0.0
        var turnFromRight: Bool?
        let phaseOffset: Double
        let beatsPerSecond: Double
        var seed: UInt64

        mutating func random(_ limit: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 32) % UInt64(limit))
        }
    }

    let map: SwimMap
    let categories: [Fish.ID: FishCategory]
    private var shore: DepthOrder
    private var water: DepthOrder
    private var swimmers: [Swimmer]
    private var reserved: [Int: CGRect]
    private let epoch: Double
    private var turn = 0
    var order: [Fish.ID] { shore.order + water.order }
    var visibleCount: Int { swimmers.count }

    init(map: SwimMap, ids: [Fish.ID], categories: [Fish.ID: FishCategory] = [:],
         time: Double = 0, limit: Int? = nil) {
        self.map = map
        self.categories = categories
        epoch = time
        // Leave room for cruising, including in a dense tank.
        let free = map.sites.count
        let total = min(limit ?? free, free - free / 5)
        let crabIDs = ids.filter { categories[$0] == .task }
        let swimIDs = ids.filter { categories[$0] != .task }
        let tracks = map.crabSites.sorted()
        let trackBudget = tracks.count - tracks.count / 5
        let proportional = total * crabIDs.count / max(1, ids.count)
        let proposedShore = max(total - swimIDs.count, max(proportional, total > 1 ? 1 : 0))
        let shoreLimit = min(trackBudget, min(total, proposedShore))
        shore = DepthOrder(ids: crabIDs, capacity: shoreLimit)
        water = DepthOrder(ids: swimIDs, capacity: total - shore.count)
        func distribute(_ count: Int, over sites: [Int]) -> [Int] {
            (0..<count).map { sites[((2 * $0 + 1) * sites.count) / (2 * count)] }
        }
        let coast = distribute(shore.count, over: tracks)
        let used = Set(coast)
        let inland = distribute(water.count, over: map.sites.indices.filter { !used.contains($0) })
        let occupants = Array(shore.order.prefix(shore.count)) + water.order.prefix(water.count)
        swimmers = (coast + inland).enumerated().map { index, site in
            let bytes = occupants[index].uuid
            return Swimmer(site: site, target: site, right: bytes.0 < 128,
                           duration: Double(bytes.1) / 128, phaseOffset: Double(bytes.3) + Double(index) * 2.4,
                           beatsPerSecond: 1.25 + Double(bytes.4) / 510,
                           seed: UInt64(bytes.2) + UInt64(index) * 397)
        }
        reserved = Dictionary(uniqueKeysWithValues: swimmers.map {
            let center = map.sites[$0.site].center
            return ($0.site, SwimMap.corridor(from: center, to: center))
        })
    }

    mutating func poses(at elapsed: Double, frozen: Bool = false) -> [FishPose] {
        let t = max(0, elapsed - epoch)
        shore.advance(to: t)
        water.advance(to: t)
        // Rotate swimmers with their IDs so a swap only changes one position.
        if shore.count < shore.order.count || water.count < water.order.count {
            let next = Int(t / DepthOrder.turn)
            if next > turn {
                if shore.count < shore.order.count { rotate(0..<shore.count, by: next - turn) }
                if water.count < water.order.count { rotate(shore.count..<swimmers.count, by: next - turn) }
                turn = next
            }
        }
        var result: [FishPose] = []
        result.reserveCapacity(swimmers.count)
        for i in swimmers.indices {
            let group = i < shore.count ? shore : water
            let slot = i < shore.count ? i : i - shore.count
            let id = group.order[slot]
            let category = categories[id] ?? .command
            var swimmer = swimmers[i]
            if !frozen && t >= swimmer.start + swimmer.duration {
                startLeg(&swimmer, at: t, category: category)
                swimmers[i] = swimmer
            }
            let origin = map.sites[swimmer.site]
            let destination = map.sites[swimmer.target]
            let progress = min(1, max(0, (t - swimmer.start) / max(0.001, swimmer.duration)))
            let smooth = progress * progress * (3 - 2 * progress)
            let pulse = min(1, progress / 0.55)
            let ease = switch category {
            case .task, .idea: 0.72 * progress + 0.28 * smooth
            case .reminder: 0.25 * progress + 0.75 * pulse * pulse * (3 - 2 * pulse)
            case .command: 0.45 * progress + 0.55 * smooth
            }
            var point = origin.center.interpolated(to: destination.center, fraction: ease)
            let turnProgress = max(0, t - swimmer.start) / SwimTurn.duration
            let reversal = swimmer.turnFromRight.flatMap {
                turnProgress < 1 ? SwimTurn(fromRight: $0, progress: turnProgress) : nil
            }
            // Keep the sway continuous when the steering decision changes the random seed.
            let phase = t * 1.45 + swimmer.phaseOffset
            point.x += (category == .task ? 1.3 : 6) * sin(phase * 0.42)
            point.y += (category == .task ? 0.7 : 2) * sin(phase)
            if let reversal {
                let offset = reversal.offset(arcSign: swimmer.phaseOffset.truncatingRemainder(dividingBy: 2) < 1 ? 1 : -1)
                let safe = SwimMap.corridor(from: origin.center, to: destination.center)
                    .insetBy(dx: SwimMap.swimmingSize.width * reversal.width / 2,
                             dy: SwimMap.swimmingSize.height / 2)
                point.x = min(safe.maxX, max(safe.minX, point.x + offset.x))
                point.y = min(safe.maxY, max(safe.minY, point.y + offset.y))
            }
            var visibility = frozen ? 1 : group.visibility(at: slot, time: t)
            if !frozen, swimmer.hiding, let folder = origin.shelter {
                let dive = min(1, min(progress, 1 - progress) * 3)
                point = point.interpolated(to: folder, fraction: dive * dive)
                visibility *= 1 - dive
            }
            let blend = min(1, max(0, t - swimmer.start) / 0.55)
            let pitch = swimmer.startPitch + (swimmer.targetPitch - swimmer.startPitch) * blend * blend * (3 - 2 * blend)
            let rate = switch category {
            case .task: 1.6 * swimmer.beatsPerSecond
            case .reminder: 0.5 * swimmer.beatsPerSecond
            case .idea: 0.44 * swimmer.beatsPerSecond
            case .command: swimmer.beatsPerSecond
            }
            let beat = t * rate * 2 * Double.pi + swimmer.phaseOffset
            let effort = swimmer.site == swimmer.target ? (category == .task ? 0 : 0.34) : 1.0
            result.append(FishPose(id: id, center: point,
                                   facesRight: reversal.map { $0.side >= 0 } ?? swimmer.right,
                                   opacity: visibility, scale: 0.58 + 0.42 * visibility,
                                   pitch: pitch, tailStroke: sin(beat) * effort,
                                   finStroke: sin(beat - 0.85) * effort, turn: reversal, category: category))
        }
        return result
    }

    private mutating func rotate(_ range: Range<Int>, by steps: Int) {
        guard !range.isEmpty else { return }
        let count = steps % range.count
        guard count != 0 else { return }
        let group = swimmers[range]
        swimmers.replaceSubrange(range, with: Array(group.dropFirst(count)) + group.prefix(count))
    }

    private mutating func startLeg(_ s: inout Swimmer, at t: Double, category: FishCategory) {
        reserved.removeValue(forKey: s.site)
        s.site = s.target
        let previousBlend = min(1, max(0, t - s.start) / 0.55)
        s.startPitch += (s.targetPitch - s.startPitch) * previousBlend * previousBlend * (3 - 2 * previousBlend)
        s.targetPitch = 0
        s.start = t
        s.visits += 1
        s.hiding = false
        s.turnFromRight = nil
        let source = map.sites[s.site]
        reserved[s.site] = SwimMap.corridor(from: source.center, to: source.center)
        if category == .command, source.shelter != nil && (s.visits == 1 || s.random(4) == 0) {
            s.hiding = true
            s.duration = 6
            return
        }
        var exits = source.exits.filter { candidate in
            if category == .task && !map.crabSites.contains(candidate) { return false }
            let route = SwimMap.corridor(from: source.center, to: map.sites[candidate].center)
            return !reserved.contains { site, other in site != s.site && other.intersects(route) }
        }
        if category != .task, let edge = source.reef {
            let along = exits.filter { map.sites[$0].reef == edge }
            let away = exits.filter { map.sites[$0].reef == nil }
            if s.reefSteps < 2 && !along.isEmpty {
                exits = along
                s.reefSteps += 1
            } else if !away.isEmpty {
                exits = away
                s.reefSteps = 0
            }
        } else { s.reefSteps = 0 }
        guard !exits.isEmpty else {
            s.duration = 0.5 + Double(s.random(10)) / 10
            return
        }
        let forward = exits.filter {
            let dx = map.sites[$0].center.x - source.center.x
            return s.right ? dx > 0 : dx < 0
        }
        let choices = !forward.isEmpty && s.random(4) != 0 ? forward : exits
        s.target = choices[s.random(choices.count)]
        let end = map.sites[s.target].center
        let dx = end.x - source.center.x
        let dy = end.y - source.center.y
        reserved[s.site] = SwimMap.corridor(from: source.center, to: end)
        if abs(dx) > 30 {
            if (category == .command || category == .idea), s.right != (dx > 0) { s.turnFromRight = s.right }
            s.right = dx > 0
        }
        // Keep a pronounced upward/downward lean without rotating the title.
        let maximumPitch = switch category {
        case .task: 0.0
        case .reminder: 0.024
        case .idea, .command: 0.09
        }
        s.targetPitch = maximumPitch * dy / max(1, hypot(0.35 * dx, dy))
        let speed = switch category {
        case .task: 23 + s.random(15)
        case .reminder: 26 + s.random(11)
        case .idea: 36 + s.random(15)
        case .command: 42 + s.random(24)
        }
        s.duration = max(1.6, source.center.distance(to: end) / Double(speed))
    }
}
