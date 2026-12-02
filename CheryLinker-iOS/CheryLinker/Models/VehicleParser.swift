import Foundation

/// 车况 JSON 解析：不同车型字段名不一致，这里做多候选 + 模糊匹配。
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
            for name in names {
                let normalized = normalize(name)
                for (key, value) in fields {
                    if normalized.count >= 5 && (key.hasSuffix(normalized) || normalized.hasSuffix(key)) {
                        return value
                    }
                    if normalized.count >= 8 && (key.contains(normalized) || normalized.contains(key)) {
                        return value
                    }
                }
            }
            return nil
        }

        func text(_ names: [String]) -> String? {
            guard let value = lookup(names) else { return nil }
            guard let text = stringValue(value)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { return nil }
            return text
        }

        func number(_ names: [String]) -> Double? {
            guard let text = text(names) else { return nil }
            return Double(text.replacingOccurrences(of: ",", with: "."))
        }

        /// 纯电车油量是无效哨兵值（65535 / 0xFFFF），超出 0..100 一律当无数据。
        func percent(_ names: [String]) -> Double? {
            guard let value = number(names), (0.0...100.0).contains(value) else { return nil }
            return value
        }

        func int(_ names: [String]) -> Int? {
            guard let value = number(names) else { return nil }
            return Int(value)
        }

        func bool(_ names: [String]) -> Bool? {
            guard let raw = text(names)?.lowercased() else { return nil }
            switch raw {
            case "true", "1", "yes", "on", "open", "开启", "是", "在线":
                return true
            case "false", "0", "no", "off", "close", "closed", "关闭", "否", "离线":
                return false
            default:
                return nil
            }
        }

        func text(_ names: String...) -> String? { text(names) }
        func number(_ names: String...) -> Double? { number(names) }
        func percent(_ names: String...) -> Double? { percent(names) }
        func int(_ names: String...) -> Int? { int(names) }
        func bool(_ names: String...) -> Bool? { bool(names) }

        // doorLock: 0 = 已锁，1 = 未锁；车门字段 0 = 关闭。
        let locked: Bool?
        switch int("doorLock") {
        case 0: locked = true
        case 1: locked = false
        default: locked = bool("locked", "lockStatus", "centralLockStatus", "doorLockStatus")
        }

        let doorKeys = ["frontLeftDoor", "frontRightDoor", "backLeftDoor", "backRightDoor", "trunkDoor", "hood"]
        let doorStates = doorKeys.compactMap { int($0) }
        let anyDoorOpen: Bool?
        if doorStates.isEmpty {
            anyDoorOpen = bool("doorOpen", "anyDoorOpen", "doorStatus")
        } else {
            anyDoorOpen = doorStates.contains { $0 != 0 }
        }

        let engineOn: Bool?
        switch int("engineState", "powerOnSts") {
        case 1: engineOn = true
        case 0: engineOn = false
        default: engineOn = bool("engineOn", "engineStatus")
        }

        let charging: Bool?
        switch int("chargingGun") {
        case 1: charging = true
        case 0: charging = false
        default: charging = bool("charging", "chargeStatus", "chargingStatus", "isCharging")
        }

        return VehicleData(
            carName: text("carName", "vehicleName", "nickName", "modelName") ?? fallbackName,
            vin: text("vin") ?? fallbackVin,
            rangeKm: int("comprehensiveMileageCltc", "electricitymileageCltc", "comprehensiveMileage",
                         "comprehensiveMileageWltc", "drivingRange", "enduranceMileage",
                         "remainingMileage", "totalRange"),
            fuelRangeKm: int("fuelRange", "fuelEnduranceMileage", "oilEnduranceMileage"),
            electricRangeKm: int("electricitymileageCltc", "pureElectricRange", "electricitymileageWltc",
                                 "electricRange", "evRange", "batteryRange", "electricEnduranceMileage"),
            fuelPercent: percent("fuelPercent", "fuelLevel", "remainingFuel", "oilPercent",
                                 "oilSurplus", "fuelLevelPrc"),
            batteryPercent: percent("electricitySurplus", "soc", "batteryPercent", "electricPercent",
                                    "remainingPower", "batterySoc", "batteryPackPrc"),
            odometerKm: number("odometer", "totalMileage", "mileage", "travelMileage"),
            fuelConsumption: number("avgFuelConsumption", "averageFuelConsumption", "fuelConsumption")
                .flatMap { $0 > 0 ? $0 : nil },
            speed: number("speedCar", "speed", "vehicleSpeed"),
            locked: locked,
            anyDoorOpen: anyDoorOpen,
            engineOn: engineOn,
            online: bool("online", "onlineStatus", "isOnline"),
            charging: charging,
            interiorTemperature: number("inCarTemperature", "interiorTemperature", "insideTemperature"),
            exteriorTemperature: number("exteriorTemperature", "outdoorTemperature", "outsideTemperature"),
            frontLeftTyre: number("leftFrontTyrekPa", "frontLeftTyrePressure", "flTirePressure",
                                  "leftFrontTirePressure", "tirePressureFl"),
            frontRightTyre: number("rightFrontTyrekPa", "frontRightTyrePressure", "frTirePressure",
                                   "rightFrontTirePressure", "tirePressureFr"),
            rearLeftTyre: number("leftRearTyrekPa", "rearLeftTyrePressure", "rlTirePressure",
                                 "leftRearTirePressure", "tirePressureRl"),
            rearRightTyre: number("rightRearTyrekPa", "rearRightTyrePressure", "rrTirePressure",
                                  "rightRearTirePressure", "tirePressureRr"),
            latitude: number("lat", "latitude"),
            longitude: number("lon", "lng", "longitude"),
            windowStates: ["frontLeftWindowState", "frontRightWindowState",
                           "backLeftWindowState", "backRightWindowState"].map { int($0) },
            sunroofState: int("sunroofState"),
            updateTime: text("time", "updateTime", "dataTime", "lastUpdateTime", "uploadTime"),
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
