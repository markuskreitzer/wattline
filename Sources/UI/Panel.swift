import SwiftUI
import AppKit

extension Color {
    static let ink = Color(red: 0.104, green: 0.112, blue: 0.16)
    static let fg = Color(red: 0.84, green: 0.88, blue: 1)
    static let dim = Color(red: 0.63, green: 0.68, blue: 0.80)
    static let rule = Color(red: 0.215, green: 0.24, blue: 0.33)
    static let electric = Color(red: 0.49, green: 0.68, blue: 1)
    static let leaf = Color(red: 0.64, green: 0.87, blue: 0.46)
    static let orange = Color(red: 1, green: 0.66, blue: 0.42)
    static let violet = Color(red: 0.75, green: 0.62, blue: 1)
    static let coral = Color(red: 1, green: 0.48, blue: 0.58)
}

func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
    .system(size: size, weight: weight, design: .monospaced)
}
extension Snapshot {
    var tint: Color {
        if !ac && level <= 15 { return .coral }
        if draining && ac { return .orange }
        return filling ? .leaf : .electric
    }
    var symbol: String { filling ? "bolt.fill" : (ac ? "powerplug.fill" : "battery.50percent") }
}

enum Tab: String, CaseIterable {
    case power = "Power", health = "Health", adapter = "Charger"
}
enum Style: String, CaseIterable {
    case watts = "Percent and watts", time = "Percent and time", level = "Percent", icon = "Icon only"
}
enum Series: String, CaseIterable {
    case net = "Battery", load = "Mac use", watts = "Input"
    var key: KeyPath<Point, Double?> {
        switch self {
        case .net: return \.net;
        case .load: return \.load;
        case .watts: return \.watts
        }
    }
    var tint: Color {
        switch self {
        case .net: return .leaf;
        case .load: return .violet;
        case .watts: return .electric
        }
    }
    var icon: String {
        switch self {
        case .net: return "bolt.fill";
        case .load: return "laptopcomputer";
        case .watts: return "powerplug.fill"
        }
    }
}

final class Model: ObservableObject {
    @Published var reading: Snapshot?
    @Published var health = Health()
    @Published var tab = Tab.power
    @Published var series = Series.net
    @Published var seconds = 300
    @Published var style = Style(rawValue: UserDefaults.standard.string(forKey: "bar") ?? "") ?? .watts {
        didSet { UserDefaults.standard.set(style.rawValue, forKey: "bar"); updateBar?() }
    }
    var updateBar: (() -> Void)?
    var closePanel: (() -> Void)?
    var history: [Point] = []
    func update() {
        var next = Snapshot.read()
        if let p = next?.point {
            history.removeAll { $0.at < p.at - 3600 || $0.at > p.at }
            if let last = history.last, p.at - last.at < 0.9 { history.removeLast() }
            history.append(p)
        }
        next?.displayPower = average(\.net)
        reading = next
        updateBar?()
    }
    func average(_ key: KeyPath<Point, Double?>) -> Double? {
        guard let p = history.last, p[keyPath: key] != nil else { return nil }
        let values = history.suffix(5).reversed().prefix { p.at - $0.at < 9 && $0.ac == p.ac }.compactMap {
            $0[keyPath: key]
        }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
    var barText: String {
        guard let s = reading else { return "—" }
        let l = "\(s.level)%"
        switch style {
        case .icon: return ""
        case .level: return l
        case .time: return s.eta == nil ? l : l + "  " + minutesText(s.eta)
        case .watts:
            let w = fmt(average(\.net), "W", signed: true)
            return w == "—" ? l : l + "  " + w
        }
    }
}

struct Gauge: View {
    let level: Int, color: Color
    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                let w = (size.width + 3) / 44
                for i in 0..<44 {
                    let p = Path(
                        roundedRect: CGRect(x: CGFloat(i) * w, y: 0, width: w - 3, height: size.height),
                        cornerRadius: 1.4)
                    ctx.fill(p, with: .color(.rule))
                    let fraction = min(1, max(0, Double(level) * 0.44 - Double(i)))
                    if fraction > 0 {
                        var c = ctx
                        c.clip(
                            to: Path(CGRect(x: CGFloat(i) * w, y: 0, width: (w - 3) * fraction, height: size.height)))
                        c.fill(p, with: .color(color))
                    }
                }
            }
        }.frame(height: 12).accessibilityHidden(true)
    }
}

struct MeterChart: View {
    let points: [Point]
    let series: Series
    var body: some View {
        let values = points.compactMap { $0[keyPath: series.key] }
        let hi = max(1, ceil((values.max() ?? 0) * 1.12))
        let lo = min(0, floor((values.min() ?? 0) * 1.12))
        let start = points.first?.at ?? 0
        let span = max(1, (points.last?.at ?? 0) - start)
        Canvas { ctx, size in
            func height(_ n: Double) -> CGFloat { 3 + (hi - n) / (hi - lo) * (size.height - 6) }
            for i in 0...3 {
                var p = Path()
                let y = CGFloat(i) * (size.height - 6) / 3 + 3
                p.move(to: CGPoint(x: 0, y: y))
                p.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(p, with: .color(.rule), style: StrokeStyle(lineWidth: 0.75, dash: [3, 4]))
            }
            if lo < 0 {
                var zero = Path()
                zero.move(to: CGPoint(x: 0, y: height(0)))
                zero.addLine(to: CGPoint(x: size.width, y: height(0)))
                ctx.stroke(zero, with: .color(.dim.opacity(0.65)), lineWidth: 1)
            }
            func line(_ coords: [CGPoint]) {
                guard let first = coords.first, let last = coords.last else { return }
                var path = Path()
                path.addLines(coords)
                var area = path
                area.addLine(to: CGPoint(x: last.x, y: height(0)))
                area.addLine(to: CGPoint(x: first.x, y: height(0)))
                area.closeSubpath()
                ctx.fill(
                    area,
                    with: .linearGradient(
                        Gradient(colors: [series.tint.opacity(0.32), series.tint.opacity(0.025)]),
                        startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: size.height)))
                ctx.stroke(
                    path, with: .color(series.tint),
                    style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                ctx.fill(
                    Path(ellipseIn: CGRect(x: last.x - 3, y: last.y - 3, width: 6, height: 6)),
                    with: .color(series.tint))
            }
            var list: [CGPoint] = [], previous = start
            for sample in points {
                let y = sample[keyPath: series.key]
                if sample.at - previous > 45 || y == nil { line(list); list = [] }
                if let y { list.append(CGPoint(x: 3 + (sample.at - start) / span * (size.width - 6), y: height(y))) }
                previous = sample.at
            }
            line(list)
        }
        .overlay {
            if values.count < 2 {
                Text("Collecting readings…").font(mono(12)).foregroundStyle(Color.dim).padding(6).background(Color.ink)
            }
        }
        .accessibilityLabel("\(series.rawValue) ranges from \(fmt(values.min())) to \(fmt(values.max()))")
    }
}

struct Entry: View {
    let label: String, value: String
    var color: Color = .fg
    init(_ label: String, _ value: String, _ color: Color = .fg) {
        self.label = label; self.value = value; self.color = color
    }
    var body: some View {
        HStack {
            Text(label).foregroundStyle(Color.dim)
            Spacer(minLength: 6)
            Text(value).font(mono(13, .semibold)).foregroundStyle(color).minimumScaleFactor(0.8).lineLimit(1)
        }.font(.system(size: 13, weight: .medium)).frame(height: 20)
    }
}
struct Heading: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        HStack(spacing: 10) {
            Text(title.uppercased()).font(mono(11, .bold)).tracking(1.2).foregroundStyle(Color.electric)
            Rectangle().fill(Color.rule).frame(height: 1)
        }.frame(height: 16)
    }
}
func count(_ n: Int?, _ unit: String = "") -> String {
    n.map { String($0) + unit } ?? "—"
}
func capacity(_ n: Int?) -> String {
    n.map { $0.formatted(.number.locale(Locale(identifier: "en_US"))) + " mAh" } ?? "—"
}

struct Power: View {
    @ObservedObject var model: Model
    let s: Snapshot
    var body: some View {
        let visible = model.history.filter { s.point.at - $0.at <= Double(model.seconds) }
        let series = model.series
        let nums = visible.compactMap { $0[keyPath: series.key] }
        let avg = timeAverage(visible, key: series.key)
        let elapsed = Int((s.point.at - (visible.first?.at ?? s.point.at)).rounded())
        let age = elapsed < 60 ? "\(elapsed)s" : "\(Int((Double(elapsed)/60).rounded()))m"
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach([Series.watts, .load, .net], id: \.self) { metric in
                    Button {
                        model.series = metric
                    } label: {
                        VStack(spacing: 6) {
                            HStack(spacing: 5) {
                                Image(systemName: metric.icon).foregroundStyle(metric.tint)
                                Text(metric.rawValue)
                            }.font(.system(size: 12, weight: .medium)).foregroundStyle(Color.dim)
                            Text(fmt(model.average(metric.key), signed: metric == .net))
                                .font(mono(18, .bold)).foregroundStyle(metric.tint).lineLimit(1).minimumScaleFactor(
                                    0.75)
                            Capsule().fill(metric == series ? metric.tint : Color.rule).frame(height: 2)
                        }.frame(maxWidth: .infinity).contentShape(Rectangle())
                    }.buttonStyle(.plain).help(
                        "Graph \(metric.rawValue.lowercased()) · up to 9s average. Mac use is input minus net battery power."
                    )
                }
            }
            HStack {
                Text(age + " avg  " + fmt(avg)).font(mono(11)).foregroundStyle(Color.dim)
                Spacer()
                ForEach([60, 300, 900, 3600], id: \.self) { len in
                    Button(len == 3600 ? "1h" : "\(len/60)m") { model.seconds = len }
                        .buttonStyle(.plain).font(mono(11, .semibold)).foregroundStyle(
                            model.seconds == len ? Color.fg : .dim
                        )
                        .padding(.vertical, 3).padding(.horizontal, 5)
                        .background(model.seconds == len ? Color.rule : .clear, in: RoundedRectangle(cornerRadius: 4))
                }
            }.padding(.top, 13)
            MeterChart(points: visible, series: series).frame(height: 94).padding(.vertical, 10)
            HStack {
                Text("Low  " + fmt(nums.min()))
                Spacer()
                Text("High  " + fmt(nums.max()))
            }.font(mono(11)).foregroundStyle(Color.dim)
            Rectangle().fill(Color.rule).frame(height: 1).padding(.vertical, 14)
            HStack(spacing: 22) {
                VStack(spacing: 7) {
                    Entry("Health", model.health.capacity ?? "—")
                    Entry("Cycles", count(s.cycles))
                    Entry("Pack", fmt(s.temperature, " °C"))
                }
                VStack(spacing: 7) {
                    Entry("Voltage", fmt(s.volts, " V", digits: 2)).help("Instant pack voltage")
                    Entry("Current", fmt(s.amps, " A", digits: 2, signed: true)).help(
                        "Instant pack current. The wattage above is a short average.")
                    Entry("Trend", fmt(trend(model.history, full: s.full), "%/h", signed: true))
                        .help(
                            "Capacity change over up to 15 minutes. Needs three separate gauge updates over at least 100 seconds."
                        )
                }
            }
        }
    }
}
struct HealthPage: View {
    @ObservedObject var model: Model
    let s: Snapshot
    var body: some View {
        let life = s.lifetime
        VStack(spacing: 4) {
            Heading("Battery health")
            Entry("Condition", model.health.condition ?? "—", model.health.condition == "Normal" ? .leaf : .fg)
            Entry("Maximum capacity", model.health.capacity ?? "—")
            Entry("Cycles / design rating", count(s.cycles) + " / " + count(s.rated))
            Heading("Capacity").padding(.top, 6)
            Entry("Remaining", capacity(s.point.mah))
            Entry("Current full charge", capacity(s.full))
            Entry("Nominal capacity", capacity(s.nominal))
            Entry("Original design", capacity(s.design))
            Heading("Pack records").padding(.top, 6)
            Entry(
                "Daily charge range",
                count(s.pack.int("DailyMinSoc"), "%") + " – " + count(s.pack.int("DailyMaxSoc"), "%"))
            Entry(
                "Lifetime temperature",
                count(life.int("MinimumTemperature"), " °C") + " – " + count(life.int("MaximumTemperature"), " °C"))
            Entry(
                "Peak charge / draw",
                fmt(life.num("MaximumChargeCurrent", 1000), " A", digits: 2) + " / "
                    + fmt(life.num("MaximumDischargeCurrent", 1000).map(abs), " A", digits: 2))
        }
    }
}
struct AdapterPage: View {
    let s: Snapshot
    var body: some View {
        let a = s.adapter
        let modes = a["UsbHvcMenu"] as? [Fields] ?? []
        VStack(spacing: 4) {
            Heading("Power source")
            Entry("Connection", s.ac ? "External power" : "Battery")
            Entry("Adapter rating", fmt(a.num("Watts"), digits: 0))
            Entry(
                "Selected profile",
                fmt(a.num("AdapterVoltage", 1000), " V", digits: 1) + " × "
                    + fmt(a.num("Current", 1000), " A", digits: 2))
            Entry("Measured input", fmt(s.inputVolts, " V", digits: 2) + " × " + fmt(s.inputAmps, " A", digits: 2))
            Heading("Available profiles").padding(.top, 5)
            if modes.isEmpty {
                Text(s.ac ? "No profiles reported" : "Connect a charger to see its profiles.").foregroundStyle(
                    Color.dim
                ).font(.system(size: 13)).frame(height: 72)
            } else {
                ScrollView(.vertical, showsIndicators: modes.count > 3) {
                    VStack(spacing: 5) {
                        ForEach(modes.indices, id: \.self) { i in
                            let row = modes[i]
                            let chosen = row.int("Index") != nil && row.int("Index") == a.int("UsbHvcHvcIndex")
                            let v = row.num("MaxVoltage", 1000), c = row.num("MaxCurrent", 1000)
                            HStack(spacing: 9) {
                                Image(systemName: chosen ? "checkmark.circle.fill" : "circle").foregroundStyle(
                                    chosen ? Color.leaf : .dim)
                                Entry(
                                    fmt(v, " V") + " × " + fmt(c, " A", digits: 2),
                                    fmt(v.flatMap { volts in c.map { $0 * volts } }), chosen ? .leaf : .fg)
                            }
                        }
                    }
                }.frame(height: 72)
            }
            Heading("Instant readings").padding(.top, 5)
            Entry("Instant pack power", fmt(s.net, signed: true))
            Entry("System meter", fmt(s.measuredLoad))
            Entry("Low Power Mode", s.lowPower ? "On" : "Off")
        }
    }
}
struct Panel: View {
    @ObservedObject var model: Model
    var body: some View {
        VStack(spacing: 0) {
            if let s = model.reading {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12).fill(s.tint.opacity(0.12))
                        Image(systemName: s.symbol).font(.system(size: 24, weight: .semibold)).foregroundStyle(s.tint)
                    }.frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(s.state.uppercased()).tracking(1.3).font(mono(12, .bold)).foregroundStyle(s.tint)
                        Text(s.etaText).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.fg)
                    }.help("Controller estimate · varies with load and charge taper")
                    Spacer(minLength: 0)
                    Text("\(s.level)%").font(mono(43, .bold)).tracking(-2).foregroundStyle(Color.fg)
                }.frame(height: 54)
                Gauge(level: s.level, color: s.tint).padding(.top, 13)
                HStack(spacing: 4) {
                    ForEach(Tab.allCases, id: \.self) { t in
                        Button {
                            model.tab = t
                        } label: {
                            Text(t.rawValue).font(mono(12, .semibold)).frame(maxWidth: .infinity).frame(height: 27)
                                .foregroundStyle(t == model.tab ? Color.fg : Color.dim)
                                .background(t == model.tab ? Color.rule : .clear, in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.padding(3).background(Color.black.opacity(0.19), in: RoundedRectangle(cornerRadius: 9)).padding(
                    .vertical, 18)
                Group {
                    switch model.tab {
                    case .power: Power(model: model, s: s)
                    case .health: HealthPage(model: model, s: s)
                    case .adapter: AdapterPage(s: s)
                    }
                }.frame(height: 330, alignment: .top)
            } else {
                Text("Waiting for battery data…").foregroundStyle(Color.dim).frame(height: 478)
            }
            Rectangle().fill(Color.rule).frame(height: 1)
            HStack(spacing: 14) {
                HStack(spacing: 7) {
                    Image(systemName: "waveform.path.ecg").font(.system(size: 14, weight: .semibold)).foregroundStyle(
                        Color.electric)
                    Text("WATTLINE").font(mono(11, .bold)).tracking(1.2)
                }
                Spacer()
                if let s = model.reading {
                    Text(s.smc ? "Live · 2s" : "System data").font(mono(11)).help(
                        s.smc
                            ? "Battery meter sampled every 2 seconds while open. Controller data refreshes separately."
                            : "Using macOS battery reports. Updates may be delayed.")
                }
                Menu {
                    Picker("Menu bar", selection: $model.style) {
                        ForEach(Style.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.inline)
                    Divider()
                    Button("Battery Settings…") {
                        model.closePanel?()
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    Button("Quit Wattline") { NSApp.terminate(nil) }.keyboardShortcut("q")
                } label: {
                    Image(systemName: "gearshape").font(.system(size: 15, weight: .medium)).frame(width: 22, height: 23)
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(
                    "Menu bar appearance, Battery Settings and Quit")
            }.foregroundStyle(Color.dim).padding(.top, 12)
        }
        .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 13)
        .frame(width: 398)
        .background(Color.ink)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.rule, lineWidth: 1))
        .preferredColorScheme(.dark)
    }
}
