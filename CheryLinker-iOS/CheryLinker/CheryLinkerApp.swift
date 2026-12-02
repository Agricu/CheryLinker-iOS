import SwiftUI

@main
struct CheryLinkerApp: App {
    @StateObject private var model = AppViewModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .preferredColorScheme(.dark)
                .tint(.clAccent)
        }
    }
}

struct RootView: View {
    @ObservedObject var model: AppViewModel

    var body: some View {
        ZStack {
            Color.clBg.ignoresSafeArea()

            if model.needsLogin {
                LoginView(model: model)
                    .transition(.opacity)
            } else {
                HomeView(model: model)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.needsLogin)
    }
}
