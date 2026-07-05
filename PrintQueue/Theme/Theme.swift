import SwiftUI

enum Theme {
    static let bg = Color(red: 0.059, green: 0.059, blue: 0.102)
    static let bgRaised = Color(red: 0.082, green: 0.082, blue: 0.122)
    static let surface = Color.white.opacity(0.03)
    static let surfaceHover = Color.white.opacity(0.06)
    static let border = Color.white.opacity(0.06)
    static let borderStrong = Color.white.opacity(0.12)
    static let text = Color(red: 0.886, green: 0.910, blue: 0.941)
    static let textSecondary = Color(red: 0.580, green: 0.639, blue: 0.722)
    static let textMuted = Color(red: 0.392, green: 0.455, blue: 0.545)
    static let textDim = Color(red: 0.278, green: 0.333, blue: 0.412)

    static let blue = Color(red: 0.231, green: 0.510, blue: 0.965)
    static let purple = Color(red: 0.545, green: 0.361, blue: 0.965)
    static let green = Color(red: 0.063, green: 0.725, blue: 0.506)
    static let amber = Color(red: 0.961, green: 0.620, blue: 0.043)
    static let red = Color(red: 0.937, green: 0.267, blue: 0.267)
    static let pink = Color(red: 0.925, green: 0.282, blue: 0.600)
    static let teal = Color(red: 0.078, green: 0.722, blue: 0.651)

    static func statusColor(_ status: ProjectStatus) -> Color {
        switch status {
        case .queued: return amber
        case .printing: return blue
        case .done: return green
        case .failed: return red
        }
    }

    static func printerStateColor(_ state: String) -> Color {
        switch state.uppercased() {
        case "PRINTING": return blue
        case "PAUSED": return amber
        case "READY", "IDLE": return green
        case "ERROR", "STOPPED", "ATTENTION": return red
        case "BUSY": return purple
        default: return textMuted
        }
    }
}

enum Mono {
    static func regular(_ size: CGFloat) -> Font { .system(size: size, weight: .regular, design: .monospaced) }
    static func medium(_ size: CGFloat) -> Font { .system(size: size, weight: .medium, design: .monospaced) }
    static func semibold(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .monospaced) }
    static func bold(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .monospaced) }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        var rgb: UInt64 = 0
        Scanner(string: s).scanHexInt64(&rgb)
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }

    var hex: String {
        #if canImport(UIKit)
            let ui = UIColor(self)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            ui.getRed(&r, green: &g, blue: &b, alpha: &a)
            return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        #else
            return "#000000"
        #endif
    }

    func contrasting() -> Color {
        #if canImport(UIKit)
            let ui = UIColor(self)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            ui.getRed(&r, green: &g, blue: &b, alpha: &a)
            let yiq = (r * 299 + g * 587 + b * 114) / 1000
            return yiq >= 0.5 ? Theme.bg : Theme.text
        #else
            return Theme.text
        #endif
    }
}

struct PQLabel: View {
    let text: String
    var color: Color = Theme.textMuted
    var body: some View {
        Text(text.uppercased())
            .font(Mono.semibold(9))
            .tracking(2)
            .foregroundStyle(color)
    }
}

struct PQBadge: View {
    let text: String
    var color: Color = Theme.textMuted
    var body: some View {
        Text(text.uppercased())
            .font(Mono.bold(9))
            .tracking(1.5)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.1))
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(color.opacity(0.2), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

struct PQChip: View {
    let text: String
    var color: Color = Theme.textSecondary
    var icon: String? = nil
    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 9, weight: .semibold)) }
            Text(text).font(Mono.medium(10))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Color.white.opacity(0.04))
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

struct StatusDot: View {
    let color: Color
    var pulse: Bool = false
    var size: CGFloat = 8
    @State private var animating = false
    var body: some View {
        ZStack {
            if pulse {
                Circle().fill(color.opacity(0.3))
                    .frame(width: size * 2, height: size * 2)
                    .scaleEffect(animating ? 1.4 : 0.8)
                    .opacity(animating ? 0 : 1)
                    .animation(.easeOut(duration: 1.4).repeatForever(autoreverses: false), value: animating)
            }
            Circle().fill(color).frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .onAppear { animating = pulse }
    }
}

struct ProgressBarView: View {
    let value: Double
    var max: Double = 100
    var color: Color = Theme.blue
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.06))
                RoundedRectangle(cornerRadius: 2).fill(color)
                    .frame(width: geo.size.width * CGFloat(min(1, value / max)))
                    .animation(.easeOut(duration: 0.6), value: value)
            }
        }
        .frame(height: height)
    }
}
