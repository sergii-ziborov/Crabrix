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

struct HolidayLights: View {
    var appearance: HolidayAppearance
    var baseIsAutomatic = true
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var now = Date()
    @State private var clockChange = 0

    var body: some View {
        Group {
            if appearance.showLights(now: now, baseIsAutomatic: baseIsAutomatic) {
                Canvas { context, size in
                    let cable = Path { path in
                        path.move(to: CGPoint(x: 0, y: 1))
                        path.addQuadCurve(to: CGPoint(x: size.width, y: 1),
                                          control: CGPoint(x: size.width / 2, y: 16))
                    }
                    context.stroke(cable, with: .color(Color(holidayHex: 0x996930)), lineWidth: 0.8)
                    for index in 1...9 {
                        let fraction = CGFloat(index) / 10
                        let dot = CGPoint(x: fraction * size.width, y: 1 + 30 * fraction * (1 - fraction))
                        let bulb = CGRect(x: dot.x - 1.75, y: dot.y - 1.75, width: 3.5, height: 3.5)
                        if contrast != .increased {
                            context.fill(Path(ellipseIn: bulb.insetBy(dx: -2, dy: -2)),
                                         with: .color(Color(holidayHex: 0xFFBE6B).opacity(0.19)))
                        }
                        context.fill(Path(ellipseIn: bulb), with: .color(Color(holidayHex: 0xD8872C)))
                    }
                }
                .frame(height: 13)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { clockChange += 1 }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            clockChange += 1
        }
        .task(id: clockChange) {
            now = Date()
            let calendar = Calendar.autoupdatingCurrent
            guard let nextMidnight = calendar.dateInterval(of: .day, for: now)?.end else { return }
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
