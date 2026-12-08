import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showLogoutConfirm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    accountCard
                    vehicleCard
                    credentialsCard
                    styleCard
                    aboutCard
                }
                .padding(16)
            }
            .background(Color.clBg.ignoresSafeArea())
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .foregroundColor(.clAccent)
                }
            }
            .confirmationDialog("退出登录会清除本机保存的账号与车辆凭据", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                Button("退出登录", role: .destructive) {
                    model.logout()
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private var accountCard: some View {
        SectionCard(title: "账号", subtitle: model.isConfigured ? "已绑定车辆，可直接读取车况" : "尚未完成绑定") {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.phone.isEmpty ? "未登录" : maskedPhone)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.clText)
                    Text(model.isAccountMode ? (model.isConfigured ? "SDK 账号会话有效" : "尚未绑定车辆") : (model.isConfigured ? "NTSP 凭证有效" : "缺少车辆凭证"))
                        .font(.system(size: 11))
                        .foregroundColor(.clSub)
                }
                Spacer()
                Button("退出登录") { showLogoutConfirm = true }
                    .font(.system(size: 12))
                    .foregroundColor(.clDanger)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color(hex: 0x3A1E22)))
            }
        }
    }

    private var vehicleCard: some View {
        SectionCard(title: "车辆", subtitle: model.vehicles.count > 1 ? "账号下有多辆车，可切换默认车辆" : nil) {
            if model.vehicles.isEmpty {
                Text("暂无车辆列表，登录成功或手动读取后会出现")
                    .font(.system(size: 12))
                    .foregroundColor(.clSub)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(model.vehicles.indices), id: \.self) { index in
                        let item = model.vehicles[index]
                        if index > 0 {
                            Rectangle().fill(Color.clLine).frame(height: 1)
                        }
                        Button {
                            model.selectVehicle(item)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(.clText)
                                    Text("\(item.plate.isEmpty ? "未上牌" : item.plate) · \(item.vin)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(.clSub)
                                }
                                Spacer()
                                if item.vin == model.vin {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.clAccent)
                                }
                            }
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("当前 VIN  \(model.vin.isEmpty ? "--" : model.vin)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.clSub)
                .padding(.top, 4)
        }
    }

    private var credentialsCard: some View {
        SectionCard(title: "手动凭据", subtitle: "高级用法：直接填 NTSP Token 与 VIN，不需要登录") {
            VStack(alignment: .leading, spacing: 12) {
                DarkField(title: "NTSP Token",
                          placeholder: "Authorization 头使用的 token",
                          text: $model.token)

                DarkField(title: "secretKey",
                          placeholder: "可留空，云端签名密钥已内置",
                          text: $model.secretKey)

                DarkField(title: "VIN",
                          placeholder: "17 位车架号",
                          text: Binding(
                            get: { model.vin },
                            set: { model.vin = String($0.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(17)) }
                          ))

                Button {
                    model.saveManual()
                } label: {
                    Text(model.loading ? "读取中…" : "保存并读取车辆状态")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Color(hex: 0x07121B))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xE9F1FA)))
                }
                .disabled(model.loading)

                Text("Token 与 VIN 只保存在本机，重启 App 后自动恢复。")
                    .font(.system(size: 11))
                    .foregroundColor(.clSub)
            }
        }
    }

    private var styleCard: some View {
        SectionCard(title: "主视觉配色", subtitle: "首页卡片背景") {
            HStack(spacing: 10) {
                ForEach(HeroStyle.all) { style in
                    Button {
                        model.setHeroStyle(style.id)
                    } label: {
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(LinearGradient(colors: [style.top, style.glowA.opacity(0.75), style.bottom],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(height: 48)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(model.heroStyle == style.id ? Color.clAccent : Color.clear, lineWidth: 2)
                                )
                            Text(style.name)
                                .font(.system(size: 11))
                                .foregroundColor(model.heroStyle == style.id ? .clText : .clSub)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var aboutCard: some View {
        SectionCard(title: "关于", subtitle: "Chery Linker iOS 1.3.0") {
            Text("""
            本 App 是个人兴趣项目，非奇瑞官方客户端。所有接口来自官方 App 的逆向分析，可能随时失效。
            车控返回成功只代表云端已受理，车辆是否执行以实车状态为准。
            请仅在自己有权控制的车辆上使用。
            """)
            .font(.system(size: 12))
            .foregroundColor(.clSub)
            .lineSpacing(4)
        }
    }

    private var maskedPhone: String {
        let digits = model.phone.filter(\.isNumber)
        guard digits.count == 11 else { return model.phone }
        let start = digits.prefix(3)
        let end = digits.suffix(4)
        return "\(start)****\(end)"
    }
}
