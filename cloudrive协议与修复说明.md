# cloudrive 通道逆向与「没有权限」修复说明

## 1. 结论：为什么移植版显示没有权限

移植版（1.0.0）调用的是 `app-lioncloud.mychery.com`（LionCloud 网关），签名方式是旧的 `HMAC-SHA256 + nonce/timestamp/x-App-Id`。

官方 App 3.8.x 的车况、权限、远端控制全部走另一个网关：

| 项目 | 移植版 1.0.0 | 官方 App |
| --- | --- | --- |
| 域名 | app-lioncloud.mychery.com | cloudrivechery.mychery.com |
| 路径 | /asd/v1/rt/data、/asc/v1/vc/* | /cheryAppData/... |
| 身份头 | Authorization: NTSP … | access_token: NTSP+JWT、userId |
| 签名 | HMAC-SHA256(body 排序串 + secretKey + nonce + timestamp + x-App-Id) | SHA256(固定拼接串) → Base64 → 转大写 |

同一台车在 LionCloud 网关没有授权记录，所以服务端返回「没有权限」；而官方 App 走 cloudrive，同一个账号权限完整（抓包里 35 条签名请求全部 `resultCode=200`，没有任何一条无权限响应）。也就是说：**账号和车辆都没问题，是端口选错了网关。**

## 2. cloudrive 协议（已用真实服务端逐条验证）

### 2.1 请求信封

```json
{
  "appId": "356309228802482809",
  "sign": "<44 位大写 Base64>",
  "version": "0100",
  "requestId": "<32 位小写 hex>",
  "data": "<业务参数的 JSON 字符串>"
}
```

### 2.2 签名算法

```
payload = "appId=" + APPID
        + "&data=" + <业务 data 原串，不做 URL 编码>
        + "&requestId=" + <本次 requestId>
        + "&version=0100"
        + "&secretKey=" + <APP_SECRET>
sign = Base64( SHA256( payload ) ).uppercased()
```

- `APPID = 356309228802482809`
- `APP_SECRET = <官方客户端内置的全局签名密钥>`（自官方包提取，非账号密钥）
- 注意：是**纯 SHA256**，不是 HMAC；`secretKey` 作为明文拼在串尾。
- 签名覆盖 `appId / data / requestId / version` 四项：改动任意一项，服务端返回 `resultCode=1000 请求参数校验加签参数sign失败`。请求头 `timestamp` 不参与签名。
- `data` 必须与信封里 `data` 字段**逐字节一致**（本项目用 `sortedKeys` 紧凑序列化保证）。

### 2.3 请求头

| 头 | 值 |
| --- | --- |
| access_token | `NTSP` + JWT（账号登录后由 TSP 下发） |
| userId | JWT `user_name` 里的 `dtspUserId`（例：`<你的 dtspUserId>`），与 token 必须匹配，否则 `resultCode=999` |
| timestamp | 毫秒时间戳 |
| Content-Type | application/json |

### 2.4 响应

```json
{"requestId":"...","appId":"...","resultCode":"200","resultMessage":"成功","version":"0100","sign":"...","data":"<业务 JSON 字符串>"}
```

`resultCode == "200"` 为成功，业务数据在 `data` 字符串里（需要二次解析）。

### 2.5 已接入的接口

| 用途 | 路径 | data 参数 |
| --- | --- | --- |
| 实时车况 | /cheryAppData/vehicleRealtimeData/getVehicleConditionData | `{"userId","vin"}` |
| 权限树 | /cheryAppData/baseData/vehicle/permissionList | `{"appRoleTypeList":[1],"userId","vin","vehicleTypeId"}` |
| MQTT 凭据 | /cheryAppData/baseData/mqttData | `{"userId","vin"}` |
| 行程 | /cheryAppData/vehicleTripRecord/oneDay | `{"searchDate","userId","vin"}` |

## 3. 1.1.0 版本改了什么

1. `Net/CheryApi.swift` 整体重写为 cloudrive 客户端：新域名、新路径、新信封、新签名。
2. 自动从 Token 解析 `dtspUserId` 作为 `userId` 头；Token 缺少 `NTSP` 前缀时自动补齐。
3. 手动凭据页的 `secretKey` 可留空（签名密钥已内置，不填则用内置值）。
4. 车况解析、UI、登录流程（UAA 短信 → TSP token）保持不变。

## 4. 仍未完成：车控

官方 App 的车控不在 HTTP 层：先 `DKtrans/business` 做数字钥匙握手（operation `00/102/110`，`parameters` 为大写 HEX 密文），再经 MQTT（`ssl://cloudrivechery.mychery.com:8883`，topic `/sdk/LionAppApi/<userId>/control`）下发指令。本次抓包里没有任何一条车控报文，握手参数用的对称密钥与模式尚未还原，因此 1.1.0 **只恢复车况读取，车控按钮会提示「车控需要官方 MQTT 通道」**。

要继续做车控，需要一份包含「解锁/闭锁」操作时段的抓包（HAR 或 pcap），或允许在越狱设备上用 Frida 挂 `CCCrypt`/`CCHmac` 取中间值。

---

## 1.2.0 追加：车控链路（依据 2026-12-01 21:08 官方抓包）

### 为什么之前"没有权限"

- 移植版 1.0.0 走的是 `app-lioncloud.mychery.com/asd/v1/rt/...`（LionCloud 车控网关），服务端用 `userId=<UAA userId>`（UAA 账号）校验车辆归属，而该网关下没有这台车的授权记录，直接返回"没有权限"。
- 官方 App 读车况、发车控走的是另一套：`cloudrivechery.mychery.com` + `userId=<dtspUserId>`（dtspUserId）+ `access_token` JWT + 自有签名。
- 所以同一个账号、同一台车，只有 cloudrive 通道能通；1.1.0 起车况已经切到 cloudrive，1.2.0 把车控也切过去。

### 车控不再是 MQTT

抓包里车控就是普通 HTTPS：

1. 下发指令
   `POST https://cloudrivechery.mychery.com:443/cheryAppControl/vehicleRemoteControl/vehicleCommand/<指令名>`

   ```json
   {"appId":"356309228802482809","sign":"…","version":"0100","requestId":"…",
    "data":"{\"doorState\":\"1\",\"userId\":\"<dtspUserId>\",\"vin\":\"<VIN>\"}"}
   ```

   返回 `{"data":"{\"seq\":\"5b6f6b21-…\"}","resultCode":"200"}`。
   首次下发上游耗时约 9.2 秒（`X-Kong-Upstream-Latency: 9188`），第二次 0.17 秒。

2. 轮询回执
   `POST /cheryAppControl/remoteResult/find`，data `{"seq":"<uuid>","userId":"<dtspUserId>","vin":"…"}`
   未执行完返回 `resultCode 1008`（无数据），执行完返回 200 + 结果。

### 指令清单（从 Runner 二进制字符串中枚举，全部在 `/cheryAppControl/vehicleRemoteControl/vehicleCommand/` 下）

airState、backrestCushionAir、batteryPackHeat、charge、chargeAppint、chargeSet、chargingPlug、chargingPortState、doorState、electricTailControl、engineState、findCar、frontBackupBoxState、highPressure、isd、liftgateOperateState、music、oneClickHeating、oneClickStart、openAirState、reservationStandbyVehicle、seatHeating、sentinelSwitch、setUpgradePlan、standbyVehicle、steeringWheelHeat、sunroofOperateState、sunshadeOperateState、theftRemindStatus、tripSwitch、trunkLock、unlockGloveBox、upgrading、welcomeGuests、windowState

参数名基本与指令名同名，值都是字符串（`doorState":"1"` = 解锁、`"0"` = 锁车，依据抓包里两条请求的先后顺序）。

### 已实现 / 待核对

| 功能 | 指令 | 参数 | 状态 |
| --- | --- | --- | --- |
| 解锁 | doorState | `{"doorState":"1"}` | 与抓包完全一致 |
| 锁车 | doorState | `{"doorState":"0"}` | 与抓包完全一致 |
| 开/关后备箱 | liftgateOperateState | `1` / `0` | 指令名确定，取值待实车验证 |
| 空调 | airState | `1` | 取值待实车验证 |
| 鸣笛寻车 | findCar | `1` | 取值待实车验证 |
| 车窗通风 | windowState | `1` | 取值待实车验证 |

云端若判定参数不合法会返回非 200 的 resultCode，App 会直接把服务端提示显示出来，便于按提示修正。
