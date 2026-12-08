import CheryVehicleSDK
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

    @Published var codeSending = false
    @Published var codeCooldown = 0
    @Published var loginLoading = false
    @Published var authMessage = ""
    @Published var captchaPresented = false
    @Published var sliderSession: SliderSession?

    @Published var heroStyle: Int

    private let config = AppConfig.shared
    private var codeTask: Task<Void, Never>?
    private var pendingMobile = ""

    init() {
        phone = config.phone
        token = config.token
        secretKey = config.secretKey
        vin = config.vin
        carName = config.carName
        heroStyle = config.heroStyle

        // 旧版账号登录只存了 uaaToken：升级后统一转账号模式，Keychain 里没有 SDK 会话，重新登录一次即可。
        if !config.uaaToken.isEmpty && config.authMode.isEmpty {
            config.authMode = "account"
        }

        needsLogin = !config.hasSession

        if let data = config.lastDataJSON.data(using: .utf8),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            vehicle = VehicleParser.parse(root: root, fallbackName: config.carName, fallbackVin: config.vin)
        }

        // Keychain 里还有 SDK 会话：直接续上车辆列表和车况，不需要再发短信。
        if config.isAccountMode, CheryCloud.shared.hasSession {
            Task { await restoreAccount() }
        }
    }

    var isConfigured: Bool { config.isConfigured }
    var isAccountMode: Bool { config.isAccountMode }

    // MARK: - 登录

    func sendLoginCode(_ input: String) {
        let mobile = input.filter(\.isNumber)
        guard mobile.count == 11 else {
            authMessage = "请输入 11 位手机号"
            return
        }
        guard !codeSending, codeCooldown == 0 else { return }

        // 每次发码都新建一次性滑块会话，回调成功后由本次操作消费。
        do {
            sliderSession = try CheryCloud.shared.startSlider(phone: mobile)
            pendingMobile = mobile
            authMessage = ""
            captchaPresented = true
        } catch {
            authMessage = CheryCloud.describe(error)
        }
    }

    /// 滑块页回调：失败表示用户取消、超时或页面异常，都不发短信。
    func finishCaptcha(_ result: Result<SliderSession, Error>) {
        captchaPresented = false
        sliderSession = nil

        switch result {
        case .failure:
            authMessage = "已取消安全验证"
        case .success(let session):
            sendCode(with: session)
        }
    }

    private func sendCode(with slider: SliderSession) {
        let mobile = pendingMobile
        guard mobile.count == 11 else { return }

        Task {
            codeSending = true
            authMessage = "正在发送验证码…"
            do {
                try await CheryCloud.shared.sendCode(phone: mobile, slider: slider)
                phone = mobile
                config.phone = mobile
                codeSending = false
                authMessage = "验证码已发送"
                startCooldown()
            } catch {
                codeSending = false
                authMessage = CheryCloud.describe(error)
            }
        }
    }

    func login(code: String) {
        let mobile = phone.filter(\.isNumber)
        guard mobile.count == 11 else {
            authMessage = "请输入 11 位手机号"
            return
        }
        let trimmed = code.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 4 else {
            authMessage = "请输入短信验证码"
            return
        }
        guard !loginLoading else { return }

        Task {
            loginLoading = true
            authMessage = "正在登录…"
            do {
                // SDK 里 template 是 register_verification_code，验证码登录字段是 verificationCode。
                try await CheryCloud.shared.login(phone: mobile, code: trimmed)
                phone = mobile
                config.phone = mobile
                config.authMode = "account"
                await loadVehiclesAndState()
            } catch {
                loginLoading = false
                authMessage = CheryCloud.describe(error)
            }
        }
    }

    private func restoreAccount() async {
        loginLoading = true
        authMessage = "正在恢复上次登录…"
        await loadVehiclesAndState()
    }

    private func loadVehiclesAndState() async {
        do {
            let list = try await CheryCloud.shared.vehicles()
            vehicles = list
            guard let target = list.first(where: { $0.isDefault }) ?? list.first else {
                loginLoading = false
                needsLogin = false
                authMessage = ""
                message = "登录成功，但账号下未找到车辆，请在设置里手动填写 VIN"
                return
            }

            authMessage = "正在绑定 \(target.name)…"
            config.vin = target.vin
            config.carName = target.name
            vin = target.vin
            carName = target.name
            needsLogin = false
            loginLoading = false
            authMessage = ""

            try await loadVehicle()
            message = "登录成功，车辆状态已更新"
            Haptics.success()
        } catch {
            loginLoading = false
            let text = CheryCloud.describe(error)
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
            message = CheryCloud.describe(error)
        }
        loading = false
    }

    private func loadVehicle() async throws {
        let root: [String: Any]
        if config.isAccountMode {
            root = try await CheryCloud.shared.state(vin: config.vin)
        } else {
            root = try await CheryApi().condition(token: config.token, vin: config.vin)
        }

        let parsed = VehicleParser.parse(root: root, fallbackName: config.carName, fallbackVin: config.vin)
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
                let result: String
                if config.isAccountMode {
                    result = try await CheryCloud.shared.control(command: command,
                                                                 params: params,
                                                                 vin: config.vin)
                } else {
                    result = try await CheryApi().sendControl(token: config.token,
                                                              vin: config.vin,
                                                              command: command,
                                                              params: params)
                }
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
                message = CheryCloud.describe(error)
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
                message = CheryCloud.describe(error)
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
        config.authMode = "manual"
        token = trimmedToken
        secretKey = config.secretKey
        vin = trimmedVIN
        needsLogin = false

        Task {
            loading = true
            message = "正在读取车辆状态…"
            do {
                try await loadVehicle()
                message = "车辆状态已更新"
                Haptics.success()
            } catch {
                message = CheryCloud.describe(error)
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
        config.authMode = "manual"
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
        Task { await CheryCloud.shared.logout() }
    }

    func clearMessage() {
        message = ""
    }
}
