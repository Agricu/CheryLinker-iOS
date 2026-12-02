import SwiftUI

// MARK: - 主视觉卡片

struct HeroCard: View {
    let vehicle: VehicleData?
    let style: Int
    let onControl: (String, String, [String: String]) -> Void

    private var theme: HeroStyle { HeroStyle.style(style) }

    private var lockedText: String {
        guard let locked = vehicle?.locked else { return "--" }
        return locked ? "已闭锁" : "未闭锁"
    }

    private var interiorText: String {
        guard let value = Fmt.number(vehicle?.interiorTemperature) else { return "--°C" }
        return "\(value)°C"
    }

    private var rangeText: String {
        guard let range = vehicle?.displayRangeKm else { return "--" }
        return "\(range)"
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [theme.top, theme.bottom], startPoint: .top, endPoint: .bottom)

            GeometryReader { geo in
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [theme.glowA.opacity(0.55), .clear],
                                             center: .center,
                                             startRadius: 0,
                                             endRadius: geo.size.width * 0.75))
                        .frame(width: geo.size.width * 1.5, height: geo.size.width * 1.5)
                        .position(x: geo.size.width * 0.82, y: geo.size.height * 0.14)

                    Circle()
                        .fill(RadialGradient(colors: [theme.glowB.opacity(0.35), .clear],
                                             center: .center,
                                             startRadius: 0,
                                             endRadius: geo.size.width * 0.7))
                        .frame(width: geo.size.width * 1.4, height: geo.size.width * 1.4)
                        .position(x: geo.size.width * 0.06, y: geo.size.height * 0.72)
                }
            }
            .allowsHitTesting(false)

            LinearGradient(colors: [.clear, .black.opacity(0.32)], startPoint: .top, endPoint: .bottom)

            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(vehicle?.carName ?? "我的奇瑞")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        HStack(spacing: 0) {
                            Text("车锁 \(lockedText)")
                            Text("  ·  ")
                            Text("车内 \(interiorText)")
                        }
                        .font(.system(size: 12))
                        .foregroundColor(.clSub)
                    }

                    Spacer(minLength: 8)

                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(rangeText)
                                .font(.system(size: 32, weight: .light))
                                .foregroundColor(.white)
                            Text("km")
                                .font(.system(size: 12))
                                .foregroundColor(.clSub)
                        }
                        Text("总里程 \(Fmt.km(vehicle?.odometerKm))")
                            .font(.system(size: 11))
                            .foregroundColor(.clSub)
                    }
                }

                Spacer(minLength: 4)

                Image("CarHero")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 196, height: 168)
                    .shadow(color: Color.clAccent.opacity(0.35), radius: 18, x: 0, y: 6)

                Spacer(minLength: 4)

                HStack(alignment: .top, spacing: 0) {
                    CircleAction(icon: "lock.open.fill", label: "解锁") {
                        onControl("解锁", "doorState", ["doorState": "1"])
                    }
                    .frame(maxWidth: .infinity)

                    CircleAction(icon: "lock.fill", label: "上锁") {
                        onControl("上锁", "doorState", ["doorState": "0"])
                    }
                    .frame(maxWidth: .infinity)

                    CircleAction(icon: "shippingbox", label: "开后备箱") {
                        onControl("开后备箱", "liftgateOperateState", ["liftgateOperateState": "1"])
                    }
                    .frame(maxWidth: .infinity)

                    CircleAction(icon: "archivebox", label: "关后备箱") {
                        onControl("关后备箱", "liftgateOperateState", ["liftgateOperateState": "0"])
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(22)
        }
        .frame(height: 340)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

struct CircleAction: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.clText)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(Color.white.opacity(0.06)))
                    .overlay(Circle().stroke(Color.white.opacity(0.14), lineWidth: 1))
                Text(label)
                    .font(.system(size: 10))
                    .foregroundColor(.clSub)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 胎压 / 快捷操作

struct TyreRow: View {
    let vehicle: VehicleData?

    var body: some View {
        HStack(spacing: 0) {
            tyre("左前", vehicle?.frontLeftTyre)
            tyre("右前", vehicle?.frontRightTyre)
            tyre("左后", vehicle?.rearLeftTyre)
            tyre("右后", vehicle?.rearRightTyre)
        }
        .padding(.vertical, 15)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.clCard))
    }

    private func tyre(_ label: String, _ value: Double?) -> some View {
        VStack(spacing: 5) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.clSub)
            Text(value.flatMap(Fmt.number).map { "\($0) kPa" } ?? "--")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.clText)
        }
        .frame(maxWidth: .infinity)
    }
}

struct QuickActions: View {
    let onControl: (String, String, [String: String]) -> Void
    let onTip: (String) -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                ActionTile(icon: "snowflake", label: "空调", height: 92) {
                    onControl("空调", "airState", ["airState": "1"])
                }
                ActionTile(icon: "speaker.wave.2.fill", label: "鸣笛寻车", height: 92) {
                    onControl("鸣笛寻车", "findCar", ["findCar": "1"])
                }
                ActionTile(icon: "wind", label: "关闭车窗", height: 92) {
                    onControl("关闭车窗", "windowState", ["windowState": "2"])
                }
            }

            HStack(spacing: 10) {
                ActionTile(icon: "car.window.left", label: "开窗通风", height: 108) {
                    onControl("开窗通风", "windowState", ["windowState": "1"])
                }
                ActionTile(icon: "car.fill", label: "一键备车", height: 108) { onTip("一键备车") }
            }
        }
    }
}

struct ActionTile: View {
    let icon: String
    let label: String
    var height: CGFloat = 92
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .regular))
                    .foregroundColor(.clText)
                Text(label)
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: 0xDDE5EE))
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.clCard))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 能源与详情

struct EnergyCard: View {
    let vehicle: VehicleData?

    private var battery: Double? { normalize(vehicle?.batteryPercent) }
    private var fuel: Double? { normalize(vehicle?.fuelPercent) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("能源状态")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.clText)
                Spacer()
                if let charging = vehicle?.charging {
                    Text(charging ? "正在充电" : "未在充电")
                        .font(.system(size: 11))
                        .foregroundColor(charging ? .clMint : .clSub)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                }
            }

            if let battery {
                EnergyLine(label: "动力电池", percent: battery, range: vehicle?.electricRangeKm, color: .clAccent)
            }
            if let fuel {
                EnergyLine(label: "燃油", percent: fuel, range: vehicle?.fuelRangeKm,
                           color: Color(hex: 0xF2C66D))
            }
            if battery == nil && fuel == nil {
                Text("该车型暂未返回油量或电量字段")
                    .font(.system(size: 12))
                    .foregroundColor(.clSub)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.clCardDeep))
    }

    private func normalize(_ value: Double?) -> Double? {
        guard let value, (0.0...100.0).contains(value) else { return nil }
        return value
    }
}

struct EnergyLine: View {
    let label: String
    let percent: Double
    let range: Int?
    let color: Color

    var body: some View {
        VStack(spacing: 9) {
            HStack {
                Text(label)
                    .font(.system(size: 13))
                    .foregroundColor(.clText)
                Spacer()
                Text((range.map { "\($0) km  /  " } ?? "") + "\(Int(percent.rounded()))%")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.clText)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.07))
                    Capsule()
                        .fill(LinearGradient(colors: [color, color.opacity(0.55)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(geo.size.width * percent / 100, 4))
                }
            }
            .frame(height: 8)
        }
    }
}

struct DetailsCard: View {
    let vehicle: VehicleData?

    private var subtitleText: String? {
        guard let time = vehicle?.updateTime else { return nil }
        return "车况时间 \(time)"
    }

    private var metrics: [(String, String?)] {
        [
            ("行驶里程", number(vehicle?.odometerKm, " km")),
            ("平均油耗", number(vehicle?.fuelConsumption, " L/100km")),
            ("当前车速", number(vehicle?.speed, " km/h")),
            ("车锁", flag(vehicle?.locked, "已闭锁", "未闭锁")),
            ("车门", flag(vehicle?.anyDoorOpen, "有车门开启", "全部关闭")),
            ("引擎", flag(vehicle?.engineOn, "已启动", "已熄火")),
            ("在线状态", flag(vehicle?.online, "在线", "离线")),
            ("车内温度", number(vehicle?.interiorTemperature, " °C")),
            ("车窗", windowText),
            ("天窗", sunroofText)
        ]
    }

    private var rows: [[(String, String?)]] {
        stride(from: 0, to: metrics.count, by: 2).map {
            Array(metrics[$0..<min($0 + 2, metrics.count)])
        }
    }

    private func number(_ value: Double?, _ suffix: String) -> String? {
        guard let value, let text = Fmt.number(value) else { return nil }
        return text + suffix
    }

    private func flag(_ value: Bool?, _ yes: String, _ no: String) -> String? {
        guard let value else { return nil }
        return value ? yes : no
    }

    /// 四窗按 左前/右前/左后/右后 顺序，官方取值 2=关闭、1=开启，0 视为关闭（数据缺失时不臆测）。
    private var windowText: String? {
        guard let vehicle, !vehicle.windowStates.isEmpty else { return nil }
        let raw = vehicle.windowStates.map { $0.map(String.init) ?? "-" }.joined(separator: ",")
        guard let closed = vehicle.windowsClosed else { return "原始值 \(raw)" }
        if closed { return "全部关闭" }
        let opened = vehicle.windowStates.enumerated()
            .filter { ($0.element ?? 2) != 2 && ($0.element ?? 0) != 0 }
            .map { ["左前", "右前", "左后", "右后"][$0.offset] }
        return opened.isEmpty ? "全部关闭" : "\(opened.joined(separator: "、"))未关"
    }

    /// 天窗官方取值 1=关闭、0=开启、2=翘起（状态未知时只显示原始值）。
    private var sunroofText: String? {
        guard let state = vehicle?.sunroofState else { return nil }
        switch state {
        case 1: return "已关闭"
        case 0: return "已开启"
        case 2: return "翘起"
        default: return "原始值 \(state)"
        }
    }

    var body: some View {
        SectionCard(title: "车辆详情", subtitle: subtitleText) {
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { index in
                    if index > 0 {
                        Rectangle()
                            .fill(Color.clLine)
                            .frame(height: 1)
                            .padding(.vertical, 2)
                    }
                    HStack(spacing: 12) {
                        ForEach(rows[index].indices, id: \.self) { slot in
                            metric(rows[index][slot])
                        }
                        if rows[index].count == 1 {
                            Spacer().frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 9)
                }
            }

            if let location = vehicle?.locationText {
                Rectangle()
                    .fill(Color.clLine)
                    .frame(height: 1)
                    .padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 3) {
                    Text("车辆位置")
                        .font(.system(size: 11))
                        .foregroundColor(.clSub)
                    Text(location)
                        .font(.system(size: 14))
                        .foregroundColor(.clText)
                }
                .padding(.top, 8)
            }
        }
    }

    private func metric(_ item: (String, String?)) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.0)
                .font(.system(size: 11))
                .foregroundColor(.clSub)
            Text(item.1 ?? "--")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.clText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 容器

struct SectionCard<Content: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.clText)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.clSub)
                }
            }
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.clCard))
    }
}
