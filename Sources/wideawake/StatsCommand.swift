import ArgumentParser
import Foundation
import WideAwakeCore

struct Stats: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show how long Wide Awake has kept this Mac awake.")

    @Flag(name: .long, help: "Print JSON.")
    var json = false

    @Flag(name: .long, help: "Start counting again from now.")
    var reset = false

    func run() throws {
        try reportingErrors {
            let response = try AppBridge.sendChecked(reset ? .resetStats : .status)
            guard let stats = response.status?.stats else { throw CLIError(description: "The running app is too old to report stats.") }
            if json { try Output.printJSON(stats) } else { print(Self.text(stats)) }
        }
    }

    static func text(_ stats: UsageStats) -> String {
        let since = stats.since.formatted(date: .abbreviated, time: .omitted)
        return """
        Since \(since):
          Kept awake        \(RemainingFormatter.string(for: stats.awakeSeconds))
          With lid closed   \(RemainingFormatter.string(for: stats.lidClosedSeconds))
          Sessions          \(stats.sessions)
          Longest session   \(RemainingFormatter.string(for: stats.longestSessionSeconds))
        """
    }
}
