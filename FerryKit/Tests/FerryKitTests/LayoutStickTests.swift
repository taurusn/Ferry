import Foundation
import Testing
@testable import FerryKit

@Suite("Layout sticks and tilt")
struct LayoutStickTests {
    static func at(_ degrees: Double, _ r: Double = 1) -> StickVector {
        StickVector(x: r * cos(degrees * .pi / 180), y: r * sin(degrees * .pi / 180))
    }

    @Test func deadZoneHoldsNothing() {
        #expect(StickMapper.directions(StickVector(x: 0.1, y: 0.1), deadZone: 0.2, mode: .eight).isEmpty)
        #expect(StickMapper.strength(StickVector(x: 0.2, y: 0), deadZone: 0.2) == 0)
        #expect(abs(StickMapper.strength(StickVector(x: 0.6, y: 0), deadZone: 0.2) - 0.5) < 1e-9)
        #expect(StickMapper.strength(StickVector(x: 3, y: 0), deadZone: 0.2) == 1)
    }

    @Test func eightWayPressesDiagonals() {
        let cases: [(Double, Set<StickDirection>)] = [
            (0, [.right]), (45, [.up, .right]), (90, [.up]), (135, [.up, .left]),
            (180, [.left]), (225, [.down, .left]), (270, [.down]), (315, [.down, .right]),
            (20, [.right]), (25, [.up, .right]), (359, [.right]),
        ]
        for (deg, want) in cases {
            #expect(StickMapper.directions(Self.at(deg), deadZone: 0.2, mode: .eight) == want, "\(deg) degrees")
        }
    }

    @Test func fourWayPressesOneKey() {
        let cases: [(Double, Set<StickDirection>)] = [(0, [.right]), (44, [.right]), (46, [.up]), (135, [.left]), (226, [.down]), (316, [.right])]
        for (deg, want) in cases {
            #expect(StickMapper.directions(Self.at(deg), deadZone: 0.2, mode: .four) == want, "\(deg) degrees")
        }
    }

    @Test func hysteresisStopsFlicker() {
        // Just past the 22.5 degree boundary, a stick that was holding right keeps holding right.
        #expect(StickMapper.directions(Self.at(26), deadZone: 0.2, mode: .eight, previous: [.right]) == [.right])
        #expect(StickMapper.directions(Self.at(26), deadZone: 0.2, mode: .eight) == [.up, .right])
        // Far past it, the new sector wins.
        #expect(StickMapper.directions(Self.at(35), deadZone: 0.2, mode: .eight, previous: [.right]) == [.up, .right])
    }

    @Test func keysFollowTheConfig() {
        let (dirs, keys) = StickMapper.keys(Self.at(135), config: StickConfig(keys: .wasd))
        #expect(dirs == [.up, .left])
        #expect(keys == [KeyCode.w, KeyCode.a])
        let (_, arrows) = StickMapper.keys(Self.at(270), config: StickConfig(keys: .arrows, directions: .four))
        #expect(arrows == [KeyCode.down])
    }

    @Test func pointerVelocityScalesWithDeflection() {
        #expect(StickMapper.pointerVelocity(StickVector(x: 0.1, y: 0), deadZone: 0.2, speed: 1) == (0, 0))
        let full = StickMapper.pointerVelocity(StickVector(x: 0, y: 1), deadZone: 0.2, speed: 1)
        #expect(abs(full.dx) < 1e-9 && abs(full.dy + 1400) < 1e-9, "stick up moves the pointer up the screen")
        let half = StickMapper.pointerVelocity(StickVector(x: 0.6, y: 0), deadZone: 0.2, speed: 2)
        #expect(abs(half.dx - 1400 * 2 * 0.25) < 1e-9)
    }

    @Test func tiltFlatAndUpright() {
        // Flat on a table, tipping the right edge down by 15 degrees, with full travel at 30 degrees.
        let flat = ScreenGravity(x: 0, y: 0, z: -1)
        let s = sin(15 * Double.pi / 180), c = cos(15 * Double.pi / 180)
        let right = TiltMapper.vector(ScreenGravity(x: s, y: 0, z: -c), reference: flat, fullTiltDegrees: 30)
        #expect(abs(right.x - 0.5) < 1e-9 && abs(right.y) < 1e-9)
        // Tipping the top edge away.
        let forward = TiltMapper.vector(ScreenGravity(x: 0, y: s, z: -c), reference: flat, fullTiltDegrees: 30)
        #expect(abs(forward.y - 0.5) < 1e-9 && abs(forward.x) < 1e-9)
        // Upright like a steering wheel, turned clockwise.
        let upright = ScreenGravity(x: 0, y: -1, z: 0)
        let wheel = TiltMapper.vector(ScreenGravity(x: s, y: -c, z: 0), reference: upright, fullTiltDegrees: 30)
        #expect(abs(wheel.x - 0.5) < 1e-9 && abs(wheel.y) < 1e-9)
        // Past full travel it stays on the unit circle.
        #expect(TiltMapper.vector(ScreenGravity(x: 1, y: 0, z: 0), reference: flat, fullTiltDegrees: 20).magnitude <= 1 + 1e-12)
        // At the reference, nothing.
        #expect(TiltMapper.vector(upright, reference: upright, fullTiltDegrees: 30) == .zero)
    }

    @Test func sensitivityNarrowsTheTilt() {
        #expect(StickConfig(sensitivity: 0).fullTiltDegrees == 45)
        #expect(StickConfig(sensitivity: 1).fullTiltDegrees == 10)
    }
}
