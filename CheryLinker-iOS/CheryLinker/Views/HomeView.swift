import SwiftUI

struct HomeView: View {
    @ObservedObject var model: AppViewModel
    @State private var showSettings = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clBg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 12) {
                    topBar

                    if model.vehicle == nil {
                        ConnectBanner(model: model) { showSettings = true }
                    }

                    HeroCard(vehicle: model.vehicle, style: model.heroStyle) { label, feature, fields in
                        model.control(label: label, command: feature, params: fields)
                    }

                    TyreRow(vehicle: model.vehicle)

                    QuickActions { label, feature, fields in
                        model.control(label: label, command: feature, params: fields)
                    } onTip: { name in
                        model.message = "「\(name)」云端暂无开放接口，需用官方 App 操作"
                    }

                    EnergyCard(vehicle: model.vehicle)

                    DetailsCard(vehicle: model.vehicle)

                    debugCard

                    footer
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 36)
            }
            .refreshable { await model.refresh() }

            if !model.message.isEmpty {
                ToastView(text: model.message)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.message)
        .sheet(isPresented: $showSettings) {
            SettingsView(model: model)
        }
        .onChange(of: model.message) { newValue in
            guard !newValue.isEmpty else { return }
            Task {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                if model.message == newValue {
                    withAnimation { model.message = "" }
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("CHERY LINKER")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(3)
                    .foregroundColor(.clAccent)
                Text("爱车状态")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.clText)
            }
            Spacer()

            RoundIconButton {
                Task { await model.refresh() }
            } content: {
                if model.loading {
                    ProgressView().tint(.clAccent).scaleEffect(0.75)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.clText)
                }
            }

            RoundIconButton {
                showSettings = true
            } content: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.clText)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
    }

    private var debugCard: some View {
        SectionCard(title: "接口调试", subtitle: "字段未识别时，可对照原始返回补充车型映射") {
            HStack(spacing: 18) {
                Button(model.rawExpanded ? "收起原始数据" : "查看原始数据") {
                    withAnimation { model.rawExpanded.toggle() }
                }
                .font(.system(size: 13))
                .foregroundColor(.clAccent)

                if let raw = model.vehicle?.rawJSON {
                    Button("复制") {
                        UIPasteboard.general.string = raw
                        model.message = "原始数据已复制"
                    }
                    .font(.system(size: 13))
                    .foregroundColor(.clSub)
                }
                Spacer()
            }

            if model.rawExpanded {
                Text(model.vehicle?.rawJSON ?? "暂无数据")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.clSub)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.black.opacity(0.35))
                    )
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if let item = model.vehicles.first(where: { $0.vin == model.vin }) {
                Text("\(item.name) · \(item.plate.isEmpty ? "未上牌" : item.plate)")
                    .font(.system(size: 11))
                    .foregroundColor(.clSub)
            }
            Text("VIN \(model.vin)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.clSub.opacity(0.8))
            Text("数据直连奇瑞云端 · 非官方客户端")
                .font(.system(size: 10))
                .foregroundColor(.clSub.opacity(0.7))
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

private struct RoundIconButton<Content: View>: View {
    let action: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        Button(action: action) {
            content
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.white.opacity(0.06)))
                .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
        }
    }
}

private struct ConnectBanner: View {
    @ObservedObject var model: AppViewModel
    let onSetup: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 18))
                .foregroundColor(.clAccent)

            VStack(alignment: .leading, spacing: 3) {
                Text("尚未绑定车辆")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.clText)
                Text(model.message.isEmpty ? "登录已成功但还没读到车况，先刷新一次" : model.message)
                    .font(.system(size: 11))
                    .foregroundColor(.clSub)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button("去设置") { onSetup() }
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Color(hex: 0x07121B))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color(hex: 0xE9F1FA)))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.clCard)
        )
    }
}

private struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(.clText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule().fill(Color(hex: 0x1A222C).opacity(0.96))
            )
            .overlay(
                Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
    }
}
