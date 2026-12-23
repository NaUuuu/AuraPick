import Foundation
import SwiftUI

@MainActor
final class PresetStore: ObservableObject {
    @Published var presets: [RandomPreset]
    @Published var activePresetID: UUID
    @Published var defaultPresetID: UUID?
    @Published var appearance: AppAppearance

    @Published var isRolling: Bool = false
    @Published var rollingPreviewGroups: [GroupDrawResult] = []
    @Published var toastMessage: String?

    private var rollingTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    private static let userDefaultsKey = "com.aurapick.persisted_state.v1"
    private static let maxHistoryCount = 30

    private static var stateFileURL: URL {
        let fm = FileManager.default
        let baseDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let appDir = baseDir.appendingPathComponent("AuraPick", isDirectory: true)
        if !fm.fileExists(atPath: appDir.path) {
            try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)
        }
        return appDir.appendingPathComponent("state.json")
    }

    init() {
        let loaded = Self.loadPersistedState()
        let initialPresets = loaded.presets.isEmpty ? Self.makeStarterPresets() : loaded.presets
        let validDefaultID: UUID? = {
            guard let id = loaded.defaultPresetID, initialPresets.contains(where: { $0.id == id }) else {
                return nil
            }
            return id
        }()

        let startupPresetID: UUID = {
            if let defID = validDefaultID {
                return defID
            }
            if let lastID = loaded.lastActivePresetID, initialPresets.contains(where: { $0.id == lastID }) {
                return lastID
            }
            return initialPresets[0].id
        }()

        self.presets = initialPresets
        self.defaultPresetID = validDefaultID
        self.activePresetID = startupPresetID
        self.appearance = loaded.appearance

        save()
    }

    // MARK: - Active Preset Accessors

    var activePresetIndex: Int? {
        presets.firstIndex(where: { $0.id == activePresetID })
    }

    var activePreset: RandomPreset {
        if let idx = activePresetIndex {
            return presets[idx]
        }
        return presets.first ?? Self.makeFallbackPreset()
    }

    var defaultPreset: RandomPreset? {
        guard let id = defaultPresetID else { return nil }
        return presets.first(where: { $0.id == id })
    }

    func isDefault(_ preset: RandomPreset) -> Bool {
        defaultPresetID == preset.id
    }

    private func groupIndex(for groupID: UUID, in presetIdx: Int) -> Int? {
        presets[presetIdx].groups.firstIndex(where: { $0.id == groupID })
    }

    // MARK: - Persistence

    func save() {
        let state = PersistedAppState(
            schemaVersion: 2,
            presets: presets,
            defaultPresetID: defaultPresetID,
            lastActivePresetID: activePresetID,
            appearance: appearance
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        guard let data = try? encoder.encode(state) else { return }

        try? data.write(to: Self.stateFileURL, options: [.atomic])
        UserDefaults.standard.set(data, forKey: Self.userDefaultsKey)
    }

    private static func loadPersistedState() -> PersistedAppState {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let data = try? Data(contentsOf: stateFileURL),
           let decoded = try? decoder.decode(PersistedAppState.self, from: data),
           !decoded.presets.isEmpty {
            return decoded
        }

        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
           let decoded = try? decoder.decode(PersistedAppState.self, from: data),
           !decoded.presets.isEmpty {
            return decoded
        }

        let starters = makeStarterPresets()
        return PersistedAppState(
            schemaVersion: 2,
            presets: starters,
            defaultPresetID: nil,
            lastActivePresetID: starters.first?.id,
            appearance: .system
        )
    }

    // MARK: - Scheme Selection & Lifecycle

    func selectPreset(_ id: UUID) {
        guard presets.contains(where: { $0.id == id }) else { return }
        if activePresetID == id { return }
        cancelRollingAnimation()
        activePresetID = id
        save()
    }

    @discardableResult
    func createPreset(
        name: String,
        icon: String,
        theme: SchemeTheme,
        initialOptions: [String] = [],
        setAsDefault: Bool = false
    ) -> RandomPreset {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmedName.isEmpty ? "新方案 \(presets.count + 1)" : trimmedName
        let parsedOptions = initialOptions
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { RandomOption(name: $0) }

        let initialGroup = OptionGroup(
            name: "默认分组",
            options: parsedOptions,
            pickCount: 1,
            allowDuplicates: false
        )

        let newPreset = RandomPreset(
            name: finalName,
            icon: icon,
            theme: theme,
            groups: [initialGroup]
        )
        presets.append(newPreset)
        cancelRollingAnimation()
        activePresetID = newPreset.id
        if setAsDefault {
            defaultPresetID = newPreset.id
        }
        save()
        showToast("已创建方案「\(finalName)」")
        return newPreset
    }

    func updatePresetMetadata(
        id: UUID,
        name: String,
        icon: String,
        theme: SchemeTheme,
        setAsDefault: Bool? = nil
    ) {
        guard let idx = presets.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            presets[idx].name = trimmed
        }
        presets[idx].icon = icon
        presets[idx].theme = theme
        presets[idx].updatedAt = Date()

        if let setAsDefault {
            if setAsDefault {
                defaultPresetID = id
            } else if defaultPresetID == id {
                defaultPresetID = nil
            }
        }
        save()
        showToast("已更新方案「\(presets[idx].name)」")
    }

    func duplicatePreset(id: UUID) {
        guard let source = presets.first(where: { $0.id == id }) else { return }
        let copiedGroups = source.groups.map { group in
            OptionGroup(
                name: group.name,
                options: group.options.map { RandomOption(name: $0.name) },
                pickCount: group.pickCount,
                allowDuplicates: group.allowDuplicates
            )
        }
        let copy = RandomPreset(
            name: "\(source.name) 副本",
            icon: source.icon,
            theme: source.theme,
            groups: copiedGroups,
            lastResult: nil,
            history: []
        )
        presets.append(copy)
        cancelRollingAnimation()
        activePresetID = copy.id
        save()
        showToast("已复制方案「\(copy.name)」")
    }

    func deletePreset(id: UUID) {
        guard presets.count > 1,
              let idx = presets.firstIndex(where: { $0.id == id }) else {
            showToast("至少需要保留一个方案")
            return
        }
        let deletedName = presets[idx].name
        presets.remove(at: idx)
        if defaultPresetID == id {
            defaultPresetID = nil
        }
        if activePresetID == id {
            cancelRollingAnimation()
            let fallbackIdx = min(idx, presets.count - 1)
            activePresetID = presets[fallbackIdx].id
        }
        save()
        showToast("已删除方案「\(deletedName)」")
    }

    func movePreset(id: UUID, direction: Int) {
        guard let idx = presets.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + direction
        guard target >= 0 && target < presets.count else { return }
        presets.swapAt(idx, target)
        save()
    }

    func movePreset(fromID sourceID: UUID, toID targetID: UUID) {
        guard sourceID != targetID,
              let fromIndex = presets.firstIndex(where: { $0.id == sourceID }),
              let toIndex = presets.firstIndex(where: { $0.id == targetID }) else { return }
        presets.move(
            fromOffsets: IndexSet(integer: fromIndex),
            toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex
        )
        save()
    }

    func movePresetToFirst(id: UUID) {
        guard let idx = presets.firstIndex(where: { $0.id == id }), idx > 0 else { return }
        let item = presets.remove(at: idx)
        presets.insert(item, at: 0)
        save()
        showToast("已将「\(item.name)」移至最前")
    }

    func toggleDefaultPreset(id: UUID) {
        guard let preset = presets.first(where: { $0.id == id }) else { return }
        if defaultPresetID == id {
            defaultPresetID = nil
            save()
            showToast("已取消默认，下次启动恢复上次方案")
        } else {
            defaultPresetID = id
            save()
            showToast("已设「\(preset.name)」为默认启动方案")
        }
    }

    func clearDefaultPreset() {
        guard defaultPresetID != nil else { return }
        defaultPresetID = nil
        save()
        showToast("已改为记住上次关闭时的方案")
    }

    func setAppearance(_ newAppearance: AppAppearance) {
        appearance = newAppearance
        save()
    }

    // MARK: - Group Management (Active Preset)

    @discardableResult
    func addGroup(named rawName: String? = nil) -> OptionGroup? {
        guard let presetIdx = activePresetIndex else { return nil }
        if presets[presetIdx].groups.count == 1 && presets[presetIdx].groups[0].name == "默认分组" {
            presets[presetIdx].groups[0].name = "第一组"
        }
        let nextIndex = presets[presetIdx].groups.count + 1
        let defaultName = Self.chineseGroupTitle(for: nextIndex)
        let finalName = (rawName?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? defaultName
        let newGroup = OptionGroup(name: finalName, options: [], pickCount: 1, allowDuplicates: false)
        presets[presetIdx].groups.append(newGroup)
        presets[presetIdx].updatedAt = Date()
        save()
        showToast("已添加分组「\(finalName)」")
        return newGroup
    }

    func renameGroup(groupID: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        presets[presetIdx].groups[gIdx].name = trimmed
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func deleteGroup(groupID: UUID) {
        guard let presetIdx = activePresetIndex,
              presets[presetIdx].groups.count > 1,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else {
            showToast("至少需要保留一个分组")
            return
        }
        let deletedName = presets[presetIdx].groups[gIdx].name
        presets[presetIdx].groups.remove(at: gIdx)
        presets[presetIdx].updatedAt = Date()
        save()
        showToast("已删除分组「\(deletedName)」")
    }

    func moveGroup(groupID: UUID, direction: Int) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        let target = gIdx + direction
        guard target >= 0 && target < presets[presetIdx].groups.count else { return }
        presets[presetIdx].groups.swapAt(gIdx, target)
        presets[presetIdx].updatedAt = Date()
        save()
    }

    private static func chineseGroupTitle(for index: Int) -> String {
        let digits = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
        if index >= 1 && index <= 10 {
            return "第\(digits[index])组"
        }
        return "第 \(index) 组"
    }

    // MARK: - Options Management (Per Group)

    func addOption(named rawName: String, to groupID: UUID) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        presets[presetIdx].groups[gIdx].options.append(RandomOption(name: trimmed))
        presets[presetIdx].groups[gIdx].pickCount = presets[presetIdx].groups[gIdx].clampedPickCount
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func addOptionsBatch(from rawText: String, to groupID: UUID) -> Int {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return 0 }
        let separators = CharacterSet(charactersIn: "\n\r,，、;；")
        let names = rawText
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return 0 }

        presets[presetIdx].groups[gIdx].options.append(contentsOf: names.map { RandomOption(name: $0) })
        presets[presetIdx].groups[gIdx].pickCount = presets[presetIdx].groups[gIdx].clampedPickCount
        presets[presetIdx].updatedAt = Date()
        save()
        showToast("已向「\(presets[presetIdx].groups[gIdx].name)」添加 \(names.count) 项")
        return names.count
    }

    func renameOption(id optionID: UUID, in groupID: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx),
              let optIdx = presets[presetIdx].groups[gIdx].options.firstIndex(where: { $0.id == optionID }) else {
            return
        }
        presets[presetIdx].groups[gIdx].options[optIdx].name = trimmed
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func deleteOption(id optionID: UUID, in groupID: UUID) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        presets[presetIdx].groups[gIdx].options.removeAll(where: { $0.id == optionID })
        presets[presetIdx].groups[gIdx].pickCount = presets[presetIdx].groups[gIdx].clampedPickCount
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func moveOption(id optionID: UUID, in groupID: UUID, direction: Int) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx),
              let idx = presets[presetIdx].groups[gIdx].options.firstIndex(where: { $0.id == optionID }) else { return }
        let target = idx + direction
        guard target >= 0 && target < presets[presetIdx].groups[gIdx].options.count else { return }
        presets[presetIdx].groups[gIdx].options.swapAt(idx, target)
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func clearAllOptions(in groupID: UUID) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        let groupName = presets[presetIdx].groups[gIdx].name
        presets[presetIdx].groups[gIdx].options.removeAll()
        presets[presetIdx].groups[gIdx].pickCount = 1
        presets[presetIdx].updatedAt = Date()
        save()
        showToast("已清空「\(groupName)」的可选项")
    }

    // MARK: - Per-Group Draw Settings

    func setPickCount(_ count: Int, in groupID: UUID) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        let maxCount = presets[presetIdx].groups[gIdx].effectiveMaxPickCount
        let clamped = min(max(1, count), maxCount)
        if presets[presetIdx].groups[gIdx].pickCount != clamped {
            presets[presetIdx].groups[gIdx].pickCount = clamped
            presets[presetIdx].updatedAt = Date()
            save()
        }
    }

    func incrementPickCount(in groupID: UUID) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        setPickCount(presets[presetIdx].groups[gIdx].clampedPickCount + 1, in: groupID)
    }

    func decrementPickCount(in groupID: UUID) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        setPickCount(presets[presetIdx].groups[gIdx].clampedPickCount - 1, in: groupID)
    }

    func setAllowDuplicates(_ allow: Bool, in groupID: UUID) {
        guard let presetIdx = activePresetIndex,
              let gIdx = groupIndex(for: groupID, in: presetIdx) else { return }
        presets[presetIdx].groups[gIdx].allowDuplicates = allow
        presets[presetIdx].groups[gIdx].pickCount = presets[presetIdx].groups[gIdx].clampedPickCount
        presets[presetIdx].updatedAt = Date()
        save()
    }

    // MARK: - Grouped Random Draw Engine

    func performDraw() {
        guard let idx = activePresetIndex else { return }
        let preset = presets[idx]
        let drawable = preset.drawableGroups
        guard !drawable.isEmpty else {
            showToast("请先为至少一个分组添加可选项")
            return
        }

        var rng = SystemRandomNumberGenerator()
        let finalGroupResults: [GroupDrawResult] = drawable.map { group in
            Self.drawGroup(group, using: &rng)
        }

        let finalResult = DrawResult(
            groupResults: finalGroupResults,
            timestamp: Date()
        )

        // Persist immediately so force-closing preserves the latest draw state.
        presets[idx].lastResult = finalResult
        presets[idx].history.insert(finalResult, at: 0)
        if presets[idx].history.count > Self.maxHistoryCount {
            presets[idx].history.removeLast(presets[idx].history.count - Self.maxHistoryCount)
        }
        presets[idx].updatedAt = Date()
        save()

        // Smooth kinetic shuffle animation (~0.38s) with haptics.
        rollingTask?.cancel()
        isRolling = true
        let targetPresetID = preset.id

        rollingTask = Task { [weak self] in
            guard let self else { return }
            let frames = 6
            let frameDelayNs: UInt64 = 55_000_000
            for frame in 0..<frames {
                if Task.isCancelled { return }
                var previewRng = SystemRandomNumberGenerator()
                let previewGroups = drawable.map { group in
                    Self.drawGroup(group, using: &previewRng)
                }
                withAnimation(.easeOut(duration: 0.08)) {
                    self.rollingPreviewGroups = previewGroups
                }
                if frame == 0 || frame == 3 {
                    Haptics.light()
                }
                try? await Task.sleep(nanoseconds: frameDelayNs)
            }
            if Task.isCancelled { return }
            if self.activePresetID == targetPresetID {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                    self.isRolling = false
                    self.rollingPreviewGroups = []
                }
                Haptics.success()
            } else {
                self.isRolling = false
                self.rollingPreviewGroups = []
            }
        }
    }

    private static func drawGroup(_ group: OptionGroup, using rng: inout SystemRandomNumberGenerator) -> GroupDrawResult {
        let count = group.clampedPickCount
        let pool = group.options
        let selected: [RandomOption]
        if group.allowDuplicates {
            var picks: [RandomOption] = []
            picks.reserveCapacity(count)
            for _ in 0..<count {
                if let pick = pool.randomElement(using: &rng) {
                    picks.append(pick)
                }
            }
            selected = picks
        } else {
            selected = Array(pool.shuffled(using: &rng).prefix(count))
        }

        let entries = selected.enumerated().map { offset, option in
            DrawnEntry(optionID: option.id, name: option.name, order: offset + 1)
        }
        return GroupDrawResult(
            groupID: group.id,
            groupName: group.name,
            items: entries,
            requestedCount: count,
            allowDuplicates: group.allowDuplicates
        )
    }

    func clearCurrentResult() {
        guard let idx = activePresetIndex else { return }
        cancelRollingAnimation()
        presets[idx].lastResult = nil
        presets[idx].updatedAt = Date()
        save()
    }

    func clearHistoryForActivePreset() {
        guard let idx = activePresetIndex else { return }
        presets[idx].history.removeAll()
        presets[idx].updatedAt = Date()
        save()
        showToast("已清空历史记录")
    }

    private func cancelRollingAnimation() {
        rollingTask?.cancel()
        rollingTask = nil
        isRolling = false
        rollingPreviewGroups = []
    }

    // MARK: - Toast

    func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
            toastMessage = message
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self.toastMessage = nil
            }
        }
    }

    // MARK: - Starter Data

    private static func makeFallbackPreset() -> RandomPreset {
        RandomPreset(
            name: "默认随机",
            icon: "sparkles",
            theme: .azure,
            groups: [
                OptionGroup(
                    name: "默认分组",
                    options: [
                        RandomOption(name: "选项 A"),
                        RandomOption(name: "选项 B"),
                        RandomOption(name: "选项 C")
                    ],
                    pickCount: 1,
                    allowDuplicates: false
                )
            ]
        )
    }

    private static func makeStarterPresets() -> [RandomPreset] {
        [
            RandomPreset(
                name: "今天吃什么",
                icon: "fork.knife",
                theme: .amber,
                groups: [
                    OptionGroup(
                        name: "默认分组",
                        options: [
                            RandomOption(name: "日式拉面"),
                            RandomOption(name: "麻辣香锅"),
                            RandomOption(name: "轻食沙拉"),
                            RandomOption(name: "炭火烤肉"),
                            RandomOption(name: "家常小炒"),
                            RandomOption(name: "手工意面")
                        ],
                        pickCount: 1,
                        allowDuplicates: false
                    )
                ]
            ),
            RandomPreset(
                name: "分组搭配",
                icon: "wand.and.stars",
                theme: .azure,
                groups: [
                    OptionGroup(
                        name: "第一组",
                        options: [
                            RandomOption(name: "选项 A"),
                            RandomOption(name: "选项 B"),
                            RandomOption(name: "选项 C")
                        ],
                        pickCount: 3,
                        allowDuplicates: false
                    ),
                    OptionGroup(
                        name: "第二组",
                        options: [
                            RandomOption(name: "选项 1"),
                            RandomOption(name: "选项 2"),
                            RandomOption(name: "选项 3"),
                            RandomOption(name: "选项 4")
                        ],
                        pickCount: 1,
                        allowDuplicates: false
                    )
                ]
            ),
            RandomPreset(
                name: "幸运抽签",
                icon: "dice.fill",
                theme: .aurora,
                groups: [
                    OptionGroup(
                        name: "默认分组",
                        options: [
                            RandomOption(name: "1 号"),
                            RandomOption(name: "2 号"),
                            RandomOption(name: "3 号"),
                            RandomOption(name: "4 号"),
                            RandomOption(name: "5 号"),
                            RandomOption(name: "6 号")
                        ],
                        pickCount: 1,
                        allowDuplicates: true
                    )
                ]
            )
        ]
    }
}
