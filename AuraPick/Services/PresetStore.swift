import Foundation
import SwiftUI

@MainActor
final class PresetStore: ObservableObject {
    @Published var presets: [RandomPreset]
    @Published var activePresetID: UUID
    @Published var defaultPresetID: UUID?
    @Published var appearance: AppAppearance

    @Published var isRolling: Bool = false
    @Published var rollingPreviewNames: [String] = []
    @Published var toastMessage: String?

    private var rollingTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    private static let userDefaultsKey = "com.nauuuu.aurapick.persisted_state.v1"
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

    // MARK: - Persistence

    func save() {
        let state = PersistedAppState(
            schemaVersion: 1,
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
            schemaVersion: 1,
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

        let newPreset = RandomPreset(
            name: finalName,
            icon: icon,
            theme: theme,
            options: parsedOptions,
            pickCount: 1,
            allowDuplicates: false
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
        let copiedOptions = source.options.map { RandomOption(name: $0.name) }
        let copy = RandomPreset(
            name: "\(source.name) 副本",
            icon: source.icon,
            theme: source.theme,
            options: copiedOptions,
            pickCount: source.pickCount,
            allowDuplicates: source.allowDuplicates,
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

    // MARK: - Options Management (Active Preset)

    func addOption(named rawName: String) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = activePresetIndex else { return }
        presets[idx].options.append(RandomOption(name: trimmed))
        presets[idx].pickCount = presets[idx].clampedPickCount
        presets[idx].updatedAt = Date()
        save()
    }

    func addOptionsBatch(from rawText: String) -> Int {
        guard let idx = activePresetIndex else { return 0 }
        let separators = CharacterSet(charactersIn: "\n\r,，、;；")
        let names = rawText
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return 0 }

        presets[idx].options.append(contentsOf: names.map { RandomOption(name: $0) })
        presets[idx].pickCount = presets[idx].clampedPickCount
        presets[idx].updatedAt = Date()
        save()
        showToast("已添加 \(names.count) 个可选项")
        return names.count
    }

    func renameOption(id: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let presetIdx = activePresetIndex,
              let optIdx = presets[presetIdx].options.firstIndex(where: { $0.id == id }) else {
            return
        }
        presets[presetIdx].options[optIdx].name = trimmed
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func deleteOption(id: UUID) {
        guard let presetIdx = activePresetIndex else { return }
        presets[presetIdx].options.removeAll(where: { $0.id == id })
        presets[presetIdx].pickCount = presets[presetIdx].clampedPickCount
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func moveOption(id: UUID, direction: Int) {
        guard let presetIdx = activePresetIndex,
              let idx = presets[presetIdx].options.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + direction
        guard target >= 0 && target < presets[presetIdx].options.count else { return }
        presets[presetIdx].options.swapAt(idx, target)
        presets[presetIdx].updatedAt = Date()
        save()
    }

    func clearAllOptions() {
        guard let presetIdx = activePresetIndex else { return }
        presets[presetIdx].options.removeAll()
        presets[presetIdx].pickCount = 1
        presets[presetIdx].updatedAt = Date()
        save()
        showToast("已清空当前方案的可选项")
    }

    // MARK: - Draw Settings

    func setPickCount(_ count: Int) {
        guard let idx = activePresetIndex else { return }
        let maxCount = presets[idx].effectiveMaxPickCount
        let clamped = min(max(1, count), maxCount)
        if presets[idx].pickCount != clamped {
            presets[idx].pickCount = clamped
            presets[idx].updatedAt = Date()
            save()
        }
    }

    func incrementPickCount() {
        setPickCount(activePreset.clampedPickCount + 1)
    }

    func decrementPickCount() {
        setPickCount(activePreset.clampedPickCount - 1)
    }

    func setAllowDuplicates(_ allow: Bool) {
        guard let idx = activePresetIndex else { return }
        presets[idx].allowDuplicates = allow
        presets[idx].pickCount = presets[idx].clampedPickCount
        presets[idx].updatedAt = Date()
        save()
    }

    // MARK: - Random Draw Engine

    func performDraw() {
        guard let idx = activePresetIndex else { return }
        let preset = presets[idx]
        guard preset.canDraw else {
            showToast("请先添加至少一个可选项")
            return
        }

        let count = preset.clampedPickCount
        let allowDup = preset.allowDuplicates
        let pool = preset.options

        var rng = SystemRandomNumberGenerator()
        let selectedOptions: [RandomOption]
        if allowDup {
            var drawn: [RandomOption] = []
            drawn.reserveCapacity(count)
            for _ in 0..<count {
                if let pick = pool.randomElement(using: &rng) {
                    drawn.append(pick)
                }
            }
            selectedOptions = drawn
        } else {
            selectedOptions = Array(pool.shuffled(using: &rng).prefix(count))
        }

        let entries = selectedOptions.enumerated().map { offset, option in
            DrawnEntry(optionID: option.id, name: option.name, order: offset + 1)
        }

        let finalResult = DrawResult(
            items: entries,
            timestamp: Date(),
            requestedCount: count,
            allowDuplicates: allowDup
        )

        // Persist immediately so even an abrupt force-quit preserves the latest draw state.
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
                let preview: [String]
                if allowDup {
                    preview = (0..<count).compactMap { _ in pool.randomElement(using: &previewRng)?.name }
                } else {
                    preview = Array(pool.shuffled(using: &previewRng).prefix(count)).map(\.name)
                }
                withAnimation(.easeOut(duration: 0.08)) {
                    self.rollingPreviewNames = preview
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
                    self.rollingPreviewNames = []
                }
                Haptics.success()
            } else {
                self.isRolling = false
                self.rollingPreviewNames = []
            }
        }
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
        rollingPreviewNames = []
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
            options: [
                RandomOption(name: "选项 A"),
                RandomOption(name: "选项 B"),
                RandomOption(name: "选项 C")
            ],
            pickCount: 1,
            allowDuplicates: false
        )
    }

    private static func makeStarterPresets() -> [RandomPreset] {
        [
            RandomPreset(
                name: "今天吃什么",
                icon: "fork.knife",
                theme: .amber,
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
            ),
            RandomPreset(
                name: "周末计划",
                icon: "sparkles",
                theme: .azure,
                options: [
                    RandomOption(name: "看场电影"),
                    RandomOption(name: "城市漫步"),
                    RandomOption(name: "咖啡馆阅读"),
                    RandomOption(name: "运动健身"),
                    RandomOption(name: "宅家打游戏")
                ],
                pickCount: 2,
                allowDuplicates: false
            ),
            RandomPreset(
                name: "幸运抽签",
                icon: "dice.fill",
                theme: .aurora,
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
    }
}
