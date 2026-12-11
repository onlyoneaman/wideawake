import Foundation

public enum URLCommandError: Error, Equatable, CustomStringConvertible {
    case wrongScheme
    case unknownAction(String)
    case badValue(String, String)

    public var description: String {
        switch self {
        case .wrongScheme: "Not a wideawake:// link."
        case .unknownAction(let action): "Unknown action \"\(action)\". Use on, off, toggle or extend."
        case .badValue(let key, let value): "Can't read \(key)=\(value)."
        }
    }
}

extension ControlRequest {
    public var sessionRequest: SessionRequest? {
        switch self {
        case .start(let request), .hold(let request), .toggle(let request): request
        default: nil
        }
    }

    /// The same request with lid-closed mode switched off.
    public func withoutLidClosed() -> ControlRequest {
        func strip(_ request: SessionRequest) -> SessionRequest {
            var copy = request
            copy.options.lidClosed = false
            return copy
        }
        switch self {
        case .start(let request): return .start(strip(request))
        case .hold(let request): return .hold(strip(request))
        case .toggle(let request): return .toggle(strip(request))
        default: return self
        }
    }
}

/// `wideawake://on?duration=2h&display=1&lid=1&then=sleep&label=Render`, `wideawake://on?until=18:30`, `wideawake://on?app=com.apple.dt.Xcode`,
/// `wideawake://off`, `wideawake://off?all=1`, `wideawake://toggle?duration=1h`, `wideawake://extend?duration=15m`.
public enum URLCommand {
    public static func parse(_ url: URL, now: Date = Date()) throws -> ControlRequest {
        guard url.scheme?.lowercased() == AppIDs.urlScheme else { throw URLCommandError.wrongScheme }
        let action = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        var query: [String: String] = [:]
        for item in URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [] {
            query[item.name.lowercased()] = item.value ?? ""
        }

        func flag(_ key: String) throws -> Bool {
            guard let value = query[key]?.lowercased() else { return false }
            switch value {
            case "", "1", "true", "yes", "on": return true
            case "0", "false", "no", "off": return false
            default: throw URLCommandError.badValue(key, value)
            }
        }

        func request() throws -> SessionRequest {
            var then: EndAction?
            if let value = query["then"] {
                // Links can come from any web page, so they may not shut the Mac down.
                guard let action = EndAction(rawValue: value.lowercased()), action != .shutDown else { throw URLCommandError.badValue("then", value) }
                then = action
            }
            let options = SessionOptions(keepDisplayOn: try flag("display"), lidClosed: try flag("lid"), then: then)
            let label = query["label"].flatMap { $0.isEmpty ? nil : $0 }
            if let app = query["app"] {
                let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-"))
                guard !app.isEmpty, app.count <= 255, app.contains("."), app.unicodeScalars.allSatisfy(allowed.contains) else {
                    throw URLCommandError.badValue("app", app)
                }
                // The display name is filled in from the installed app, never from the link.
                return SessionRequest(end: .app(bundleID: app, name: app), options: options, source: .url, label: label)
            }
            if let until = query["until"] {
                guard let date = TimeOfDayParser.nextOccurrence(of: until, after: now) else { throw URLCommandError.badValue("until", until) }
                return SessionRequest(end: .until(date), options: options, source: .url, label: label)
            }
            if let duration = query["duration"] {
                guard let seconds = try? DurationParser.parse(duration) else { throw URLCommandError.badValue("duration", duration) }
                return .duration(seconds, from: now, options: options, source: .url, label: label)
            }
            return SessionRequest(end: .indefinite, options: options, source: .url, label: label)
        }

        switch action {
        case "on", "start": return .start(try request())
        case "toggle": return .toggle(try request())
        case "off", "stop":
            if try flag("all") { return .stopAll }
            if let id = query["id"] {
                guard let uuid = UUID(uuidString: id) else { throw URLCommandError.badValue("id", id) }
                return .stop(id: uuid)
            }
            return .stopPrimary
        case "extend":
            guard let duration = query["duration"], let seconds = try? DurationParser.parse(duration) else {
                throw URLCommandError.badValue("duration", query["duration"] ?? "")
            }
            return .extend(seconds: seconds)
        default: throw URLCommandError.unknownAction(action)
        }
    }
}
