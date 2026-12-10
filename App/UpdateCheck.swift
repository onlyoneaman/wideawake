#if !APP_STORE
import Foundation
import SwiftUI

/// Asks GitHub for the latest release. It runs only when the user clicks, so the app still makes
/// no requests of its own in the background.
@MainActor @Observable
final class UpdateCheck {
    enum State: Equatable {
        case idle, checking, upToDate
        case available(version: String)
        case failed(String)
    }

    private(set) var state: State = .idle

    static let releasesPage = URL(string: "https://github.com/onlyoneaman/wideawake/releases/latest")!
    private static let latestRelease = URL(string: "https://api.github.com/repos/onlyoneaman/wideawake/releases/latest")!

    static var installedWithHomebrew: Bool {
        ["/opt/homebrew/Caskroom/wideawake", "/usr/local/Caskroom/wideawake"].contains { FileManager.default.fileExists(atPath: $0) }
    }

    func run(current: String) async {
        state = .checking
        var request = URLRequest(url: Self.latestRelease, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let tag = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["tag_name"] as? String
            else {
                state = .failed(String(localized: "GitHub didn't answer. Try again later."))
                return
            }
            let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            state = latest.compare(current, options: .numeric) == .orderedDescending ? .available(version: latest) : .upToDate
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}

struct UpdateSection: View {
    let current: String
    @State private var check = UpdateCheck()

    var body: some View {
        VStack(spacing: 6) {
            switch check.state {
            case .idle:
                Button("Check for Updates") { Task { await check.run(current: current) } }
                    .help("Asks GitHub for the latest version. Wide Awake makes no other network requests.")
            case .checking:
                ProgressView().controlSize(.small)
            case .upToDate:
                Text("You have the latest version.").foregroundStyle(.secondary)
            case .available(let version):
                Text("Version \(version) is available.")
                if UpdateCheck.installedWithHomebrew {
                    Text("Run `brew upgrade wideawake` in Terminal.").font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                } else {
                    Link("Download", destination: UpdateCheck.releasesPage)
                }
            case .failed(let message):
                Text(message).font(.callout).foregroundStyle(.secondary)
                Button("Try Again") { Task { await check.run(current: current) } }
            }
        }
    }
}
#endif
