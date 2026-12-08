import SwiftUI

struct LoginView: View {
    @ObservedObject var model: AppViewModel
    @State private var code = ""
    @FocusState private var focused: Field?

    private enum Field { case phone, code }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x131A2A), .clBg],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 56)

                    Text("Chery Linker")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.white)
                    Text("使用奇瑞账号登录，自动同步你的车辆")
                        .font(.system(size: 13))
                        .foregroundColor(.clSub)
                        .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 14) {
                        DarkField(title: "手机号",
                                  placeholder: "请输入 11 位手机号",
                                  text: Binding(
                                    get: { model.phone },
                                    set: { model.phone = String($0.filter(\.isNumber).prefix(11)) }
                                  ),
                                  keyboard: .numberPad)
                            .focused($focused, equals: .phone)

                        HStack(alignment: .bottom, spacing: 10) {
                            DarkField(title: "验证码",
                                      placeholder: "短信验证码",
                                      text: Binding(
                                        get: { code },
                                        set: { code = String($0.filter(\.isNumber).prefix(6)) }
                                      ),
                                      keyboard: .numberPad)
                                .focused($focused, equals: .code)

                            Button {
                                focused = nil
                                model.sendLoginCode(model.phone)
                            } label: {
                                Text(codeButtonTitle)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(canSendCode ? .clAccent : .clSub)
                                    .frame(width: 108, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(Color.white.opacity(0.05))
                                    )
                            }
                            .disabled(!canSendCode)
                        }

                        Button {
                            focused = nil
                            model.login(code: code)
                        } label: {
                            HStack(spacing: 8) {
                                if model.loginLoading {
                                    ProgressView().tint(.white).scaleEffect(0.8)
                                }
                                Text(model.loginLoading ? "登录中…" : "登录")
                                    .font(.system(size: 15, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.clViolet.opacity(canLogin ? 1 : 0.4))
                            )
                        }
                        .disabled(!canLogin)
                        .padding(.top, 4)

                        if !model.authMessage.isEmpty {
                            Text(model.authMessage)
                                .font(.system(size: 12))
                                .foregroundColor(.clAccent)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color(hex: 0x11161E))
                    )
                    .padding(.top, 28)

                    Text("登录即表示同意奇瑞账号相关协议；账号信息仅保存在本机")
                        .font(.system(size: 11))
                        .foregroundColor(.clSub)
                        .multilineTextAlignment(.center)
                        .padding(.top, 16)

                    Button("高级：手动填写 Token / VIN") {
                        model.useManualConfig()
                    }
                    .font(.system(size: 12))
                    .foregroundColor(.clSub)
                    .padding(.top, 8)

                    Spacer(minLength: 32)
                }
                .padding(.horizontal, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .fullScreenCover(isPresented: $model.captchaPresented) {
            if let session = model.sliderSession {
                CherySliderGate(session: session, onFinish: model.finishCaptcha)
            }
        }
    }

    private var canSendCode: Bool {
        model.phone.filter(\.isNumber).count == 11 && model.codeCooldown == 0 && !model.codeSending
    }

    private var canLogin: Bool {
        !model.loginLoading && model.phone.filter(\.isNumber).count == 11 && code.count >= 4
    }

    private var codeButtonTitle: String {
        if model.codeSending { return "发送中…" }
        if model.codeCooldown > 0 { return "\(model.codeCooldown)s" }
        return "获取验证码"
    }
}

/// 暗色输入框，统一登录页与设置页的观感。
struct DarkField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var secure: Bool = false
    var disableAutocorrection: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(.clSub)

            Group {
                if secure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .keyboardType(keyboard)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(disableAutocorrection)
            .font(.system(size: 16))
            .foregroundColor(.clText)
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
        }
    }
}
