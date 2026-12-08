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

    private var airText: String {
        guard let on = vehicle?.airOn else { return "--" }
        guard on else { return "已关闭" }
        if let temp = Fmt.number(vehicle?.airTempLeft) { return "\(temp)°C" }
        return "已开启"
    }

    private var rangeText: String {
        guard let range = vehicle?.rangeKm else { return "--" }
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
                            Text("空调 \(airText)")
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

// MARK: - 胎压

struct TyreRow: View {
    let vehicle: VehicleData?

    private let labels = ["左前", "右前", "左后", "右后"]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<4, id: \.self) { index in
                tyre(index)
            }
        }
        .padding(.vertical, 15)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.clCard))
    }

    private func tyre(_ index: Int) -> some View {
        let pressure: Double? = {
            guard let list = vehicle?.tyrePressure, index < list.count else { return nil }
            return list[index]
        }()
        let temp: Double? = {
            guard let list = vehicle?.tyreTemp, index < list.count else { return nil }
            return list[index]
        }()

        return VStack(spacing: 5) {
            Text(labels[index])
                .font(.system(size: 11))
                .foregroundColor(.clSub)
            Text(pressure.flatMap(Fmt.number).map { "\($0) bar" } ?? "--")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.clText)
            Text(temp.flatMap(Fmt.number).map { "\($0)°C" } ?? "--")
                .font(.system(size: 10))
                .foregroundColor(.clSub)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 快捷控制

struct QuickActions: View {
    let vehicle: VehicleData?
    let onControl: (String, String, [String: String]) -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                ActionTile(icon: "snowflake", label: vehicle?.airOn == true ? "关空调" : "开空调", height: 92) {
                    let action = vehicle?.airOn == true ? "0" : "1"
                    onControl(vehicle?.airOn == true ? "关空调" : "开空调", "airState", ["airState": action])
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
                ActionTile(icon: "circle.grid.cross", label: "关闭天窗", height: 108) {
                    onControl("关闭天窗", "sunroofOperateState", ["sunroofOperateState": "1"])
                }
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

// MARK: - 车辆信息

struct DetailsCard: View {
    let vehicle: VehicleData?

    private struct Row {
        let label: String
        let value: String?
    }

    private var subtitleText: String? {
        guard let time = vehicle?.updateTime else { return nil }
        return "车况时间 \(time)"
    }

    private var sections: [(String, [Row])] {
        [
            ("行驶", [
                Row(label: "当前车速", value: number(vehicle?.speed, " km/h")),
                Row(label: "总里程", value: number(vehicle?.odometerKm, " km")),
                Row(label: "剩余续航", value: vehicle?.rangeKm.map { "\($0) km" }),
                Row(label: "平均油耗", value: number(vehicle?.averageFuel, " L/100km")),
                Row(label: vehicle?.electric == true ? "电量" : "油量", value: vehicle?.fuelPercent.map { "\(Int($0.rounded()))%" }),
                Row(label: "在线状态", value: flag(vehicle?.online, "在线", "离线"))
            ]),
            ("车身", [
                Row(label: "车锁", value: flag(vehicle?.locked, "已闭锁", "未闭锁")),
                Row(label: "引擎", value: flag(vehicle?.engineOn, "已启动", "已熄火")),
                Row(label: "车门", value: doorText),
                Row(label: "车窗", value: windowText),
                Row(label: "天窗", value: sunroofText),
                Row(label: "后备箱", value: flag(vehicle?.trunkOpen, "已开启", "已关闭")),
                Row(label: "引擎盖", value: flag(vehicle?.hoodOpen, "已开启", "已关闭")),
                Row(label: "电动尾门", value: flag(vehicle?.liftgateOpen, "已开启", "已关闭"))
            ]),
            ("空调与座椅", [
                Row(label: "空调", value: flag(vehicle?.airOn, "已开启", "已关闭")),
                Row(label: "主驾温度", value: number(vehicle?.airTempLeft, "°C")),
                Row(label: "副驾温度", value: number(vehicle?.airTempRight, "°C")),
                Row(label: "前挡风加热", value: flag(vehicle?.frontWindowHeatOn, "已开启", "已关闭")),
                Row(label: "座椅加热", value: seatText(vehicle?.seatHeatOn)),
                Row(label: "座椅通风", value: seatText(vehicle?.seatVentOn))
            ])
        ]
    }

    private func number(_ value: Double?, _ suffix: String) -> String? {
        guard let value, let text = Fmt.number(value) else { return nil }
        return text + suffix
    }

    /// 座椅相关字段官方用 0xFF 表示该车不支持，统一显示为「不支持」。
    private func seatText(_ value: Bool?) -> String {
        guard let value else { return "不支持" }
        return value ? "已开启" : "已关闭"
    }

    private func flag(_ value: Bool?, _ yes: String, _ no: String) -> String? {
        guard let value else { return nil }
        return value ? yes : no
    }

    private var doorText: String? {
        guard let vehicle, !vehicle.doors.isEmpty else { return nil }
        let names = ["左前", "右前", "左后", "右后"]
        if let any = vehicle.anyDoorOpen, any == false { return "全部关闭" }
        let opened = vehicle.doors.enumerated()
            .filter { $0.element == true }
            .map { names[$0.offset] }
        return opened.isEmpty ? "全部关闭" : "\(opened.joined(separator: "、"))开启"
    }

    /// 四窗按 左前/右前/左后/右后 顺序，官方取值 2=关闭、1=开启，0 视为关闭。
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

    /// 天窗官方取值 1=关闭、0=开启、2=翘起。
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
        SectionCard(title: "车辆信息", subtitle: subtitleText) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(sections.indices, id: \.self) { index in
                    let section = sections[index]
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.0)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.clAccent)

                        let rows = grid(section.1)
                        ForEach(rows.indices, id: \.self) { rowIndex in
                            HStack(spacing: 12) {
                                ForEach(rows[rowIndex].indices, id: \.self) { slot in
                                    metric(rows[rowIndex][slot])
                                }
                                if rows[rowIndex].count == 1 {
                                    Spacer().frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }
                }

                if let location = vehicle?.locationText {
                    Rectangle()
                        .fill(Color.clLine)
                        .frame(height: 1)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("车辆位置")
                            .font(.system(size: 11))
                            .foregroundColor(.clSub)
                        Text(location)
                            .font(.system(size: 14))
                            .foregroundColor(.clText)
                    }
                }
            }
        }
    }

    private func grid(_ rows: [Row]) -> [[Row]] {
        stride(from: 0, to: rows.count, by: 2).map {
            Array(rows[$0..<min($0 + 2, rows.count)])
        }
    }

    private func metric(_ item: Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.label)
                .font(.system(size: 11))
                .foregroundColor(.clSub)
            Text(item.value ?? "--")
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
