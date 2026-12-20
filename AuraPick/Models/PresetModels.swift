import Foundation
import SwiftUI

enum AppAppearance: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum SchemeTheme: Int, Codable, CaseIterable, Identifiable {
    case azure = 0
    case aurora = 1
    case emerald = 2
    case amber = 3
    case sakura = 4
    case graphite = 5

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .azure: return "琉璃蓝"
        case .aurora: return "极光紫"
        case .emerald: return "翡翠青"
        case .amber: return "琥珀橘"
        case .sakura: return "绯樱粉"
        case .graphite: return "星岩银"
        }
    }

    var primary: Color {
        switch self {
        case .azure: return Color(red: 0.20, green: 0.51, blue: 0.98)
        case .aurora: return Color(red: 0.55, green: 0.36, blue: 0.97)
        case .emerald: return Color(red: 0.08, green: 0.71, blue: 0.53)
        case .amber: return Color(red: 0.96, green: 0.56, blue: 0.14)
        case .sakura: return Color(red: 0.94, green: 0.30, blue: 0.49)
        case .graphite: return Color(red: 0.38, green: 0.48, blue: 0.62)
        }
    }

    var secondary: Color {
        switch self {
        case .azure: return Color(red: 0.24, green: 0.76, blue: 0.98)
        case .aurora: return Color(red: 0.91, green: 0.37, blue: 0.68)
        case .emerald: return Color(red: 0.16, green: 0.79, blue: 0.78)
        case .amber: return Color(red: 0.97, green: 0.40, blue: 0.44)
        case .sakura: return Color(red: 0.74, green: 0.45, blue: 0.98)
        case .graphite: return Color(red: 0.52, green: 0.65, blue: 0.80)
        }
    }

    var tertiary: Color {
        switch self {
        case .azure: return Color(red: 0.46, green: 0.48, blue: 0.99)
        case .aurora: return Color(red: 0.35, green: 0.45, blue: 0.98)
        case .emerald: return Color(red: 0.30, green: 0.84, blue: 0.62)
        case .amber: return Color(red: 0.99, green: 0.73, blue: 0.25)
        case .sakura: return Color(red: 0.99, green: 0.55, blue: 0.65)
        case .graphite: return Color(red: 0.33, green: 0.64, blue: 0.92)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(
            colors: [primary, secondary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct RandomOption: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

struct DrawnEntry: Identifiable, Codable, Hashable {
    var id: UUID
    var optionID: UUID?
    var name: String
    var order: Int

    init(id: UUID = UUID(), optionID: UUID? = nil, name: String, order: Int) {
        self.id = id
        self.optionID = optionID
        self.name = name
        self.order = order
    }
}

struct DrawResult: Identifiable, Codable, Hashable {
    var id: UUID
    var items: [DrawnEntry]
    var timestamp: Date
    var requestedCount: Int
    var allowDuplicates: Bool

    init(
        id: UUID = UUID(),
        items: [DrawnEntry],
        timestamp: Date = Date(),
        requestedCount: Int,
        allowDuplicates: Bool
    ) {
        self.id = id
        self.items = items
        self.timestamp = timestamp
        self.requestedCount = requestedCount
        self.allowDuplicates = allowDuplicates
    }

    var formattedSummary: String {
        items.map(\.name).joined(separator: "、")
    }

    var duplicateSummary: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for entry in items {
            if counts[entry.name] == nil {
                order.append(entry.name)
            }
            counts[entry.name, default: 0] += 1
        }
        return order.map { ($0, counts[$0] ?? 1) }
    }
}

struct RandomPreset: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var icon: String
    var theme: SchemeTheme
    var options: [RandomOption]
    var pickCount: Int
    var allowDuplicates: Bool
    var lastResult: DrawResult?
    var history: [DrawResult]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        icon: String = "sparkles",
        theme: SchemeTheme = .azure,
        options: [RandomOption] = [],
        pickCount: Int = 1,
        allowDuplicates: Bool = false,
        lastResult: DrawResult? = nil,
        history: [DrawResult] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.theme = theme
        self.options = options
        self.pickCount = max(1, pickCount)
        self.allowDuplicates = allowDuplicates
        self.lastResult = lastResult
        self.history = history
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var effectiveMaxPickCount: Int {
        if allowDuplicates {
            return 99
        }
        return max(1, options.count)
    }

    var clampedPickCount: Int {
        min(max(1, pickCount), effectiveMaxPickCount)
    }

    var canDraw: Bool {
        !options.isEmpty && clampedPickCount >= 1
    }

    var ruleDescription: String {
        let countText = "抽 \(clampedPickCount) 项"
        let modeText = allowDuplicates ? "可重复" : "不重复"
        return "\(countText) · \(modeText)"
    }
}

struct PersistedAppState: Codable {
    var schemaVersion: Int
    var presets: [RandomPreset]
    var defaultPresetID: UUID?
    var lastActivePresetID: UUID?
    var appearance: AppAppearance

    init(
        schemaVersion: Int = 1,
        presets: [RandomPreset],
        defaultPresetID: UUID? = nil,
        lastActivePresetID: UUID? = nil,
        appearance: AppAppearance = .system
    ) {
        self.schemaVersion = schemaVersion
        self.presets = presets
        self.defaultPresetID = defaultPresetID
        self.lastActivePresetID = lastActivePresetID
        self.appearance = appearance
    }
}

enum PresetIconCatalog {
    static let allIcons: [String] = [
        "sparkles",
        "fork.knife",
        "dice.fill",
        "star.fill",
        "wand.and.stars",
        "flame.fill",
        "heart.fill",
        "bolt.fill",
        "cup.and.saucer.fill",
        "film.fill",
        "music.note",
        "gamecontroller.fill",
        "airplane",
        "figure.run",
        "book.fill",
        "gift.fill"
    ]
}
