import Foundation

struct QuotaProviderID: Hashable, Codable, Sendable, RawRepresentable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = rawValue
    }

    init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    static let grokBuild = QuotaProviderID("grokBuild")
    static let grokBots = QuotaProviderID("grokBots")
    static let codex = QuotaProviderID("codex")
    static let cursor = QuotaProviderID("cursor")
    static let claude = QuotaProviderID("claude")
    static let antigravity = QuotaProviderID("antigravity")
    static let copilot = QuotaProviderID("copilot")
    static let opencode = QuotaProviderID("opencode")
    static let ollama = QuotaProviderID("ollama")
    static let devin = QuotaProviderID("devin")
    static let openrouter = QuotaProviderID("openrouter")

    static let preferredDisplayOrder: [QuotaProviderID] = [
        .grokBuild, .grokBots, .codex, .cursor, .claude, .antigravity,
        .copilot, .opencode, .ollama, .devin, .openrouter,
    ]

    var family: QuotaProviderID {
        let provider = rawValue.prefix { $0 != "@" }.lowercased()
        return Self.preferredDisplayOrder.first { family in
            let name = family.rawValue.lowercased()
            let prefix = family == .grokBuild ? "grok" : name
            return provider == name || provider == prefix
                || provider.hasPrefix(prefix + ".") || provider.hasPrefix(prefix + "-")
        } ?? QuotaProviderID(provider)
    }

    var displayName: String {
        switch family {
        case .grokBuild:
            return "Grok Build"
        case .grokBots:
            return "Grok Bots"
        case .codex:
            return "Codex"
        case .cursor:
            return "Cursor"
        case .claude:
            return "Claude"
        case .antigravity:
            return "Antigravity"
        case .copilot:
            return "Copilot"
        case .opencode:
            return "OpenCode"
        case .ollama:
            return "Ollama"
        case .devin:
            return "Devin"
        case .openrouter:
            return "OpenRouter"
        default:
            return Self.titleCased(family.rawValue)
        }
    }

    var iconResourceName: String? {
        switch family {
        case .codex:
            return "codex"
        case .grokBuild:
            return "grokBuild"
        case .grokBots:
            return "grokBots"
        case .cursor:
            return "cursor"
        case .claude:
            return "claudeCode"
        case .antigravity:
            return "antigravity"
        case .openrouter:
            return "openrouter"
        case .copilot:
            return "copilot"
        case .opencode:
            return "opencode"
        case .ollama:
            return "ollama"
        case .devin:
            return "devin"
        default:
            return nil
        }
    }

    var placeholderSymbolName: String { "percent" }

    private static func titleCased(_ raw: String) -> String {
        raw.split { $0 == "." || $0 == "-" || $0 == "_" }
            .map { part in
                guard let first = part.first else { return "" }
                return String(first).uppercased() + part.dropFirst()
            }
            .joined(separator: " ")
    }
}

enum QuotaWindowKind: String, Codable, Sendable {
    case fiveHour
    case weekly
}

struct QuotaWindow: Equatable, Sendable {
    var kind: QuotaWindowKind

    var remaining: Double
    var limit: Double
    var resetAt: Date

    var remainingRatio: Double {
        guard limit > 0 else { return 0 }
        return min(max(remaining / limit, 0), 1)
    }

}

struct QuotaBalance: Equatable, Sendable {
    var amount: Double
    var unit: String
    var caption: String

    var valueText: String {
        let number = String(format: "%.2f", amount)
        return unit.lowercased() == "usd" ? "$" + number : number + " " + unit
    }
}

struct QuotaPool: Equatable, Sendable {
    var provider: QuotaProviderID
    var windows: [QuotaWindow]
    var fetchedAt: Date
    var title: String
    var balance: QuotaBalance?

    init(
        provider: QuotaProviderID,
        windows: [QuotaWindow],
        fetchedAt: Date,
        title: String? = nil,
        balance: QuotaBalance? = nil
    ) {
        self.provider = provider
        self.windows = windows
        self.fetchedAt = fetchedAt
        self.title = title ?? provider.displayName
        self.balance = balance
    }
}

enum QuotaRefreshSchedule {

    static let interval: TimeInterval = 5 * 60
}
enum QuotaDisplayFormatting {
    static func percent(_ ratio: Double) -> String {
        "\(Int((ratio * 100).rounded()))%"
    }

    static func countdown(_ interval: TimeInterval) -> String {
        let seconds = max(interval, 0)
        let days = Int(seconds / 86_400)
        let hours = Int(seconds.truncatingRemainder(dividingBy: 86_400) / 3_600)
        let minutes = Int(seconds.truncatingRemainder(dividingBy: 3_600) / 60)
        if days > 0 {
            return "\(days)d\(hours)h"
        }
        if hours > 0 {
            return "\(hours)h\(String(format: "%02d", minutes))m"
        }
        return "\(max(minutes, 0))m"
    }
}

struct QuotaMetric: Equatable {
    var caption: String
    var value: String?
    var valueText: String { value ?? "—" }
    var isAvailable: Bool { value != nil }
}

struct QuotaProviderGroupState: Equatable {
    var provider: QuotaProviderID
    var title: String
    var fiveHour: QuotaMetric
    var weekly: QuotaMetric
    var reset: QuotaMetric
    var tooltip: String
    var balance: QuotaBalance? = nil
}

struct QuotaBoardState: Equatable {
    var groups: [QuotaProviderGroupState]

    var isEmpty: Bool { groups.isEmpty }

    static let empty = QuotaBoardState(groups: [])

    static func from(
        pools: [QuotaPool],
        now: Date,
        hiddenProviderIDs: Set<String> = []
    ) -> QuotaBoardState {
        let visible = pools.filter {
            !hiddenProviderIDs.contains($0.provider.rawValue)
        }
        return QuotaBoardState(groups: visible.map { group(from: $0, now: now) })
    }

    private static func group(
        from pool: QuotaPool,
        now: Date
    ) -> QuotaProviderGroupState {
        let updated = "更新 " + pool.fetchedAt.formatted(date: .numeric, time: .standard)
        if let balance = pool.balance {
            let empty = QuotaMetric(caption: "", value: nil)
            return QuotaProviderGroupState(
                provider: pool.provider, title: pool.title,
                fiveHour: empty, weekly: empty, reset: empty,
                tooltip: "\(pool.title) · \(balance.caption) \(balance.valueText) · \(updated)",
                balance: balance)
        }
        let fiveHour = pool.windows.first { $0.kind == .fiveHour }
        let weekly = pool.windows.first { $0.kind == .weekly }

        let fiveMetric = QuotaMetric(
            caption: "5h",
            value: fiveHour.map {
                QuotaDisplayFormatting.percent($0.remainingRatio)
            }
        )
        let weeklyMetric = QuotaMetric(
            caption: "周",
            value: weekly.map {
                QuotaDisplayFormatting.percent($0.remainingRatio)
            }
        )
        let resetText = weekly.map {
            QuotaDisplayFormatting.countdown($0.resetAt.timeIntervalSince(now))
        }
        let resetMetric = QuotaMetric(
            caption: "重置",
            value: resetText
        )
        var tooltipParts = [pool.title, "剩余额度"]
        if fiveMetric.isAvailable {
            tooltipParts.append("5h \(fiveMetric.valueText)")
        }
        tooltipParts.append("周 \(weeklyMetric.valueText)")
        tooltipParts.append("重置 \(resetMetric.valueText)")
        tooltipParts.append(updated)
        let tooltip = tooltipParts.joined(separator: " · ")
        return QuotaProviderGroupState(
            provider: pool.provider,
            title: pool.title,
            fiveHour: fiveMetric,
            weekly: weeklyMetric,
            reset: resetMetric,
            tooltip: tooltip
        )
    }

}

@MainActor
final class QuotaSnapshotStore {
    private(set) var pools: [QuotaPool] = []

    func replace(_ pools: [QuotaPool]) {
        self.pools = pools
    }

    func boardState(
        now: Date = Date(),
        hiddenProviderIDs: Set<String> = WorkspacePreferences.hiddenQuotaProviderIDs
    ) -> QuotaBoardState {
        QuotaBoardState.from(
            pools: pools,
            now: now,
            hiddenProviderIDs: hiddenProviderIDs
        )
    }

    func providerChoices() -> [QuotaProviderChoice] {
        pools.map {
            QuotaProviderChoice(id: $0.provider, title: $0.title)
        }
    }
}
