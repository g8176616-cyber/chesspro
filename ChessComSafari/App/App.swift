import SwiftUI

@main
struct ChessAssistApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 16) {
                Text("ChessAssist").font(.largeTitle.bold())
                Text("Safari → chess.com → панель ChessAssist в углу страницы")
                    .multilineTextAlignment(.center)
                Text("Включи: Настройки → Safari → Расширения → ChessAssist → Разрешить")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
        }
    }
}
