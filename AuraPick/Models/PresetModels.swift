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

struct OptionGroup: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var options: [RandomOption]
    var pickCount: Int
    var allowDuplicates: Bool

    init(
        id: UUID = UUID(),
        name: String = "默认分组",
        options: [RandomOption] = [],
        pickCount: Int = 1,
        allowDuplicates: Bool = false
    ) {
        self.id = id
        self.name = name
        self.options = options
        self.pickCount = max(1, pickCount)
        self.allowDuplicates = allowDuplicates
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
        "抽 \(clampedPickCount) 项 · \(allowDuplicates ? "可重复" : "不重复")"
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

struct GroupDrawResult: Identifiable, Codable, Hashable {
    var id: UUID
    var groupID: UUID
    var groupName: String
    var items: [DrawnEntry]
    var requestedCount: Int
    var allowDuplicates: Bool

    init(
        id: UUID = UUID(),
        groupID: UUID = UUID(),
        groupName: String,
        items: [DrawnEntry],
        requestedCount: Int,
        allowDuplicates: Bool
    ) {
        self.id = id
        self.groupID = groupID
        self.groupName = groupName
        self.items = items
        self.requestedCount = requestedCount
        self.allowDuplicates = allowDuplicates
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

struct DrawResult: Identifiable, Codable, Hashable {
    var id: UUID
    var groupResults: [GroupDrawResult]
    var timestamp: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case groupResults
        case timestamp
        // Legacy v1 fields
        case items
        case requestedCount
        case allowDuplicates
    }

    init(
        id: UUID = UUID(),
        groupResults: [GroupDrawResult],
        timestamp: Date = Date()
    ) {
        self.id = id
        self.groupResults = groupResults
        self.timestamp = timestamp
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.timestamp = try container.decodeIfPresent(Date.self, forKey: .timestamp) ?? Date()

        if let decodedGroups = try container.decodeIfPresent([GroupDrawResult].self, forKey: .groupResults) {
            self.groupResults = decodedGroups
        } else {
            let legacyItems = try container.decodeIfPresent([DrawnEntry].self, forKey: .items) ?? []
            let legacyCount = try container.decodeIfPresent(Int.self, forKey: .requestedCount) ?? legacyItems.count
            let legacyDup = try container.decodeIfPresent(Bool.self, forKey: .allowDuplicates) ?? false
            self.groupResults = [
                GroupDrawResult(
                    groupName: "默认分组",
                    items: legacyItems,
                    requestedCount: legacyCount,
                    allowDuplicates: legacyDup
                )
            ]
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(groupResults, forKey: .groupResults)
        try container.encode(timestamp, forKey: .timestamp)
    }

    var allItems: [DrawnEntry] {
        groupResults.flatMap(\.items)
    }

    var totalCount: Int {
        allItems.count
    }

    var isMultiGroup: Bool {
        groupResults.count > 1
    }

    var formattedSummary: String {
        if groupResults.count <= 1 {
            return groupResults.first?.items.map(\.name).joined(separator: "、") ?? ""
        }
        return groupResults
            .map { "\($0.groupName)：\($0.items.map(\.name).joined(separator: "、"))" }
            .joined(separator: "\n")
    }

    var compactSummary: String {
        if groupResults.count <= 1 {
            return formattedSummary
        }
        return groupResults
            .map { "\($0.groupName)：\($0.items.map(\.name).joined(separator: "、"))" }
            .joined(separator: " ｜ ")
    }
}

struct RandomPreset: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var icon: String
    var theme: SchemeTheme
    var groups: [OptionGroup]
    var lastResult: DrawResult?
    var history: [DrawResult]
    var createdAt: Date
    var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case icon
        case theme
        case groups
        case lastResult
        case history
        case createdAt
        case updatedAt
        // Legacy v1 fields
        case options
        case pickCount
        case allowDuplicates
    }

    init(
        id: UUID = UUID(),
        name: String,
        icon: String = "sparkles",
        theme: SchemeTheme = .azure,
        groups: [OptionGroup] = [OptionGroup(name: "默认分组")],
        lastResult: DrawResult? = nil,
        history: [DrawResult] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.theme = theme
        self.groups = groups.isEmpty ? [OptionGroup(name: "默认分组")] : groups
        self.lastResult = lastResult
        self.history = history
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decode(String.self, forKey: .name)
        self.icon = try container.decodeIfPresent(String.self, forKey: .icon) ?? "sparkles"
        self.theme = try container.decodeIfPresent(SchemeTheme.self, forKey: .theme) ?? .azure
        self.lastResult = try container.decodeIfPresent(DrawResult.self, forKey: .lastResult)
        self.history = try container.decodeIfPresent([DrawResult].self, forKey: .history) ?? []
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()

        if let decodedGroups = try container.decodeIfPresent([OptionGroup].self, forKey: .groups), !decodedGroups.isEmpty {
            self.groups = decodedGroups
        } else {
            let legacyOptions = try container.decodeIfPresent([RandomOption].self, forKey: .options) ?? []
            let legacyCount = try container.decodeIfPresent(Int.self, forKey: .pickCount) ?? 1
            let legacyDup = try container.decodeIfPresent(Bool.self, forKey: .allowDuplicates) ?? false
            self.groups = [
                OptionGroup(
                    name: "默认分组",
                    options: legacyOptions,
                    pickCount: legacyCount,
                    allowDuplicates: legacyDup
                )
            ]
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(icon, forKey: .icon)
        try container.encode(theme, forKey: .theme)
        try container.encode(groups, forKey: .groups)
        try container.encodeIfPresent(lastResult, forKey: .lastResult)
        try container.encode(history, forKey: .history)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    var isMultiGroup: Bool {
        groups.count > 1
    }

    var totalOptionsCount: Int {
        groups.reduce(0) { $0 + $1.options.count }
    }

    var drawableGroups: [OptionGroup] {
        groups.filter(\.canDraw)
    }

    var canDraw: Bool {
        !drawableGroups.isEmpty
    }

    var totalPickCount: Int {
        drawableGroups.reduce(0) { $0 + $1.clampedPickCount }
    }

    var ruleDescription: String {
        if groups.count == 1, let only = groups.first {
            return only.ruleDescription
        }
        let activeCount = drawableGroups.count
        if activeCount == 0 {
            return "\(groups.count) 个分组"
        }
        return "\(activeCount) 组 · 共抽 \(totalPickCount) 项"
    }
}

struct PersistedAppState: Codable {
    var schemaVersion: Int
    var presets: [RandomPreset]
    var defaultPresetID: UUID?
    var lastActivePresetID: UUID?
    var appearance: AppAppearance

    init(
        schemaVersion: Int = 2,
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
        // 灵感与随机
        "sparkles",
        "wand.and.stars",
        "dice.fill",
        "star.fill",
        "crown.fill",
        "bolt.fill",
        "flame.fill",
        "heart.fill",
        // 饮食与生活
        "fork.knife",
        "cup.and.saucer.fill",
        "wineglass.fill",
        "birthday.cake.fill",
        "carrot.fill",
        "takeoutbag.and.cup.and.straw.fill",
        "house.fill",
        "bag.fill",
        // 娱乐与创意
        "film.fill",
        "tv.fill",
        "music.note",
        "headphones",
        "gamecontroller.fill",
        "puzzlepiece.fill",
        "theatermasks.fill",
        "camera.fill",
        // 事务与学习
        "gift.fill",
        "cart.fill",
        "creditcard.fill",
        "alarm.fill",
        "calendar",
        "checklist",
        "book.fill",
        "graduationcap.fill",
        // 效率与工具
        "pencil.and.outline",
        "laptopcomputer",
        "briefcase.fill",
        "lightbulb.fill",
        "folder.fill",
        "doc.text.fill",
        "tag.fill",
        "flag.fill",
        // 出行与运动
        "airplane",
        "car.fill",
        "bicycle",
        "figure.run",
        "dumbbell.fill",
        "sportscourt.fill",
        "map.fill",
        "globe.asia.australia.fill",
        // 自然与心情
        "sun.max.fill",
        "moon.stars.fill",
        "cloud.rain.fill",
        "leaf.fill",
        "pawprint.fill",
        "face.smiling.fill",
        "hand.thumbsup.fill",
        "bell.fill"
    ]
}
