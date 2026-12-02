import Foundation
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var needsLogin: Bool
    @Published var phone: String
    @Published var token: String
    @Published var secretKey: String
    @Published var vin: String
    @Published var carName: String

    @Published var vehicles: [VehicleItem] = []
    @Published var vehicle: VehicleData?
    @Published var loading = false
    @Published var message = ""
    @Published var rawExpanded = false

    @Published var codeSending = false
    @Published var codeCooldown = 0
    @Published var loginLoading = false
    @Published var authMessage = ""

    @Published var heroStyle: Int

    private let config = AppConfig.shared
    private var codeTask: Task<Void, Never>?

    init() {
        phone = config.phone
        token = config.token
        secretKey = config.secretKey
        vin = config.vin
        carName = config.carName
        heroStyle = config.heroStyle
        needsLogin = !config.hasSession

        if let data = config.lastDataJSON.data(using: .utf8),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            vehicle = VehicleParser.parse(root: root, fallbackName: config.carName, fallbackVin: config.vin)
        }

        // 上次已拿到账号 token 但没完成车辆绑定：静默续上，不再发短信。
        if !config.uaaToken.isEmpty && !config.hasSession {
            Task { await resumeBind() }
        }
    }

    var isConfigured: Bool { config.isConfigured }

    // MARK: - 登录

    func sendLoginCode(_ input: String) {
        let mobile = input.filter(\.isNumber)
        guard mobile.count == 11 else {
            authMessage = "请输入 11 位手机号"
            return
        }
        guard !codeSending, codeCooldown == 0 else { return }

        Task {
            codeSending = true
            authMessage = "正在发送验证码…"
            do {
                try await UaaApi().sendLoginCode(mobile: mobile)
                phone = mobile
                config.phone = mobile
                codeSending = false
                authMessage = "验证码已发送"
                startCooldown()
            } catch {
                codeSending = false
                authMessage = friendly(error)
            }
        }
    }

    func login(code: String) {
        let mobile = phone.filter(\.isNumber)
        guard mobile.count == 11 else {
            authMessage = "请输入 11 位手机号"
            return
        }
        guard code.trimmingCharacters(in: .whitespaces).count >= 4 else {
            authMessage = "请输入短信验证码"
            return
        }
        guard !loginLoading else { return }

        Task {
            loginLoading = true
            authMessage = "正在登录…"
            do {
                let session = try await UaaApi().loginByCode(mobile: mobile, code: code.trimmingCharacters(in: .whitespaces))
                config.uaaToken = session.accessToken
                config.refreshToken = session.refreshToken
                config.phone = mobile
                phone = mobile
                await bindVehicles(accessToken: session.accessToken)
            } catch {
                loginLoading = false
                authMessage = friendly(error)
            }
        }
    }

    /// 用已保存的账号 token 重新完成车辆绑定，不需要验证码。
    private func resumeBind() async {
        loginLoading = true
        authMessage = "正在恢复上次登录…"
        await bindVehicles(accessToken: config.uaaToken)
    }

    private func bindVehicles(accessToken: String) async {
        do {
            let list = (try? await UaaApi().vehicleList(accessToken: accessToken)) ?? []
            vehicles = list
            if let target = list.first {
                authMessage = "正在绑定 \(target.name)…"
            } else {
                authMessage = "正在获取车辆凭证…"
            }

            let tsp = try await UaaApi().tspToken(accessToken: accessToken)
            config.token = tsp
            token = tsp
            if config.secretKey.isEmpty { config.secretKey = AppConfig.defaultSecretKey }
            secretKey = config.secretKey

            if let target = list.first {
                config.vin = target.vin
                config.carName = target.name
                vin = target.vin
                carName = target.name
            }
            needsLogin = false
            loginLoading = false
            authMessage = ""

            guard !list.isEmpty else {
                message = "登录成功，但账号下未找到车辆，请在设置里手动填写 VIN"
                return
            }
            try await loadVehicle()
            message = "登录成功，车辆状态已更新"
            Haptics.success()
        } catch {
            loginLoading = false
            let text = friendly(error)
            if config.hasSession {
                needsLogin = false
                message = text
            } else {
                needsLogin = true
                authMessage = text
            }
        }
    }

    private func startCooldown() {
        codeTask?.cancel()
        codeTask = Task { [weak self] in
            guard let self else { return }
            for left in stride(from: 60, through: 1, by: -1) {
                if Task.isCancelled { return }
                self.codeCooldown = left
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            self.codeCooldown = 0
        }
    }

    private func friendly(_ error: Error) -> String {
        let raw = (error as? APIError)?.message ?? error.localizedDescription
        if raw.contains("sms.captcha.only.three") {
            return "验证码发送过于频繁（1 小时最多 3 条），稍后再试；之前收到的验证码仍可直接登录"
        }
        if raw.lowercased().contains("captcha") {
            return "验证码错误或已过期，请重新获取"
        }
        if raw.contains("A00082") {
            return "已有指令正在下发，请稍后再试"
        }
        return raw.isEmpty ? "操作失败，请重试" : raw
    }

    // MARK: - 车况

    func refresh() async {
        guard config.isConfigured else {
            message = "请先完成登录，或在设置里手动填写 Token / VIN"
            return
        }
        loading = true
        message = "正在刷新车辆状态…"
        do {
            try await loadVehicle()
            message = "车辆状态已更新"
        } catch {
            message = friendly(error)
        }
        loading = false
    }

    private func loadVehicle() async throws {
        let body = try await CheryApi().condition(token: config.token,
                                                  vin: config.vin)
        let parsed = VehicleParser.parse(root: body, fallbackName: config.carName, fallbackVin: config.vin)
        config.lastDataJSON = parsed.rawJSON
        config.carName = parsed.carName
        carName = parsed.carName
        vehicle = parsed
    }

    // MARK: - 车控

    func control(label: String, command: String, params: [String: String] = [:]) {
        guard config.isConfigured else {
            message = "请先完成配置并读取一次车辆状态"
            return
        }
        guard !loading else { return }

        Task {
            loading = true
            message = "正在下发「\(label)」…"
            Haptics.tap()
            do {
                let result = try await CheryApi().sendControl(token: config.token,
                                                              vin: config.vin,
                                                              command: command,
                                                              params: params)
                try? await loadVehicle()

                // 解锁/上锁再用车况里的 doorLock 复核一次，避免只报云端回执。
                if command == "doorState", let want = params["doorState"] {
                    let expectLocked = (want == "0")
                    if let locked = vehicle?.locked {
                        if locked == expectLocked {
                            message = "「\(label)」成功，车锁现在\(locked ? "已闭锁" : "未闭锁")"
                        } else {
                            message = "「\(label)」云端已受理，但车况仍是\(locked ? "已闭锁" : "未闭锁")，车辆可能离线或指令未生效"
                        }
                    } else {
                        message = "「\(label)」\(result)"
                    }
                } else {
                    message = "「\(label)」\(result)"
                }
                Haptics.success()
            } catch {
                message = friendly(error)
                Haptics.warning()
            }
            loading = false
        }
    }

    // MARK: - 车辆与配置

    func selectVehicle(_ item: VehicleItem) {
        guard !loading, item.vin != config.vin else { return }
        config.vin = item.vin
        config.carName = item.name
        vin = item.vin
        carName = item.name

        Task {
            loading = true
            message = "正在切换车辆…"
            do {
                try await loadVehicle()
                message = "已切换到 \(item.name)"
            } catch {
                message = friendly(error)
            }
            loading = false
        }
    }

    func saveManual() {
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSecret = secretKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedVIN = vin.uppercased().filter { $0.isLetter || $0.isNumber }

        guard !trimmedToken.isEmpty else {
            message = "请填写 NTSP Token"
            return
        }
        guard trimmedVIN.count == 17 else {
            message = "请填写 17 位 VIN"
            return
        }

        config.token = trimmedToken
        config.secretKey = trimmedSecret.isEmpty ? AppConfig.defaultSecretKey : trimmedSecret
        config.vin = trimmedVIN
        token = trimmedToken
        secretKey = config.secretKey
        vin = trimmedVIN
        needsLogin = false

        Task {
            loading = true
            message = "正在读取车辆状态…"
            let list = (try? await CheryApi().vehicleList(token: trimmedToken, vin: trimmedVIN)) ?? []
            if !list.isEmpty { vehicles = list }
            if let match = list.first(where: { $0.vin == trimmedVIN }) {
                config.carName = match.name
                carName = match.name
            }
            do {
                try await loadVehicle()
                message = "车辆状态已更新"
                rawExpanded = false
                Haptics.success()
            } catch {
                message = friendly(error)
            }
            loading = false
        }
    }

    func setHeroStyle(_ style: Int) {
        heroStyle = style
        config.heroStyle = style
    }

    /// 高级入口：不登录，直接进入手动填凭据模式。
    func useManualConfig() {
        needsLogin = false
        authMessage = ""
        message = "请在设置中填写 NTSP Token、secretKey 与 17 位 VIN"
    }

    func logout() {
        codeTask?.cancel()
        config.clear()
        vehicle = nil
        vehicles = []
        token = ""
        secretKey = config.secretKey
        vin = ""
        carName = "奇瑞汽车"
        authMessage = "已退出登录"
        needsLogin = true
    }

    func clearMessage() {
        message = ""
    }
}
