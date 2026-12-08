import Foundation

/// 车辆状态，字段与官方 App 车况页一一对应（cloudrive getVehicleConditionData）。
struct VehicleData {
    var carName: String = "奇瑞汽车"
    var vin: String = ""

    // 行驶
    var speed: Double?
    var odometerKm: Double?
    var rangeKm: Int?
    var fuelPercent: Double?
    var averageFuel: Double?
    /// 纯电/混动车型：油量字段换成电量百分比
    var electric: Bool = false

    // 车锁 / 引擎 / 在线
    var locked: Bool?
    var engineOn: Bool?
    var online: Bool?

    // 四门：左前、右前、左后、右后；后备箱 / 引擎盖 / 电动尾门
    var doors: [Bool?] = []
    var trunkOpen: Bool?
    var hoodOpen: Bool?
    var liftgateOpen: Bool?

    // 四窗：左前、右前、左后、右后（官方 2=关闭，1=开启，0 视为关闭）
    var windowStates: [Int?] = []
    /// 天窗：1=关闭，0=开启，2=翘起
    var sunroofState: Int?

    // 胎压（bar）+ 胎温（°C）：左前、右前、左后、右后
    var tyrePressure: [Double?] = []
    var tyreTemp: [Double?] = []

    // 空调
    var airOn: Bool?
    var airTempLeft: Double?
    var airTempRight: Double?
    var airPurOn: Bool?
    var frontWindowHeatOn: Bool?

    // 座椅（任一座椅开启即视为开）
    var seatHeatOn: Bool?
    var seatVentOn: Bool?

    var latitude: Double?
    var longitude: Double?
    var updateTime: String?
    var rawJSON: String = ""

    /// 四个车门里是否有开启的；数据缺失返回 nil，不臆测。
    var anyDoorOpen: Bool? {
        let values = doors.compactMap { $0 }
        guard values.count == doors.count, !values.isEmpty else { return nil }
        return values.contains(true)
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
