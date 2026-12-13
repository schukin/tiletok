import CoreGraphics
import Testing
@testable import TileTokCore

// Two displays side by side, top-left-origin coordinates, menu bar excluded.
private let laptop = CGRect(x: 0, y: 25, width: 1512, height: 957)
private let external = CGRect(x: 1512, y: 25, width: 2560, height: 1415)
private let screens = [laptop, external]

private func press(_ action: TileAction, from window: CGRect, previous: Placement? = nil) -> Placement {
    Planner.next(action: action, window: window, screens: screens, previous: previous)
}

@Test func leftCyclesHalfTwoThirdsThirdThenNextDisplay() {
    var window = CGRect(x: 200, y: 200, width: 800, height: 600)
    var expected: [CGRect] = [
        CGRect(x: 0, y: 25, width: 756, height: 957),
        CGRect(x: 0, y: 25, width: 1008, height: 957),
        CGRect(x: 0, y: 25, width: 504, height: 957),
        CGRect(x: 1512, y: 25, width: 1280, height: 1415),
        CGRect(x: 1512, y: 25, width: 1707, height: 1415),
        CGRect(x: 1512, y: 25, width: 853, height: 1415),
        CGRect(x: 0, y: 25, width: 756, height: 957),
    ]
    while !expected.isEmpty {
        let placement = press(.edge(.left), from: window)
        #expect(placement.frame == expected.removeFirst())
        window = placement.frame
    }
}

@Test func rightTopAndBottomAnchorToTheirEdges() {
    let window = CGRect(x: 100, y: 100, width: 300, height: 300)
    #expect(press(.edge(.right), from: window).frame == CGRect(x: 756, y: 25, width: 756, height: 957))
    #expect(press(.edge(.top), from: window).frame == CGRect(x: 0, y: 25, width: 1512, height: 479))
    #expect(press(.edge(.bottom), from: window).frame == CGRect(x: 0, y: 503, width: 1512, height: 479))

    let rightTwoThirds = press(.edge(.right), from: CGRect(x: 756, y: 25, width: 756, height: 957)).frame
    #expect(rightTwoThirds == CGRect(x: 504, y: 25, width: 1008, height: 957))
    #expect(rightTwoThirds.maxX == laptop.maxX)
}

@Test func cornerMovesToSameCornerOfNextDisplay() {
    let window = CGRect(x: 300, y: 300, width: 400, height: 400)
    let first = press(.corner(.topLeft), from: window)
    #expect(first.frame == CGRect(x: 0, y: 25, width: 756, height: 479))

    let second = press(.corner(.topLeft), from: first.frame)
    #expect(second.frame == CGRect(x: 1512, y: 25, width: 1280, height: 708))

    let third = press(.corner(.topLeft), from: second.frame)
    #expect(third.frame == first.frame)

    #expect(press(.corner(.bottomRight), from: window).frame == CGRect(x: 756, y: 503, width: 756, height: 479))
}

@Test func fillTakesWholeDisplayThenMovesToNextDisplay() {
    let window = CGRect(x: 300, y: 300, width: 400, height: 400)
    let first = press(.fill, from: window)
    #expect(first.frame == laptop)

    let second = press(.fill, from: first.frame)
    #expect(second.frame == external)

    let third = press(.fill, from: second.frame)
    #expect(third.frame == laptop)

    let filledExternal = press(.fill, from: CGRect(x: 1600, y: 100, width: 500, height: 500))
    #expect(filledExternal.frame == external)
}

@Test func switchingShortcutStartsAtHalfOnCurrentDisplay() {
    let leftHalfOnExternal = CGRect(x: 1512, y: 25, width: 1280, height: 1415)
    let placement = press(.edge(.right), from: leftHalfOnExternal)
    #expect(placement.screen == external)
    #expect(placement.step == 0)
}

@Test func previousPlacementAdvancesWhenWindowCouldNotTakeExactSize() {
    // A terminal that snapped to its character grid after we asked for ⅔.
    let asked = Placement(action: .edge(.left), step: 1, screen: laptop)
    let actual = CGRect(x: 0, y: 25, width: 1001, height: 950)

    #expect(press(.edge(.left), from: actual).step == 0)
    let next = press(.edge(.left), from: actual, previous: asked)
    #expect(next.step == 2)
    #expect(next.screen == laptop)
}

@Test func singleDisplayWrapsAround() {
    let third = Layout.frame(for: .edge(.left), step: 2, in: laptop)
    let placement = Planner.next(action: .edge(.left), window: third, screens: [laptop])
    #expect(placement == Placement(action: .edge(.left), step: 0, screen: laptop))
}

@Test func screenIndexPrefersLargestOverlapThenNearest() {
    let mostlyExternal = CGRect(x: 1400, y: 100, width: 800, height: 600)
    #expect(Planner.screenIndex(for: mostlyExternal, in: screens) == 1)

    let offScreen = CGRect(x: -900, y: 100, width: 400, height: 400)
    #expect(Planner.screenIndex(for: offScreen, in: screens) == 0)
}
