import Foundation

/// 奇瑞统一账号（UAA）链路，实测步骤：
/// 1. POST uaa2c.chery.cn/api/v1/common/mobile/sms            发送短信验证码
/// 2. POST uaa2c.chery.cn/api/v1/uaa/mobile/mobile-code-login 验证码登录，返回 accessToken
/// 3. GET  mobile-consumer-sapp.chery.cn/.../car-manage/list  车辆列表
/// 4. POST mobile-consumer-sapp.chery.cn/.../getTspSdkToken   换取 NTSP sdk_token
struct UaaApi {
    struct LoginSession {
        let accessToken: String
        let refreshToken: String
    }

    private static let uaaHost = "https://uaa2c.chery.cn"
    private static let smsURL = "\(uaaHost)/api/v1/common/mobile/sms"
    private static let loginURL = "\(uaaHost)/api/v1/uaa/mobile/mobile-code-login"
    private static let carHost = "https://mobile-consumer-sapp.chery.cn"
    private static let carListPath = "/web/chery/car-service/v2/car-manage/list"
    private static let tspPath = "/web/chery/car-service/v2/car-appsdk/getTspSdkToken"

    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.httpAdditionalHeaders = ["Accept": "application/json"]
        session = URLSession(configuration: configuration)
    }

    func sendLoginCode(mobile: String) async throws {
        _ = try await post(url: Self.smsURL,
                           body: ["mobile": mobile, "template": "login"],
                           accessToken: nil)
    }

    func loginByCode(mobile: String, code: String) async throws -> LoginSession {
        // 字段名必须是 verificationCode，写成 code 会返回「请输入验证码」。
        let root = try await post(url: Self.loginURL,
                                  body: ["mobile": mobile, "verificationCode": code],
                                  accessToken: nil)
        guard let data = root.dictionary("data"),
              let accessToken = data.text("accessToken", "access_token") else {
            throw APIError("登录成功但未返回账号凭证")
        }
        return LoginSession(accessToken: accessToken,
                            refreshToken: data.text("refreshToken", "refresh_token") ?? "")
    }

    func vehicleList(accessToken: String) async throws -> [VehicleItem] {
        var request = URLRequest(url: URL(string: Self.carHost + Self.carListPath)!)
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("okhttp/4.9.0", forHTTPHeaderField: "User-Agent")

        let root = try await execute(request)
        var items: [VehicleItem] = []
        collectVehicles(root, into: &items)
        guard !items.isEmpty else { throw APIError("账号下未找到车辆") }
        return items.sorted { $0.isDefault && !$1.isDefault }
    }

    func tspToken(accessToken: String) async throws -> String {
        let root = try await post(url: Self.carHost + Self.tspPath,
                                  body: [:],
                                  accessToken: accessToken)
        guard let data = root.dictionary("data"),
              let token = data.text("sdk_token", "tspSdkToken", "tspToken") else {
            throw APIError("未获取到车辆凭证")
        }
        return token
    }

    // MARK: - 内部实现

    private func post(url: String, body: [String: Any], accessToken: String?) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: url)!)
        request.httpMethod = "POST"
        request.setValue("application/json;charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.setValue("okhttp/4.9.0", forHTTPHeaderField: "User-Agent")
        if let accessToken, !accessToken.isEmpty {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSON.encode(body)
        return try await execute(request)
    }

    private func execute(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await session.data(for: request)
        let http = response as? HTTPURLResponse
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        if let http, !(200...299).contains(http.statusCode) {
            let detail = json?.text("error", "message") ?? "网络请求失败：HTTP \(http.statusCode)"
            throw APIError(detail)
        }
        guard let json else { throw APIError("账号服务返回格式错误") }

        let status = JSON.int(json["status"]) ?? 200
        if status != 200 {
            throw APIError(json.text("error", "message") ?? "请求失败（\(status)）")
        }
        return json
    }

    private func collectVehicles(_ value: Any, into output: inout [VehicleItem]) {
        if let object = value as? [String: Any] {
            if let vin = object.text("vin"), vin.count == 17 {
                output.append(
                    VehicleItem(
                        vin: vin,
                        name: object.text("standardName", "nickName", "vehicleName", "insideName") ?? "奇瑞汽车",
                        plate: object.text("licensenum", "plateNum", "plateNo", "licensePlate") ?? "",
                        isDefault: JSON.int(object["isDefault"]) == 1
                    )
                )
            }
            for (_, child) in object { collectVehicles(child, into: &output) }
        } else if let array = value as? [Any] {
            for child in array { collectVehicles(child, into: &output) }
        }
    }
}
