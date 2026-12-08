import Foundation

/// 本机配置与缓存。凭据只写入 App 沙盒内的 UserDefaults，不经过任何第三方服务。
final class AppConfig {
    static let shared = AppConfig()

    static let defaultSecretKey = "Zm4LAgCQ1ArUG0lJD1RGxDSj1Q4x3ZiRYUaxgCypOCtt4dV48ruIgXJfZQSi3AKk"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// NTSP JWT，Authorization 头直接使用（不带 Bearer）。
    var token: String {
        get { defaults.string(forKey: "ntsp_token") ?? "" }
        set { defaults.set(newValue, forKey: "ntsp_token") }
    }

    /// 车况/车控签名密钥（奇瑞云端全局密钥，与账号无关）。
    var secretKey: String {
        get { defaults.string(forKey: "secret_key") ?? Self.defaultSecretKey }
        set { defaults.set(newValue, forKey: "secret_key") }
    }

    var vin: String {
        get { defaults.string(forKey: "vin") ?? "" }
        set { defaults.set(newValue, forKey: "vin") }
    }

    var phone: String {
        get { defaults.string(forKey: "phone") ?? "" }
        set { defaults.set(newValue, forKey: "phone") }
    }

    /// 奇瑞统一账号 accessToken，用于 token 失效时静默续绑，避免重复发短信。
    var uaaToken: String {
        get { defaults.string(forKey: "uaa_token") ?? "" }
        set { defaults.set(newValue, forKey: "uaa_token") }
    }

    var refreshToken: String {
        get { defaults.string(forKey: "uaa_refresh_token") ?? "" }
        set { defaults.set(newValue, forKey: "uaa_refresh_token") }
    }

    var carName: String {
        get { defaults.string(forKey: "car_name") ?? "奇瑞汽车" }
        set { defaults.set(newValue, forKey: "car_name") }
    }

    /// 账号模式 = 走 chery-cloud-sdk；manual = 手动填 Token/VIN，仍走 cloudrive 通道。
    var authMode: String {
        get { defaults.string(forKey: "auth_mode") ?? "" }
        set { defaults.set(newValue, forKey: "auth_mode") }
    }

    var isAccountMode: Bool { authMode == "account" }
    var isManualMode: Bool { authMode == "manual" }

    var lastDataJSON: String {
        get { defaults.string(forKey: "last_data") ?? "" }
        set { defaults.set(newValue, forKey: "last_data") }
    }

    /// 首页主视觉：0 星夜蓝紫，1 深海青，2 暮光紫。
    var heroStyle: Int {
        get { defaults.integer(forKey: "hero_style") }
        set { defaults.set(newValue, forKey: "hero_style") }
    }

    var isConfigured: Bool {
        if isAccountMode { return KeychainStore.load() != nil && !vin.isEmpty }
        return !token.isEmpty && !secretKey.isEmpty && !vin.isEmpty
    }

    var hasSession: Bool {
        if isAccountMode { return KeychainStore.load() != nil }
        return isConfigured
    }

    func clear() {
        token = ""
        vin = ""
        uaaToken = ""
        refreshToken = ""
        authMode = ""
        carName = "奇瑞汽车"
        lastDataJSON = ""
    }
}
