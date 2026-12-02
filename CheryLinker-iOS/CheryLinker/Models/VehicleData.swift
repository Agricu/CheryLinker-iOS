import Foundation

/// 统一车辆状态，隔离不同车型云端字段名的差异。
struct VehicleData {
    var carName: String = "奇瑞汽车"
    var vin: String = ""
    var rangeKm: Int?
    var fuelRangeKm: Int?
    var electricRangeKm: Int?
    var fuelPercent: Double?
    var batteryPercent: Double?
    var odometerKm: Double?
    var fuelConsumption: Double?
    var speed: Double?
    var locked: Bool?
    var anyDoorOpen: Bool?
    var engineOn: Bool?
    var online: Bool?
    var charging: Bool?
    var interiorTemperature: Double?
    var exteriorTemperature: Double?
    var frontLeftTyre: Double?
    var frontRightTyre: Double?
    var rearLeftTyre: Double?
    var rearRightTyre: Double?
    var latitude: Double?
    var longitude: Double?
    /// 四窗原始状态：左前、右前、左后、右后（官方取值 2=关闭，1=开启）
    var windowStates: [Int?] = []
    /// 天窗原始状态（官方取值 1=关闭）
    var sunroofState: Int?
    var updateTime: String?
    var rawJSON: String = ""

    /// 综合续航：优先云端综合值，否则燃油 + 纯电相加。
    var displayRangeKm: Int? {
        if let rangeKm { return rangeKm }
        let parts = [fuelRangeKm, electricRangeKm].compactMap { $0 }
        return parts.isEmpty ? nil : parts.reduce(0, +)
    }

    /// 车窗整体状态：true = 全部关闭，false = 有车窗未关，nil = 数据缺失
    var windowsClosed: Bool? {
        let values = windowStates.compactMap { $0 }
        guard values.count == windowStates.count, !values.isEmpty else { return nil }
        return values.allSatisfy { $0 == 2 || $0 == 0 }
    }

    var locationText: String? {
        guard let latitude, let longitude else { return nil }
        return String(format: "%.5f, %.5f", latitude, longitude)
    }
}

struct VehicleItem: Identifiable, Hashable {
    var id: String { vin }
    let vin: String
    let name: String
    var plate: String = ""
    var isDefault: Bool = false
}
