import CheryVehicleSDK
import Foundation
import SwiftUI

typealias CheryJSON = CheryVehicleSDK.JSON

/// 账号模式的唯一入口：登录、车况、车控全部经 chery-cloud-sdk 的 `CheryClient`。
/// SDK 负责 app_body_key 加密封装、NTSP/DTSP/STSP 分流与回执语义，App 只做参数映射和展示。
@MainActor
final class CheryCloud {
    static let shared = CheryCloud()

    private var client: CheryClient?

    /// Keychain 里有会话就认为账号模式可用，不必等网络。
    var hasSession: Bool { KeychainStore.load() != nil }

    func startSlider(phone: String) throws -> SliderSession {
        try SliderSession(phone: phone)
    }

    // MARK: - 登录

    func sendCode(phone: String, slider: SliderSession) async throws {
        let client = try await activeClient()
        _ = try await client.sendSMSCode(phone: phone, slider: slider)
    }

    func login(phone: String, code: String) async throws {
        let client = try await activeClient()
        try await client.loginSMS(phone: phone, code: code)
        try await persist(client)
    }

    func logout() async {
        if let client { try? await client.clearSession() }
        client = nil
        KeychainStore.delete()
    }

    // MARK: - 车辆

    func vehicles() async throws -> [VehicleItem] {
        let client = try await activeClient()
        let list = try await client.vehicles()
        return list.compactMap { item -> VehicleItem? in
            let vin = item["vin"].text
            guard vin.count == 17 else { return nil }
            return VehicleItem(vin: vin,
                               name: Self.firstText(item, ["standardName", "nickName", "vehicleName", "insideName"]) ?? "奇瑞汽车",
                               plate: Self.firstText(item, ["licensenum", "plateNum", "plateNo", "licensePlate"]) ?? "",
                               isDefault: item["isDefault"].text == "1")
        }.sorted { $0.isDefault && !$1.isDefault }
    }

    // MARK: - 车况

    func state(vin: String) async throws -> [String: Any] {
        let client = try await activeClient()
        let value = try await client.state(vin: vin.isEmpty ? nil : vin)
        guard let object = Self.dictionary(value) else { throw APIError("车况数据格式异常") }
        return object
    }

    // MARK: - 车控

    /// 把界面的指令名映射到 SDK 的命名控制，并等一次回执。
    func control(command: String, params: [String: String], vin: String) async throws -> String {
        let client = try await activeClient()
        let ticket: CommandTicket

        switch command {
        case "doorState":
            if params["doorState"] == "1" {
                ticket = try await client.unlock(vin: vin, allowUnverified: true)
            } else {
                ticket = try await client.lock(vin: vin)
            }

        case "liftgateOperateState":
            ticket = try await client.controlTailgate(mode: params["liftgateOperateState"] == "1" ? "open" : "close",
                                                      vin: vin,
                                                      allowUnverified: true)

        case "airState":
            var fields: [String: CheryJSON] = ["airControlType": .string(params["airState"] == "1" ? "1" : "0")]
            if params["airState"] == "1" {
                fields["airType"] = .string("0")
                fields["temperature"] = .string("24")
                fields["times"] = .string("10")
            }
            ticket = try await client.controls.air(fields, vin: vin, allowUnverified: true)

        case "findCar":
            ticket = try await client.controls.findCar(["controlType": .number(1)], vin: vin, allowUnverified: true)

        case "windowState":
            // 界面 2 = 关闭，1 = 通风；SDK 对应 close / vent。
            ticket = try await client.controlWindows(mode: params["windowState"] == "2" ? "close" : "vent", vin: vin)

        case "sunroofOperateState":
            // skylightType 0 = 前部天窗，controlType 0 = 关闭、1 = 开启。
            ticket = try await client.controls.sunroof(
                ["skylightType": .string("0"),
                 "controlType": .string(params["sunroofOperateState"] == "1" ? "0" : "1")],
                vin: vin, allowUnverified: true)

        default:
            throw APIError("SDK 暂不支持该指令：\(command)")
        }

        do {
            let result = try await client.waitForCommand(ticket, timeout: 30, interval: 2)
            return Self.describe(result)
        } catch let error as CheryError {
            switch error {
            case .timeout:
                throw APIError("指令已下发，车辆未在 30 秒内回执，建议刷新车况后再确认（指令编号 \(ticket.seq)）")
            case .uncertain:
                throw APIError("指令结果不确定，请刷新车况确认，不要重复下发（指令编号 \(ticket.seq)）")
            default:
                throw error
            }
        }
    }

    // MARK: - 内部

    private func activeClient() async throws -> CheryClient {
        if let client { return client }

        let value = try CheryClient(config: .bundled())
        if let text = KeychainStore.load(),
           let data = text.data(using: .utf8),
           let session = try? JSONDecoder().decode(CheryVehicleSDK.Session.self, from: data) {
            try await value.importSession(session)
        } else {
            KeychainStore.delete()
        }
        client = value
        return value
    }

    private func persist(_ client: CheryClient) async throws -> Void {
        let session = await client.exportSession()
        guard let data = try? JSONEncoder().encode(session),
              let text = String(data: data, encoding: .utf8),
              KeychainStore.save(text) else {
            throw APIError("会话写入 Keychain 失败")
        }
    }

    private static func firstText(_ item: CheryJSON, _ keys: [String]) -> String? {
        for key in keys {
            let text = item[key].text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { return text }
        }
        return nil
    }

    private static func dictionary(_ value: CheryJSON) -> [String: Any]? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func describe(_ result: CommandResult) -> String {
        switch result.status {
        case "success":
            return "指令已执行"
        case "failed":
            let reason = result.reasons.map(\.text).filter { !$0.isEmpty }.joined(separator: " / ")
            return reason.isEmpty ? "指令执行失败（\(result.result)）" : "指令执行失败：\(reason)"
        default:
            return result.message.isEmpty ? "云端已受理，等待车辆执行" : result.message
        }
    }

    /// SDK 错误翻成用户看得懂的一句话。
    static func describe(_ error: Error) -> String {
        if let api = error as? APIError { return api.message }
        if let slider = error as? SliderVerificationError {
            switch slider {
            case .invalidInput: return "手机号格式不正确"
            case .invalidState: return "安全验证已失效，请重新获取验证码"
            case .untrustedSource: return "验证页面来源异常，请重试"
            case .failed: return "人机校验未通过，请重新滑动验证"
            }
        }
        guard let chery = error as? CheryError else {
            return error.localizedDescription
        }
        switch chery {
        case .invalidInput: return "请求参数不合法"
        case .authentication: return "登录状态已失效，请重新登录"
        case .protocolError: return "云端返回格式异常"
        case .transport: return "网络请求失败，请检查网络"
        case .http(let code): return "服务异常（HTTP \(code)）"
        case .business(let code):
            if code == "A00082" { return "已有指令正在下发，请稍后再试" }
            if code.contains("sms.captcha.only.three") { return "验证码发送过于频繁（每小时最多 3 条）" }
            if code.lowercased().contains("slide.verify") { return "人机校验未通过，请重新滑动验证" }
            return "云端拒绝（\(code)）"
        case .unsupported: return "该车辆或该指令暂不支持"
        case .busy: return "上一个请求还没结束，请稍候"
        case .uncertain: return "指令结果不确定，请刷新车况确认，勿重复下发"
        case .timeout: return "等待回执超时，请稍后查询车况"
        }
    }
}

/// 登录页的滑块弹层，避免各个 View 直接 import SDK。
struct CherySliderGate: View {
    let session: SliderSession
    let onFinish: (Result<SliderSession, Error>) -> Void

    var body: some View {
        SliderCaptchaView(session: session, completion: onFinish)
    }
}
