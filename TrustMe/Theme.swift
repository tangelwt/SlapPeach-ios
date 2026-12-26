import SwiftUI

enum Theme {
    static let accent = Color(red: 0.45, green: 0.28, blue: 0.30)
    static let ink = Color(red: 0.11, green: 0.11, blue: 0.12)
    static let paper = Color(red: 0.96, green: 0.95, blue: 0.93)
}

struct ScreenBackground: View {
    var body: some View {
        Color(.systemGroupedBackground)
            .ignoresSafeArea()
    }
}

struct RemotePhoto: View {
    let url: String
    var body: some View {
        AsyncImage(url: URL(string: url)) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            case .failure:
                Color(.tertiarySystemFill)
                    .overlay { Image(systemName: "person.fill").font(.largeTitle).foregroundStyle(.secondary) }
            default:
                Color(.tertiarySystemFill)
                    .overlay { ProgressView() }
            }
        }
    }
}
