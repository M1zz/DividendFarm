import SwiftUI
import UIKit
import CoreText

// MARK: - Fonts

/// Galmuri (SIL OFL 1.1, see Fonts/Galmuri-OFL-LICENSE.txt), a Korean pixel font.
enum PixelFont {
    static let regular = "Galmuri11-Regular"
    static let bold = "Galmuri11-Bold"
    static let mono = "GalmuriMono11-Regular"

    /// Registers the bundled fonts for this process. Safe to call more than once.
    static func register() {
        for file in ["Galmuri11", "Galmuri11-Bold", "GalmuriMono11"] {
            guard UIFont(name: file == "Galmuri11" ? regular : (file == "Galmuri11-Bold" ? bold : mono), size: 12) == nil,
                  let url = Bundle.main.url(forResource: file, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        let body = UIFont(name: regular, size: 17) ?? .systemFont(ofSize: 17)
        let title = UIFont(name: bold, size: 18) ?? .boldSystemFont(ofSize: 18)
        UINavigationBar.appearance().titleTextAttributes = [.font: title]
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: body], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: body], for: .normal)
    }
}

extension Font {
    /// Pixel text. Scales with Dynamic Type; never smaller than body size.
    static func px(_ size: CGFloat = 17, bold: Bool = false) -> Font {
        .custom(bold ? PixelFont.bold : PixelFont.regular, size: max(17, size), relativeTo: .body)
    }

    /// Fixed-width digits for prices and amounts.
    static func pxMono(_ size: CGFloat = 17) -> Font {
        .custom(PixelFont.mono, size: max(17, size), relativeTo: .body)
    }

    static var pxTitle: Font { px(22, bold: true) }
    static var pxHeadline: Font { px(19, bold: true) }
}

/// Korean market colors: up = red, down = blue.
enum MarketColor {
    static let up = Color(hex: 0xD33A3A)
    static let down = Color(hex: 0x2F66C7)
    static let flat = Palette.outline.opacity(0.6)

    static func of(_ change: Double) -> Color { change > 0.00005 ? up : (change < -0.00005 ? down : flat) }

    static func signed(_ change: Double) -> String {
        (change > 0 ? "▲" : (change < 0 ? "▼" : "")) + Fmt.percent(abs(change))
    }
}

// MARK: - Screen chrome

struct PixelBarButton {
    var title: String
    var enabled = true
    var destructive = false
    var action: () -> Void
}

/// A full pixel page: a wooden title bar with optional left/right buttons over a paper background.
/// Hides the system navigation bar so nothing looks like stock iOS.
struct PixelScreen<Content: View>: View {
    let title: String
    var leading: PixelBarButton?
    var trailing: PixelBarButton?
    var scrolls = true
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                if scrolls {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) { content }
                            .padding(16)
                            .padding(.bottom, 24)
                            .frame(maxWidth: 720)
                            .frame(maxWidth: .infinity)
                    }
                    .scrollDismissesKeyboard(.interactively)
                } else {
                    content
                }
            }
        }
        .background(PaperBackground().ignoresSafeArea())
        .foregroundStyle(Palette.outline)
        .font(.px())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        ZStack {
            Text(title)
                .font(.pxHeadline)
                .foregroundStyle(Palette.cream)
                .lineLimit(1)
                .padding(.horizontal, 90)
            HStack {
                if let leading { barButton(leading, filled: false) }
                Spacer()
                if let trailing { barButton(trailing, filled: true) }
            }
            .padding(.horizontal, 10)
        }
        .frame(height: 52)
        .frame(maxWidth: .infinity)
        .background(Palette.wood)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.outline).frame(height: 3) }
        .overlay(alignment: .top) { Rectangle().fill(Palette.cream.opacity(0.25)).frame(height: 2) }
    }

    private func barButton(_ b: PixelBarButton, filled: Bool) -> some View {
        Button(action: b.action) {
            Text(b.title)
                .font(.px(17, bold: true))
                .foregroundStyle(b.destructive ? MarketColor.up : Palette.outline)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(filled ? Palette.yellow : Palette.cream)
                .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
                .opacity(b.enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!b.enabled)
    }
}

/// Paper with a faint pixel checker, the backdrop of every pixel screen.
struct PaperBackground: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.paper))
            let cell: CGFloat = 8
            let dot = Palette.outline.opacity(0.05)
            var y: CGFloat = 0
            var row = 0
            while y < size.height {
                var x: CGFloat = row.isMultiple(of: 2) ? 0 : cell
                while x < size.width {
                    ctx.fill(Path(CGRect(x: x, y: y, width: 2, height: 2)), with: .color(dot))
                    x += cell * 2
                }
                y += cell
                row += 1
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Sections and rows

struct PixelSection<Content: View>: View {
    var title: String?
    var footer: String?
    var fill: Color = Palette.cream
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(.px(17, bold: true))
                    .foregroundStyle(Palette.cream)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Palette.wood)
                    .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
            }
            VStack(alignment: .leading, spacing: 12) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(fill)
                .pixelBorder(3, shadow: 3)
            if let footer {
                Text(footer)
                    .font(.px())
                    .foregroundStyle(Palette.outline.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .padding(.top, 2)
            }
        }
    }
}

/// Dashed pixel divider.
struct PixelDivider: View {
    var body: some View {
        Canvas { ctx, size in
            var x: CGFloat = 0
            while x < size.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: 4, height: 2)), with: .color(Palette.outline.opacity(0.25)))
                x += 8
            }
        }
        .frame(height: 2)
        .accessibilityHidden(true)
    }
}

struct PixelRow: View {
    let label: String
    let value: String
    var valueColor: Color = Palette.outline

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).foregroundStyle(Palette.outline.opacity(0.8))
            Spacer(minLength: 8)
            Text(value)
                .font(.pxMono())
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Inputs

private struct PixelFieldBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.85))
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
            .overlay(alignment: .topLeading) {
                // Inset shadow on the top-left edges.
                VStack(spacing: 0) {
                    Rectangle().fill(Palette.outline.opacity(0.18)).frame(height: 2)
                    Spacer()
                }
                .padding(2)
                .allowsHitTesting(false)
            }
    }
}

extension View {
    func pixelField() -> some View { modifier(PixelFieldBox()) }
}

struct PixelTextField: View {
    let label: String
    @Binding var text: String
    var prompt = ""
    var capitalization: TextInputAutocapitalization = .sentences

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
            TextField(prompt, text: $text)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
                .pixelField()
        }
    }
}

struct PixelNumberField: View {
    let label: String
    @Binding var value: Double
    var suffix: String?
    var integer = false

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                TextField("0", value: $value, format: .number)
                    .keyboardType(integer ? .numberPad : .decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.pxMono())
                if let suffix { Text(suffix).foregroundStyle(Palette.outline.opacity(0.7)) }
            }
            .frame(maxWidth: 190)
            .pixelField()
        }
    }
}

struct PixelToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Rectangle()
                        .fill(configuration.isOn ? Palette.leaf : Palette.shade)
                        .frame(width: 54, height: 28)
                        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
                    Rectangle()
                        .fill(Palette.cream)
                        .frame(width: 22, height: 22)
                        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
                        .padding(3)
                }
                .animation(.easeOut(duration: 0.12), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "켬" : "끔")
    }
}

/// − value + in pixel boxes.
struct PixelStepper: View {
    let label: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double = 1
    var format: (Double) -> String = { Fmt.units($0) }

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
            Spacer(minLength: 6)
            box("−") { value = max(range.lowerBound, value - step) }
                .disabled(value <= range.lowerBound)
            Text(format(value))
                .font(.pxMono())
                .frame(minWidth: 64)
            box("+") { value = min(range.upperBound, value + step) }
                .disabled(value >= range.upperBound)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(range.upperBound, value + step)
            case .decrement: value = max(range.lowerBound, value - step)
            @unknown default: break
            }
        }
    }

    private func box(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(symbol)
                .font(.px(20, bold: true))
                .frame(width: 40, height: 36)
                .background(Palette.yellow)
                .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

/// Segmented choice in pixel boxes.
struct PixelSegmented<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                let on = option.0 == selection
                Button { selection = option.0 } label: {
                    Text(option.1)
                        .font(.px(17, bold: on))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(on ? Palette.cream : Palette.outline)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(on ? Palette.wood : Palette.cream)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                if index < options.count - 1 {
                    Rectangle().fill(Palette.outline).frame(width: 2)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
    }
}

/// A menu picker whose label is a pixel field.
struct PixelMenuPicker<T: Hashable>: View {
    let label: String
    @Binding var selection: T
    let options: [(T, String)]

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
            Spacer(minLength: 8)
            Menu {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    Button(option.1) { selection = option.0 }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(options.first { $0.0 == selection }?.1 ?? "")
                        .lineLimit(1)
                    Text("▼").font(.px(17))
                }
                .foregroundStyle(Palette.outline)
                .pixelField()
            }
        }
    }
}

struct PixelDateField: View {
    let label: String
    @Binding var date: Date

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            DatePicker(label, selection: $date, displayedComponents: .date)
                .labelsHidden()
                .tint(Palette.orange)
        }
    }
}

struct PixelChip: View {
    let text: String
    var fill: Color = Palette.cream
    var ink: Color = Palette.outline

    var body: some View {
        Text(text)
            .font(.px())
            .foregroundStyle(ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(fill)
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
    }
}

// MARK: - Confirm dialog

private struct PixelConfirm: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let message: String
    let confirmTitle: String
    let action: () -> Void

    func body(content: Content) -> some View {
        content.overlay {
            if isPresented {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                        .onTapGesture { isPresented = false }
                    VStack(alignment: .leading, spacing: 14) {
                        Text(title).font(.pxHeadline)
                        Text(message).font(.px())
                        HStack(spacing: 12) {
                            Button("취소") { isPresented = false }
                                .buttonStyle(PixelButtonStyle(color: Palette.cream))
                            Button(confirmTitle) {
                                isPresented = false
                                action()
                            }
                            .buttonStyle(PixelButtonStyle(color: Palette.pink))
                        }
                    }
                    .foregroundStyle(Palette.outline)
                    .padding(18)
                    .frame(maxWidth: 380)
                    .background(Palette.cream)
                    .pixelBorder()
                    .padding(24)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: isPresented)
    }
}

extension View {
    /// A pixel-styled replacement for `confirmationDialog`.
    func pixelConfirm(isPresented: Binding<Bool>, title: String, message: String,
                      confirmTitle: String, action: @escaping () -> Void) -> some View {
        modifier(PixelConfirm(isPresented: isPresented, title: title, message: message,
                              confirmTitle: confirmTitle, action: action))
    }
}

// MARK: - Charts

/// Everything is snapped to a coarse pixel grid so charts match the rest of the art.
private struct PixelGrid {
    let p: CGFloat
    let size: CGSize
    var cols: Int { Int(size.width / p) }
    var rows: Int { Int(size.height / p) }

    func cell(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1) -> CGRect {
        CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: CGFloat(w) * p, height: CGFloat(h) * p)
    }
}

struct PixelChartLine {
    var values: [Double]
    var color: Color
    var dashed = false
}

/// Pixel line chart with optional reference lines and min/max labels.
struct PixelLineChart: View {
    var lines: [PixelChartLine]
    var reference: [(value: Double, color: Color)] = []
    var fillFirst = true
    var height: CGFloat = 180
    var pixel: CGFloat = 3
    var format: (Double) -> String = { Fmt.krwShort($0) }

    private var bounds: (lo: Double, hi: Double) {
        let all = lines.flatMap(\.values) + reference.map(\.value)
        guard let lo = all.min(), let hi = all.max() else { return (0, 1) }
        let pad = max((hi - lo) * 0.08, abs(hi) * 0.01, 1e-9)
        return (lo - pad, hi + pad)
    }

    var body: some View {
        let b = bounds
        VStack(alignment: .leading, spacing: 4) {
            Text(format(b.hi)).font(.pxMono()).foregroundStyle(Palette.outline.opacity(0.6))
            Canvas { ctx, size in
                let g = PixelGrid(p: pixel, size: size)
                guard g.cols > 2, g.rows > 2 else { return }
                func row(_ v: Double) -> Int {
                    let t = (v - b.lo) / max(1e-9, b.hi - b.lo)
                    return max(0, min(g.rows - 1, Int((1 - t) * Double(g.rows - 1))))
                }
                // Grid dots
                for y in stride(from: 0, to: g.rows, by: 6) {
                    for x in stride(from: 0, to: g.cols, by: 4) {
                        ctx.fill(Path(g.cell(x, y)), with: .color(Palette.outline.opacity(0.07)))
                    }
                }
                for r in reference {
                    let y = row(r.value)
                    for x in stride(from: 0, to: g.cols, by: 3) { ctx.fill(Path(g.cell(x, y, 2, 1)), with: .color(r.color)) }
                }
                for (li, line) in lines.enumerated() where line.values.count > 1 {
                    let n = line.values.count
                    var prev: Int?
                    for x in 0..<g.cols {
                        let idx = min(n - 1, Int(Double(x) / Double(g.cols - 1) * Double(n - 1)))
                        let y = row(line.values[idx])
                        if li == 0 && fillFirst {
                            for yy in (y + 1)..<g.rows where (x + yy).isMultiple(of: 2) {
                                ctx.fill(Path(g.cell(x, yy)), with: .color(line.color.opacity(0.18)))
                            }
                        }
                        let from = min(prev ?? y, y), to = max(prev ?? y, y)
                        if !line.dashed || x % 4 < 2 {
                            ctx.fill(Path(g.cell(x, from, 1, to - from + 1)), with: .color(line.color))
                        }
                        prev = y
                    }
                }
            }
            .frame(height: height)
            .background(Color.white.opacity(0.5))
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
            Text(format(b.lo)).font(.pxMono()).foregroundStyle(Palette.outline.opacity(0.6))
        }
        .accessibilityElement()
        .accessibilityLabel("차트, 최저 \(format(b.lo)), 최고 \(format(b.hi))")
    }
}

/// Pixel candlestick chart (up = red, down = blue) with a moving average and reference lines.
struct PixelCandleChart: View {
    var candles: [Candle]
    var movingAverage = 20
    var reference: [(value: Double, color: Color)] = []
    var height: CGFloat = 220
    var pixel: CGFloat = 2

    var body: some View {
        let lo = (candles.map(\.l) + reference.map(\.value)).min() ?? 0
        let hi = (candles.map(\.h) + reference.map(\.value)).max() ?? 1
        let pad = max((hi - lo) * 0.06, hi * 0.005)
        let b = (lo: lo - pad, hi: hi + pad)
        VStack(alignment: .leading, spacing: 4) {
            Text(Fmt.krwShort(b.hi)).font(.pxMono()).foregroundStyle(Palette.outline.opacity(0.6))
            Canvas { ctx, size in
                let g = PixelGrid(p: pixel, size: size)
                guard g.cols > 4, g.rows > 4, !candles.isEmpty else { return }
                func row(_ v: Double) -> Int {
                    let t = (v - b.lo) / max(1e-9, b.hi - b.lo)
                    return max(0, min(g.rows - 1, Int((1 - t) * Double(g.rows - 1))))
                }
                for y in stride(from: 0, to: g.rows, by: 10) {
                    for x in stride(from: 0, to: g.cols, by: 6) {
                        ctx.fill(Path(g.cell(x, y)), with: .color(Palette.outline.opacity(0.07)))
                    }
                }
                for r in reference {
                    let y = row(r.value)
                    for x in stride(from: 0, to: g.cols, by: 4) { ctx.fill(Path(g.cell(x, y, 2, 1)), with: .color(r.color)) }
                }
                // Spread candles over the full width.
                let step = Double(g.cols) / Double(candles.count)
                let slot = max(1, Int(step))
                let body = max(1, slot - 1)
                let offset = 0
                func xOf(_ i: Int) -> Int { Int(Double(i) * step) }
                for (i, c) in candles.enumerated() {
                    let x0 = xOf(i)
                    let up = c.c >= c.o
                    let color = up ? MarketColor.up : MarketColor.down
                    let wickX = x0 + body / 2
                    ctx.fill(Path(g.cell(wickX, row(c.h), 1, row(c.l) - row(c.h) + 1)), with: .color(color))
                    let top = row(max(c.o, c.c)), bottom = row(min(c.o, c.c))
                    ctx.fill(Path(g.cell(x0, top, body, max(1, bottom - top + 1))), with: .color(color))
                }
                if movingAverage > 1, candles.count > movingAverage {
                    var prev: Int?
                    for i in (movingAverage - 1)..<candles.count {
                        let avg = candles[(i - movingAverage + 1)...i].reduce(0) { $0 + $1.c } / Double(movingAverage)
                        let y = row(avg)
                        let x = offset + xOf(i) + body / 2
                        let from = min(prev ?? y, y), to = max(prev ?? y, y)
                        ctx.fill(Path(g.cell(x, from, slot, to - from + 1)), with: .color(Palette.orange))
                        prev = y
                    }
                }
            }
            .frame(height: height)
            .background(Color.white.opacity(0.5))
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
            Text(Fmt.krwShort(b.lo)).font(.pxMono()).foregroundStyle(Palette.outline.opacity(0.6))
        }
        .accessibilityElement()
        .accessibilityLabel("캔들 차트 \(candles.count)개, 최저 \(Fmt.krw(lo)), 최고 \(Fmt.krw(hi))")
    }
}

/// Tiny pixel sparkline for quote rows.
struct PixelSparkline: View {
    var values: [Double]

    var body: some View {
        Canvas { ctx, size in
            let p: CGFloat = 2
            let g = PixelGrid(p: p, size: size)
            guard values.count > 1, g.cols > 1, g.rows > 1,
                  let lo = values.min(), let hi = values.max() else { return }
            let color = MarketColor.of((values.last ?? 0) - (values.first ?? 0))
            var prev: Int?
            for x in 0..<g.cols {
                let idx = min(values.count - 1, Int(Double(x) / Double(g.cols - 1) * Double(values.count - 1)))
                let t = hi > lo ? (values[idx] - lo) / (hi - lo) : 0.5
                let y = Int((1 - t) * Double(g.rows - 1))
                let from = min(prev ?? y, y), to = max(prev ?? y, y)
                ctx.fill(Path(g.cell(x, from, 1, to - from + 1)), with: .color(color))
                prev = y
            }
        }
        .frame(width: 64, height: 26)
        .accessibilityHidden(true)
    }
}

/// Pixel bar chart with a label under each bar.
struct PixelBarChart: View {
    var values: [Double]
    var labels: [String]
    var color: Color = Palette.yellowDark
    var height: CGFloat = 150

    var body: some View {
        let hi = max(values.max() ?? 0, 1)
        VStack(spacing: 4) {
            Canvas { ctx, size in
                let p: CGFloat = 3
                let g = PixelGrid(p: p, size: size)
                guard !values.isEmpty, g.cols > values.count else { return }
                let slot = g.cols / values.count
                let w = max(1, slot - 2)
                for (i, v) in values.enumerated() {
                    let h = Int((v / hi) * Double(g.rows - 1))
                    guard h > 0 else {
                        ctx.fill(Path(g.cell(i * slot + 1, g.rows - 1, w, 1)), with: .color(Palette.outline.opacity(0.2)))
                        continue
                    }
                    ctx.fill(Path(g.cell(i * slot + 1, g.rows - h, w, h)), with: .color(color))
                    ctx.fill(Path(g.cell(i * slot + 1, g.rows - h, w, 1)), with: .color(Palette.yellow))
                    ctx.fill(Path(g.cell(i * slot + 1 + w - 1, g.rows - h, 1, h)), with: .color(Palette.outline.opacity(0.35)))
                }
            }
            .frame(height: height)
            .background(Color.white.opacity(0.5))
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
            HStack(spacing: 0) {
                ForEach(Array(labels.enumerated()), id: \.offset) { i, label in
                    Text(i.isMultiple(of: 2) ? label : "")
                        .font(.px())
                        .foregroundStyle(Palette.outline.opacity(0.6))
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("막대 차트, 최고 \(Fmt.krw(hi))")
    }
}
