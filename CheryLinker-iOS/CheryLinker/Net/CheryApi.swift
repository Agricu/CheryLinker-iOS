import CryptoKit
import Foundation

/// 奇瑞官方 App（com.digitalmall.chery 3.8.x）实际使用的 cloudrive 通道。
///
/// 由抓包 + Runner 原生层逆向我们确认的协议：
/// - POST https://cloudrivechery.mychery.com/cheryAppData/...
/// - 请求体是信封：{"appId","sign","version":"0100","requestId","data":"<业务JSON字符串>"}
/// - sign = UPPER(Base64(SHA256("appId=<APPID>&data=<业务JSON原串>&requestId=<requestId>&version=0100&secretKey=<SECRETKEY>")))
/// - 请求头：access_token = NTSP + JWT，userId = JWT 里的 dtspUserId，timestamp = 毫秒
/// - 响应也是信封，resultCode == "200" 为成功，业务数据在 data 字符串里
struct CheryApi {
    static let baseURL = "https://cloudrivechery.mychery.com"
    static let appID = "356309228802482809"
    static let appSecret = "Zm4LAgCQ1ArUG0lJD1RGxDSj1Q4x3ZiRYUaxgCypOCtt4dV48ruIgXJfZQSi3AKk"
    static let version = "0100"

    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.httpAdditionalHeaders = ["Accept": "application/json"]
        session = URLSession(configuration: configuration)
    }

    // MARK: - 业务接口

    /// 实时车况。返回业务 data 解析后的字典。
    func condition(token: String, vin: String) async throws -> [String: Any] {
        guard let userId = Self.dtspUserId(from: token) else {
            throw APIError("无法从 Token 解析用户 ID，请重新登录")
        }
        let payload = try Self.jsonString(["userId": userId, "vin": vin])
        let data = try await request(path: "/cheryAppData/vehicleRealtimeData/getVehicleConditionData",
                                     token: token,
                                     userId: userId,
                                     data: payload)
        guard let body = Self.object(from: data) else {
            throw APIError("云端未返回车况数据")
        }
        return body
    }

    /// MQTT 车控通道凭据（topic / 用户名 / 密码），保留给后续车控使用。
    func mqttCredential(token: String, vin: String) async throws -> [String: Any] {
        guard let userId = Self.dtspUserId(from: token) else {
            throw APIError("无法从 Token 解析用户 ID，请重新登录")
        }
        let payload = try Self.jsonString(["userId": userId, "vin": vin])
        let data = try await request(path: "/cheryAppData/baseData/mqttData",
                                     token: token,
                                     userId: userId,
                                     data: payload)
        return Self.object(from: data) ?? [:]
    }

    /// 车辆权限树（哪些车控功能已开通）。vehicleTypeId 未知时传 nil。
    func permissionList(token: String, vin: String, vehicleTypeId: String?) async throws -> [[String: Any]] {
        guard let userId = Self.dtspUserId(from: token) else {
            throw APIError("无法从 Token 解析用户 ID，请重新登录")
        }
        var body: [String: Any] = ["appRoleTypeList": [1], "userId": userId, "vin": vin]
        if let vehicleTypeId { body["vehicleTypeId"] = vehicleTypeId }
        let payload = try Self.jsonString(body)
        let data = try await request(path: "/cheryAppData/baseData/vehicle/permissionList",
                                     token: token,
                                     userId: userId,
                                     data: payload)
        return (try? JSONSerialization.jsonObject(with: Data(data.utf8))) as? [[String: Any]] ?? []
    }

    /// 下发车控指令。
    ///
    /// 官方 iOS App 的车控并不是 MQTT，而是与车况同一个 cloudrive 通道：
    /// 1) POST /cheryAppControl/vehicleRemoteControl/vehicleCommand/<指令名>
    ///    业务 data 形如 {"doorState":"1","userId":"…","vin":"…"}，云端返回 {"seq":"<uuid>"}
    /// 2) 再用 seq 轮询 POST /cheryAppControl/remoteResult/find
    ///    业务 data 形如 {"seq":"…","userId":"…","vin":"…"}，未执行完返回 resultCode 1008「无数据」
    ///
    /// 官方抓包里首次指令上游耗时约 9 秒，因此这里最多轮询 40 秒。
    func sendControl(token: String,
                     vin: String,
                     command: String,
                     params: [String: String] = [:]) async throws -> String {
        guard let userId = Self.dtspUserId(from: token) else {
            throw APIError("无法从 Token 解析用户 ID，请重新登录")
        }

        var body = params
        body["userId"] = userId
        body["vin"] = vin
        let payload = try Self.jsonString(body)
        let response = try await request(path: "/cheryAppControl/vehicleRemoteControl/vehicleCommand/\(command)",
                                         token: token,
                                         userId: userId,
                                         data: payload)
        guard let seq = Self.object(from: response)?.text("seq"), !seq.isEmpty else {
            throw APIError("云端已受理，但未返回指令编号")
        }

        let pollPayload = try Self.jsonString(["seq": seq, "userId": userId, "vin": vin])
        for _ in 0..<20 {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let text = try? await request(path: "/cheryAppControl/remoteResult/find",
                                                token: token,
                                                userId: userId,
                                                data: pollPayload),
                  let result = Self.object(from: text) else { continue }
            let detail = result.text("result", "resultDesc", "message") ?? ""
            // 官方云端成功回执就是裸的 "0"，别把 0 直接甩给用户看。
            if detail.isEmpty || detail == "0" || detail.lowercased() == "success" {
                return "指令已执行"
            }
            return detail
        }
        return "指令已下发，车辆未在 40 秒内回执，稍后刷新车况确认"
    }

    /// 云端没有独立车辆列表接口，车辆列表仍走手机号账号体系。
    func vehicleList(token: String, vin: String) async throws -> [VehicleItem] {
        []
    }

    // MARK: - 信封与签名

    private func request(path: String, token: String, userId: String, data: String) async throws -> String {
        let requestId = Self.randomRequestId()
        let sign = Self.sign(data: data, requestId: requestId)

        let envelope: [String: Any] = [
            "appId": Self.appID,
            "sign": sign,
            "version": Self.version,
            "requestId": requestId,
            "data": data
        ]

        var request = URLRequest(url: URL(string: Self.baseURL + path)!)
        request.httpMethod = "POST"
        request.setValue(token.hasPrefix("NTSP") ? token : "NTSP" + token, forHTTPHeaderField: "access_token")
        request.setValue(userId, forHTTPHeaderField: "userId")
        request.setValue(String(Int(Date().timeIntervalSince1970 * 1000)), forHTTPHeaderField: "timestamp")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("okhttp/4.9.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: envelope, options: [])

        let (raw, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw APIError("网络请求失败：HTTP \(http.statusCode)")
        }
        guard let root = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any] else {
            throw APIError("云端返回格式错误")
        }

        let code = root.text("resultCode") ?? ""
        guard code == "200" else {
            throw APIError(root.text("resultMessage") ?? "请求失败（\(code)）")
        }
        return root.text("data") ?? ""
    }

    /// sign = UPPER(Base64(SHA256(固定顺序拼接串)))，已用官方接口逐条验证通过。
    static func sign(data: String, requestId: String) -> String {
        let payload = "appId=\(appID)"
            + "&data=\(data)"
            + "&requestId=\(requestId)"
            + "&version=\(version)"
            + "&secretKey=\(appSecret)"
        let digest = SHA256.hash(data: Data(payload.utf8))
        return Data(digest).base64EncodedString().uppercased()
    }

    /// Token 形如 "NTSP"+JWT，解析 user_name 里的 dtspUserId 作为 userId 头。
    static func dtspUserId(from token: String) -> String? {
        var jwt = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if jwt.hasPrefix("NTSP") { jwt.removeFirst(4) }
        let parts = jwt.split(separator: ".")
        guard parts.count >= 2,
              let payloadData = base64URLDecode(String(parts[1])),
              let payload = (try? JSONSerialization.jsonObject(with: payloadData)) as? [String: Any] else {
            return nil
        }
        if let userName = payload.text("user_name"),
           let inner = (try? JSONSerialization.jsonObject(with: Data(userName.utf8))) as? [String: Any],
           let id = inner.text("dtspUserId", "userId") {
            return id
        }
        return payload.text("dtspUserId", "userId", "sub")
    }

    private static func object(from text: String) -> [String: Any]? {
        guard let value = try? JSONSerialization.jsonObject(with: Data(text.utf8)) else { return nil }
        return value as? [String: Any]
    }

    private static func base64URLDecode(_ text: String) -> Data? {
        var value = text.replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while value.count % 4 != 0 { value += "=" }
        return Data(base64Encoded: value)
    }

    private static func randomRequestId() -> String {
        (0..<32).map { _ in String(format: "%x", Int.random(in: 0..<16)) }.joined()
    }

    /// 稳定序列化：键排序 + 紧凑格式，保证签名的 data 与实际发送的字符串逐字节一致。
    static func jsonString(_ object: [String: Any]) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: object,
                                              options: [.sortedKeys, .withoutEscapingSlashes])
        guard let text = String(data: data, encoding: .utf8) else {
            throw APIError("参数序列化失败")
        }
        return text
    }
}
