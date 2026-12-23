import SwiftUI
import UIKit

enum HolidayAppearance: String, CaseIterable {
    case calendar, off, snow, night

    var colorScheme: ColorScheme? {
        switch self {
        case .calendar, .off: nil
        case .snow: .light
        case .night: .dark
        }
    }

    var colors: [UInt32] {
        switch self {
        case .calendar, .off: []
        case .snow: [0xF4F8FC, 0x12605C, 0x92510C]
        case .night: [0x0D1726, 0x77DFCC, 0xFFD18D]
        }
    }

    func showLights(now: Date, calendar: Calendar = .autoupdatingCurrent, baseIsAutomatic: Bool = true) -> Bool {
        switch self {
        case .off: return false
        case .snow, .night: return true
        case .calendar:
            let date = calendar.dateComponents([.year, .month, .day], from: now)
            guard let year = date.year, let month = date.month, let day = date.day else { return false }
            let ordinal = year * 10_000 + month * 100 + day
            return baseIsAutomatic && (20261222..<20270108).contains(ordinal)
        }
    }
}

/// A string of coloured bulbs across the top of the main screen. The bulbs glow in turn and sway a little.
struct HolidayLights: View {
    var appearance: HolidayAppearance
    var baseIsAutomatic = true
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var now = Date()
    @State private var clockChange = 0

    private static let bulbs: [UInt32] = [0xFF4B3E, 0xFFC93C, 0x2FD17A, 0x3AA8FF, 0xFF7BD0]

    var body: some View {
        Group {
            if appearance.showLights(now: now, baseIsAutomatic: baseIsAutomatic) {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
                    let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                    Canvas { context, size in Self.draw(context, size, time) }
                }
                .frame(height: 54)
                .frame(maxWidth: .infinity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .modifier(HolidayClock(now: $now, clockChange: $clockChange))
    }

    private static func draw(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        let swags = max(2, Int((size.width / 190).rounded()))
        let span = size.width / CGFloat(swags)
        // Every swag dips and rises on its own beat, and its lowest point drifts from side to side.
        func height(_ x: CGFloat) -> CGFloat {
            let swag = min(swags - 1, Int(x / span))
            let part = min(1, max(0, x / span - CGFloat(swag)))
            let beat = time * 1.7 + Double(swag) * 2.1
            let sag = 16 + 6 * sin(beat)
            let drift = 1 + 0.35 * sin(beat * 0.6) * Double(2 * part - 1)
            return 3 + sag * 4 * part * (1 - part) * drift
        }
        var cable = Path()
        cable.move(to: CGPoint(x: 0, y: height(0)))
        for x in stride(from: CGFloat(3), through: size.width, by: 3) { cable.addLine(to: CGPoint(x: x, y: height(x))) }
        context.stroke(cable, with: .color(Color(holidayHex: 0x2F6B4C)), lineWidth: 1.8)

        let count = swags * 5
        for index in 0..<count {
            let x = (CGFloat(index) + 0.5) * size.width / CGFloat(count)
            let color = Color(holidayHex: bulbs[index % bulbs.count])
            let light = brightness(index, time)
            var bulb = context
            bulb.translateBy(x: x, y: height(x))
            bulb.rotate(by: .degrees(15 * sin(time * 2.1 + Double(index) * 0.7)))
            let halo = CGRect(x: -16, y: -5, width: 32, height: 32)
            bulb.fill(Path(ellipseIn: halo), with: .radialGradient(
                Gradient(colors: [color.opacity(0.75 * light), color.opacity(0)]),
                center: CGPoint(x: 0, y: 11), startRadius: 1, endRadius: 16))
            bulb.fill(Path(roundedRect: CGRect(x: -2.6, y: -1, width: 5.2, height: 5), cornerRadius: 1.2),
                      with: .color(Color(holidayHex: 0x2C4A3B)))
            var glass = Path()
            glass.move(to: CGPoint(x: -3.6, y: 4))
            glass.addLine(to: CGPoint(x: 3.6, y: 4))
            glass.addQuadCurve(to: CGPoint(x: 0, y: 17), control: CGPoint(x: 7.6, y: 11))
            glass.addQuadCurve(to: CGPoint(x: -3.6, y: 4), control: CGPoint(x: -7.6, y: 11))
            bulb.fill(glass, with: .color(color))
            bulb.fill(glass, with: .color(.black.opacity(0.5 * (1 - light))))
            bulb.fill(glass, with: .color(.white.opacity(0.3 * light)))
            bulb.fill(Path(ellipseIn: CGRect(x: -2.6, y: 6, width: 1.7, height: 4.6)), with: .color(.white.opacity(0.75)))
        }
    }

    /// Mostly a soft glow. Every few seconds the bulbs blink in alternation, then a light runs along the string.
    private static func brightness(_ index: Int, _ time: Double) -> Double {
        let soft = 0.72 + 0.28 * sin(time * 1.9 + Double(index) * 2.4)
        let moment = time.truncatingRemainder(dividingBy: 14)
        switch moment {
        case 4..<8:
            // One blink a second, with a quick fade instead of a hard flash.
            let side = index.isMultiple(of: 2) ? 1.0 : -1.0
            return 0.5 + 0.5 * max(-1, min(1, 2.2 * side * cos((moment - 4) * 2 * .pi)))
        case 11..<14:
            let place = (moment * 6 - Double(index)).truncatingRemainder(dividingBy: 5)
            return max(0.08, 1 - 0.45 * place)
        default:
            return soft
        }
    }
}

/// Snow over the whole app. It never takes touches, stops with Reduce Motion and in Low Power Mode.
struct HolidaySnowfall: View {
    var appearance: HolidayAppearance
    var baseIsAutomatic = true
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var now = Date()
    @State private var clockChange = 0

    private struct Flake {
        let x, start, depth, speed, sway, phase, spin: Double
    }

    // A fixed sequence keeps every flake on its own path without storing state between frames.
    private static let flakes: [Flake] = {
        var seed: UInt64 = 0x2027_0101
        func next() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 33) / Double(UInt64(1) << 31)
        }
        return (0..<70).map { _ in
            let depth = next()
            return Flake(x: next(), start: next(), depth: depth, speed: 16 + depth * 34,
                         sway: 6 + next() * 16, phase: next() * 6.28, spin: next() - 0.5)
        }
    }()

    var body: some View {
        Group {
            if appearance.showLights(now: now, baseIsAutomatic: baseIsAutomatic), !reduceMotion,
               !ProcessInfo.processInfo.isLowPowerModeEnabled {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: scenePhase != .active)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    let tint = scheme == .dark ? Color.white : Color(holidayHex: 0x6F9ECC)
                    Canvas { context, size in Self.draw(context, size, time, tint) }
                }
                .ignoresSafeArea()
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .modifier(HolidayClock(now: $now, clockChange: $clockChange))
    }

    private static func draw(_ context: GraphicsContext, _ size: CGSize, _ time: Double, _ tint: Color) {
        let visible = min(flakes.count, max(26, Int(size.width / 12)))
        for flake in flakes.prefix(visible) {
            let travel = Double(size.height) + 30
            let y = (flake.start * travel + time * flake.speed).truncatingRemainder(dividingBy: travel) - 15
            let x = flake.x * Double(size.width) + sin(time * 0.7 + flake.phase) * flake.sway
            let radius = 1.2 + flake.depth * 2.4
            let color = tint.opacity(0.22 + flake.depth * 0.4)
            guard flake.depth > 0.68 else {
                context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                             with: .color(color))
                continue
            }
            var crystal = Path()
            let arm = radius * 1.9
            for index in 0..<6 {
                let angle = Double(index) * .pi / 3 + time * flake.spin
                let (dx, dy) = (cos(angle), sin(angle))
                crystal.move(to: CGPoint(x: x, y: y))
                crystal.addLine(to: CGPoint(x: x + dx * arm, y: y + dy * arm))
                for side in [-0.6, 0.6] {
                    crystal.move(to: CGPoint(x: x + dx * arm * 0.55, y: y + dy * arm * 0.55))
                    crystal.addLine(to: CGPoint(x: x + dx * arm * 0.55 + cos(angle + side) * arm * 0.38,
                                                y: y + dy * arm * 0.55 + sin(angle + side) * arm * 0.38))
                }
            }
            context.stroke(crystal, with: .color(color), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
        }
    }
}

/// Re-reads the date at midnight, after a clock change and when the app returns.
struct HolidayClock: ViewModifier {
    @Binding var now: Date
    @Binding var clockChange: Int
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, phase in if phase == .active { clockChange += 1 } }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                clockChange += 1
            }
            .task(id: clockChange) {
                now = Date()
                guard let nextMidnight = Calendar.autoupdatingCurrent.dateInterval(of: .day, for: now)?.end else { return }
                do {
                    try await Task.sleep(for: .seconds(max(0, nextMidnight.timeIntervalSince(now))))
                    now = Date()
                    clockChange += 1
                } catch {
                    // The view disappeared or the calendar changed before midnight.
                }
            }
    }
}

extension Color {
    init(holidayHex hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255,
                  green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

struct HolidayAppIconPicker: View {
    private static let holidayIcon = "NewYearLights"
    var russian = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var currentIcon: String?
    @State private var inFlight = false
    @State private var errorMessage: String?

    var body: some View {
        if UIApplication.shared.supportsAlternateIcons {
            VStack(alignment: .leading, spacing: 10) {
                Text(russian ? "Иконка приложения" : "App Icon").font(.headline)
                HStack(alignment: .top, spacing: 16) {
                    option(russian ? "Обычная" : "Standard", preview: "StandardIconPreview", icon: nil)
                    option(russian ? "Новогодняя" : "New Year Lights", preview: "NewYearIconPreview", icon: Self.holidayIcon)
                }
                if let errorMessage {
                    Text(errorMessage).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .onAppear(perform: refresh)
            .onChange(of: scenePhase) { _, phase in if phase == .active { refresh() } }
        }
    }

    private func option(_ title: String, preview: String, icon: String?) -> some View {
        Button { select(icon) } label: {
            VStack(spacing: 5) {
                Image(preview)
                    .resizable()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                Text(title).font(.caption)
                Image(systemName: currentIcon == icon ? "checkmark.circle.fill" : "circle")
                    .accessibilityHidden(true)
            }
            .frame(minWidth: 70)
        }
        .buttonStyle(.plain)
        .disabled(inFlight)
        .accessibilityAddTraits(currentIcon == icon ? .isSelected : [])
        .accessibilityIdentifier(icon == nil ? "app-icon-standard" : "app-icon-new-year")
    }

    private func refresh() {
        currentIcon = UIApplication.shared.alternateIconName
    }

    private func select(_ icon: String?) {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons, application.alternateIconName != icon, !inFlight else { return }
        inFlight = true
        errorMessage = nil
        Task { @MainActor in
            defer {
                refresh()
                inFlight = false
            }
            do { try await application.setAlternateIconName(icon) }
            catch {
                errorMessage = russian ? "Не удалось изменить иконку. Попробуйте ещё раз." : "The app icon could not be changed. Try again."
            }
        }
    }
}
