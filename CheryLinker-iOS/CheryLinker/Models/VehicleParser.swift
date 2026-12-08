import Foundation

/// 车况解析：字段名按官方 App（cloudrive getVehicleConditionData）的下发键取值，
/// 只对纯电/混动的电量类字段保留别名，其余不做模糊匹配，避免把不相干字段误读成车辆数据。
enum VehicleParser {

    static func parse(root: [String: Any],
                      fallbackName: String = "奇瑞汽车",
                      fallbackVin: String = "") -> VehicleData {
        var fields: [String: Any] = [:]
        flatten(root, into: &fields)

        func lookup(_ names: [String]) -> Any? {
            for name in names {
                if let value = fields[normalize(name)] { return value }
            }
            return nil
        }

        func textIn(_ names: [String]) -> String? {
            guard let value = lookup(names),
                  let text = stringValue(value)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { return nil }
            return text
        }

        func text(_ name: String) -> String? { textIn([name]) }

        func numberIn(_ names: [String]) -> Double? {
            guard let text = textIn(names) else { return nil }
            return Double(text.replacingOccurrences(of: ",", with: "."))
        }

        func number(_ name: String) -> Double? { numberIn([name]) }

        func int(_ name: String) -> Int? {
            guard let value = numberIn([name]) else { return nil }
            return Int(value)
        }

        /// 只过滤负数和非法值；0xFF 这类哨兵在按位判断的字段里单独处理，
        /// 否则会把 29999 这样的里程/续航误当成无效值。
        func valid(_ value: Double?) -> Double? {
            guard let value, value.isFinite, value >= 0 else { return nil }
            return value
        }

        /// 0 = 关闭，其余非 0 = 开启；0xFF 视为无数据。
        func isOpen(_ name: String) -> Bool? {
            guard let raw = int(name) else { return nil }
            if raw >= 255 { return nil }
            return raw != 0
        }

        /// 官方 1 = 在线 / 开启，0 = 离线 / 关闭。
        func isOn(_ name: String) -> Bool? {
            guard let raw = int(name) else { return nil }
            if raw >= 255 { return nil }
            return raw == 1
        }

        func percent(_ name: String) -> Double? {
            guard let value = valid(number(name)), (0.0...100.0).contains(value) else { return nil }
            return value
        }

        // 车锁：0 = 已闭锁，1 = 未闭锁
        let locked: Bool?
        switch int("doorLock") {
        case 0: locked = true
        case 1: locked = false
        default: locked = nil
        }

        // 电动尾门：liftgateState 0 = 关闭；缺失时退回 liftgateOperateState（2 = 关闭，1 = 开启）
        let liftgateOpen: Bool?
        if let state = int("liftgateState") {
            liftgateOpen = state != 0
        } else if let operate = int("liftgateOperateState") {
            liftgateOpen = operate == 1
        } else {
            liftgateOpen = nil
        }

        // 座椅：0xFF = 该车不支持，0 = 关闭，其余 = 开启
        func seatActive(_ keys: [String]) -> Bool? {
            let values = keys.compactMap { int($0) }.filter { $0 < 255 }
            guard !values.isEmpty else { return nil }
            return values.contains { $0 != 0 }
        }

        func value2(_ name: String) -> Double? { valid(number(name)) }

        let seatHeat = seatActive(["lSeatHeatingState2", "rSeatHeatingState2", "pSeatHeatingState", "dSeatHeatingState"])
        let seatVent = seatActive(["lSeatVentilateState2", "rSeatVentilateState2", "pSeatVentilateState", "dSeatVentilateState"])

        return VehicleData(
            carName: textIn(["carName", "vehicleName", "nickName"]) ?? fallbackName,
            vin: textIn(["vin"]) ?? fallbackVin,
            speed: valid(number("speedCar")),
            odometerKm: valid(number("odometer")),
            rangeKm: valid(number("mileageSurplus") ?? number("comprehensiveMileageCltc")).map { Int($0) },
            fuelPercent: percent("oilSurplus") ?? percent("electricitySurplus"),
            averageFuel: valid(number("averageFuel")).flatMap { $0 > 0 ? $0 : nil },
            electric: number("oilSurplus") == nil && number("electricitySurplus") != nil,
            locked: locked,
            engineOn: isOpen("engineState"),
            online: isOn("online"),
            doors: ["frontLeftDoor", "frontRightDoor", "backLeftDoor", "backRightDoor"].map { isOpen($0) },
            trunkOpen: isOpen("trunkDoor"),
            hoodOpen: isOpen("hood"),
            liftgateOpen: liftgateOpen,
            windowStates: ["frontLeftWindowState", "frontRightWindowState",
                           "backLeftWindowState", "backRightWindowState"].map { int($0) },
            sunroofState: int("sunroofState"),
            tyrePressure: ["lFrontTyre", "rFrontTyre", "lRearTyre", "rRearTyre"].map { value2($0) },
            tyreTemp: ["lFrontTyreTemp", "rFrontTyreTemp", "lRearTyreTemp", "rRearTyreTemp"].map { value2($0) },
            airOn: isOpen("airState"),
            airTempLeft: valid(number("lAreaTemp")),
            airTempRight: valid(number("rAreaTemp")),
            airPurOn: isOpen("airPur"),
            frontWindowHeatOn: isOpen("fWinHeatingState"),
            seatHeatOn: seatHeat,
            seatVentOn: seatVent,
            latitude: valid(number("lat")),
            longitude: valid(number("lon")),
            updateTime: textIn(["time", "systemDatetime"]),
            rawJSON: prettyJSON(root)
        )
    }

    // MARK: - 内部工具

    private static func flatten(_ value: Any, into fields: inout [String: Any]) {
        if let object = value as? [String: Any] {
            for (key, child) in object {
                if isScalar(child) {
                    let normalized = normalize(key)
                    if fields[normalized] == nil { fields[normalized] = child }
                } else {
                    flatten(child, into: &fields)
                }
            }
        } else if let array = value as? [Any] {
            for child in array { flatten(child, into: &fields) }
        }
    }

    private static func isScalar(_ value: Any) -> Bool {
        value is String || value is NSNumber || value is Bool
    }

    private static func stringValue(_ value: Any) -> String? {
        if let text = value as? String { return text }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return number.boolValue ? "true" : "false"
            }
            return number.stringValue
        }
        if let flag = value as? Bool { return flag ? "true" : "false" }
        return nil
    }

    private static func normalize(_ value: String) -> String {
        String(value.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
            .lowercased()
    }

    private static func prettyJSON(_ object: [String: Any]) -> String {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object,
                                                     options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]),
              let text = String(data: data, encoding: .utf8) else {
            return "\(object)"
        }
        return text
    }
}
