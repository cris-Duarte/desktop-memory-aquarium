import CoreGraphics
import Foundation

extension CommandFlowChecks {
    @MainActor
    static func checkAquariumMotion() async throws {
        struct Fixture: Decodable {
            let fish: [Fish]
        }

        let url = URL(fileURLWithPath: "Tests/Fixtures/aquarium-50.json")
        let original = try Data(contentsOf: url)
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).fish
        try expect(fixture.count == 50 && Set(fixture.map(\.id)).count == 50, "The tank fixture has 50 distinct fish")
        try expect(fixture.filter { $0.category == .command }.count == 20, "The fixture contains 20 commands")

        let model = AquariumModel(repository: FishRepository(fileURL: url))
        await model.load()
        for fish in fixture {
            model.selectFishInTank(fish.id)
            try expect(model.selectedFish == fish, "Each tank target opens its own saved details")
        }
        let lastSelected = model.selectedID
        model.searchText = "current branch"
        model.selectFishInTank(fixture[1].id)
        try expect(model.selectedID == lastSelected, "A fish outside the visible results cannot be selected from the tank")
        model.projectFilter = "Sample App B"
        let target = fixture.first { $0.title == "Check current branch" && $0.project == "Sample App B" }
        guard let target else { throw CheckFailure("The fixture includes the project-specific command") }
        model.selectFishInTank(target.id)
        try expect(model.selectedFish == target, "The fish and filtered list share the same saved details")

        var clock = SwimClock()
        let start = ContinuousClock.now
        clock.setRunning(true, at: start)
        clock.setRunning(false, at: start.advanced(by: .seconds(3)))
        let resume = start.advanced(by: .seconds(33))
        try expect(clock.seconds(at: resume) == 3, "The elapsed clock stays frozen during pause")
        clock.setRunning(true, at: resume)
        try expect(clock.seconds(at: resume) == 3, "Motion resumes from its frozen position")
        try expect(clock.seconds(at: resume.advanced(by: .seconds(2))) == 5, "Only active time advances motion")

        let ids = fixture.map(\.id)
        let area = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let main = WaterScreen(frame: area, visible: CGRect(x: 0, y: 52, width: 1512, height: 897))
        let rock = CGPoint(x: 713, y: 650)
        let map = SwimMap(screens: [main], scenery: Scenery(obstacles: [rock]), decorate: true)
        try expect(map.ornaments.count == 1 && main.dock == .bottom, "Room for the reef and ASCII garden")
        var moving = AquariumMotion(map: map, ids: ids)
        var reefVisit = false
        var reefExit = false
        var reefFish: Fish.ID?
        var previous: [Fish.ID: FishPose] = [:]
        var diagonal = false
        var rises = false
        var dives = false
        var tailFlaps = false
        var finFlaps = false
        for frame in 0...360 {
            let poses = moving.poses(at: Double(frame) / 6)
            try expect(Set(poses.map(\.id)) == Set(ids), "All 50 active fish fit the reference display")
            var occupied: [CGRect] = []
            for pose in poses {
                let bounds = pose.swimmingBounds
                try expect(main.usable.contains(bounds), "The whole fish stays on the desktop")
                try expect(!map.ornaments[0].intersects(bounds), "Fish clear the decoration")
                try expect(!bounds.intersects(CGRect(x: rock.x-58, y: rock.y-64, width: 116, height: 110)), "Whole titles clear the icon")
                try expect(!occupied.contains { $0.intersects(bounds) }, "Each fish has a distinct hit target")
                occupied.append(bounds)
                if let old = previous[pose.id] {
                    let dx = pose.center.x - old.center.x
                    let dy = pose.center.y - old.center.y
                    diagonal = diagonal || (abs(dx) > 2 && abs(dy) > 1.1)
                    rises = rises || pose.pitch > 0.04
                    dives = dives || pose.pitch < -0.04
                    tailFlaps = tailFlaps || abs(pose.tailStroke - old.tailStroke) > 0.5
                    finFlaps = finFlaps || abs(pose.finStroke - old.finStroke) > 0.5
                    try expect(abs(pose.pitch - old.pitch) < 0.10, "Fish ease into their new pitch")
                }
                previous[pose.id] = pose
                if pose.center.y < 95 {
                    reefVisit = true
                    if reefFish == nil { reefFish = pose.id }
                } else if pose.id == reefFish && pose.center.y > 120 { reefExit = true }
            }
        }
        try expect(diagonal && rises && dives && tailFlaps && finFlaps,
                   "There are diagonal legs, visible pitch changes and two distinct fin motions")
        let resting = moving.poses(at: 60, frozen: true)
        try expect(resting == moving.poses(at: 60, frozen: true), "Paused poses hold tail and fin phase")
        try expect(reefVisit && reefExit, "Swimmers approach the Dock and leave the reef")
        let sideDocks: [(CGRect, WaterScreen.Edge)] = [
            (CGRect(x: 65, y: 0, width: 1447, height: 949), .left),
            (CGRect(x: 0, y: 0, width: 1447, height: 949), .right)
        ]
        for (visible, edge) in sideDocks {
            let side = WaterScreen(frame: area, visible: visible)
            let reef = SwimMap(screens: [side], scenery: Scenery(), decorate: false)
            let nearDock = reef.sites.filter { $0.reef == edge }
            try expect(!nearDock.isEmpty && nearDock.allSatisfy { site in
                let alongEdge = edge == .left ? site.center.x < area.midX : site.center.x > area.midX
                return alongEdge && site.exits.contains { reef.sites[$0].reef == edge }
            }, "The side Dock offers parallel routes on the matching edge")
        }
        let autoHidden = WaterScreen(frame: area, visible: area.insetBy(dx: 2, dy: 2))
        try expect(autoHidden.dock == nil, "A narrow auto-hide inset does not create an imaginary reef")
        print("PASS  50 distinct fish clear the reef, garden and file obstacles for 60 simulated seconds")

        var dense = AquariumMotion(map: map, ids: ids, limit: 20)
        var surfaced = Set<Fish.ID>()
        for step in 0...30 {
            let t = Double(step) * DepthOrder.turn
            let frozen = dense.poses(at: t, frozen: true)
            surfaced.formUnion(frozen.map(\.id))
            try expect(frozen.count == 20 && frozen.allSatisfy { $0.opacity == 1 }, "Fishing exposes 20 complete titles")
            try expect(frozen == dense.poses(at: t, frozen: true), "No movement or rotation in fishing mode")
            if step < 30 {
                let before = dense.poses(at: t + DepthOrder.turn - 0.01)
                let after = dense.poses(at: t + DepthOrder.turn + 0.01)
                try expect(Set(before.map(\.id)).intersection(after.map(\.id)).count == 19, "Only one ID changes per turn")
                try expect(before.first!.opacity < 0.02 && after.last!.opacity < 0.02, "The exchange occurs underwater")
            }
        }
        try expect(surfaced == Set(ids), "All 50 appear within 30 exchanges")
        let empty = SwimMap(screens: [], scenery: Scenery(), decorate: false)
        var none = AquariumMotion(map: empty, ids: ids)
        try expect(none.poses(at: 600).isEmpty && none.order == ids, "No surface still preserves the collection")
        model.resetFilters()
        var copiedText = ""
        model.copyText = { copiedText = $0; return true }
        model.selectedID = nil
        model.moveSelection(by: 1)
        try expect(model.selectedID == model.displayedFish.first?.id, "Arrow keys start on the first result")
        model.selectFishInTank(ids[0])
        model.copySelection()
        try expect(copiedText.utf8.elementsEqual(fixture[0].body.utf8), "Submerged text can be copied exactly")
        try expect(try Data(contentsOf: url) == original, "Motion and selection do not write the store")
        print("PASS  Depth, frozen handoff, zero capacity and exact submerged copy")

        let leftFrame = CGRect(x: -1024, y: 160, width: 1024, height: 768)
        let left = WaterScreen(frame: leftFrame, visible: leftFrame)
        let both = SwimMap(screens: [left, main], scenery: Scenery(), decorate: false)
        var shared = AquariumMotion(map: both, ids: ids)
        var initial: [Fish.ID: Int] = [:]
        var crossed = false
        for frame in 0...600 {
            let poses = shared.poses(at: Double(frame) / 5)
            try expect(Set(poses.map(\.id)) == Set(ids), "One collection across screens")
            for pose in poses {
                let index = pose.center.x < 0 ? 0 : 1
                if let prior = initial[pose.id], prior != index { crossed = true }
                initial[pose.id] = index
            }
        }
        try expect(crossed, "A fish swims across the shared edge")
        let panel = CGRect(x: 411, y: 282, width: 690, height: 436)
        var poses = shared.poses(at: 120, frozen: true)
        poses[0].center = CGPoint(x: -2, y: 240)
        let targets = [main, left].flatMap { both.fishingTargets(poses, on: $0, avoiding: panel) }
        try expect(Set(targets.map(\.id)) == Set(ids) && targets.count == 50, "One target for each fish")
        for (index, target) in targets.enumerated() {
            try expect(!panel.intersects(target.bounds) && [left, main].contains { $0.usable.contains(target.bounds) },
                       "Fishing targets stay clear of the panel and fit entirely on one display")
            try expect(!targets.prefix(index).contains { $0.bounds.intersects(target.bounds) }, "No overlapping targets")
        }
        let gap = WaterScreen(frame: leftFrame.offsetBy(dx: -100, dy: 0), visible: leftFrame.offsetBy(dx: -100, dy: 0))
        let separate = SwimMap(screens: [gap, main], scenery: Scenery(), decorate: false)
        try expect(separate.sites.allSatisfy { site in
            site.exits.allSatisfy { separate.sites[$0].screen == site.screen }
        }, "No crossing into a display gap")
        let aboveFrame = CGRect(x: 45, y: area.maxY, width: 1024, height: 768)
        let stacked = SwimMap(screens: [main, WaterScreen(frame: aboveFrame, visible: aboveFrame)], scenery: Scenery(), decorate: false)
        try expect(stacked.sites.contains { site in
            site.exits.contains { stacked.sites[$0].screen != site.screen }
        }, "Stacked displays share a passage")
        print("PASS  One collection crosses touching displays and avoids gaps")

        let shelterMap = SwimMap(screens: [main], scenery: Scenery(folders: [rock]), decorate: false)
        let blocked = SwimMap(screens: [main], scenery: Scenery(folders: [rock], obstacles: [CGPoint(x: rock.x + 24, y: rock.y)]), decorate: false)
        try expect(blocked.sites.allSatisfy { $0.shelter == nil }, "No dives through a neighboring icon")
        var shelters = AquariumMotion(map: shelterMap, ids: ids)
        var hiddenIDs = Set<Fish.ID>()
        var returned = false
        for frame in 0...100 {
            let poses = shelters.poses(at: Double(frame)/5)
            for pose in poses {
                if pose.opacity < 0.01 {
                    try expect(abs(pose.center.x - rock.x) < 9 && abs(pose.center.y - rock.y) < 9, "Hide only at a folder")
                    hiddenIDs.insert(pose.id)
                }
                if pose.opacity == 1 && hiddenIDs.contains(pose.id) { returned = true }
            }
        }
        try expect(returned, "At least one fish emerges from the folder")
        for kind in ["cfol", "cobj"] {
            let event = try FinderScenery.positionRequest(for: kind)
            try expect(event.paramDescriptor(forKeyword: 0x2D2D2D2D)?.descriptorType == 0x6F626A20,
                       "Finder position queries build a valid object specifier without contacting Finder")
        }
        let point = NSAppleEventDescriptor(descriptorType: 0x51447074, data: Data([40, 0, 236, 255]))!
        try expect(FinderScenery.decode(point, primaryTop: 982) == CGPoint(x: -20, y: 942), "Map Finder vertical/horizontal coordinates to desktop points")
        print("PASS  Finder coordinate conversion and temporary folder shelter")
    }
}
