import SwiftUI

@main
struct FishtankExampleApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 12) {
                Image(systemName: "fish.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.orange)
                Text("Fishtank")
                    .font(.largeTitle.bold())
                Text("Long-press the Home Screen, tap Edit → Add Widget, and pick Fishtank to see the fish swim.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 32)
            }
        }
    }
}
