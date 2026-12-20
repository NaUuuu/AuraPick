import SwiftUI
import UIKit

struct MainContentView: View {
    @EnvironmentObject private var store: PresetStore
    @Environment(\.colorScheme) private var colorScheme

    @State private var newOptionText: String = ""
    @State private var editingOptionID: UUID?
    @State private var editingOptionText: String = ""
    @State private var isReorderMode: Bool = false

    @State private var showSchemeManager: Bool = false
    @State private var showQuickCreateScheme: Bool = false
    @State private var showBatchAdd: Bool = false
    @State private var showHistory: Bool = false
    @State private var showClearOptionsConfirm: Bool = false
    @State private var editingActiveScheme: RandomPreset?

    @FocusState private var isNewOptionFocused: Bool
    @FocusState private var isInlineEditFocused: Bool

    private var preset: RandomPreset {
        store.activePreset
    }

    private var theme: SchemeTheme {
        preset.theme
    }

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "MM/dd HH:mm"
        return df
    }()

    var body: some View {
        ZStack(alignment: .top) {
            AmbientAuroraBackground(theme: theme)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    topHeaderBar

                    schemeQuickSwitcher

                    resultStageCard

                    drawRulesCard

                    optionsSectionCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 26)
            }
            .scrollDismissesKeyboard(.interactively)

            if let toast = store.toastMessage {
                toastPill(toast)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            floatingBottomActionDock
        }
        .sheet(isPresented: $showSchemeManager) {
            SchemeManagerSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showQuickCreateScheme) {
            SchemeEditorSheet(mode: .create)
                .environmentObject(store)
        }
        .sheet(item: $editingActiveScheme) { target in
            SchemeEditorSheet(mode: .edit(target))
                .environmentObject(store)
        }
        .sheet(isPresented: $showBatchAdd) {
            BatchAddOptionsSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showHistory) {
            DrawHistorySheet()
                .environmentObject(store)
        }
        .confirmationDialog(
            "清空「\(preset.name)」的全部可选项？",
            isPresented: $showClearOptionsConfirm,
            titleVisibility: .visible
        ) {
            Button("全部清空", role: .destructive) {
                Haptics.medium()
                cancelInlineEdit()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    store.clearAllOptions()
                }
            }
            Button("取消", role: .cancel) {}
        }
        .onChange(of: store.activePresetID) { _ in
            cancelInlineEdit()
            isReorderMode = false
        }
    }

    // MARK: - Top Header Bar

    private var topHeaderBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.light()
                showSchemeManager = true
            } label: {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(theme.gradient)
                            .frame(width: 40, height: 40)
                            .shadow(color: theme.primary.opacity(0.32), radius: 8, y: 3)
                        Image(systemName: preset.icon)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(preset.name)
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            if store.isDefault(preset) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.orange)
                            }

                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.secondary)
                        }

                        Text(headerSubtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 6)

            HStack(spacing: 9) {
                Button {
                    Haptics.light()
                    showHistory = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 40, height: 40)
                        .liquidGlassCapsule()
                }
                .buttonStyle(TactileScaleButtonStyle())
                .accessibilityLabel("抽取记录")

                Button {
                    Haptics.light()
                    showSchemeManager = true
                } label: {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.primary)
                        .frame(width: 40, height: 40)
                        .liquidGlassCapsule(tint: theme.primary.opacity(0.10))
                }
                .buttonStyle(TactileScaleButtonStyle())
                .accessibilityLabel("管理随机方案")
            }
        }
        .padding(.top, 2)
    }

    private var headerSubtitle: String {
        let startupHint = store.isDefault(preset)
            ? "默认启动方案"
            : (store.defaultPreset == nil ? "记住上次打开" : "临时切换中")
        return "\(startupHint) · \(preset.options.count) 个可选项"
    }

    // MARK: - Horizontal Quick Scheme Switcher

    private var schemeQuickSwitcher: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(store.presets) { item in
                        let isSelected = item.id == store.activePresetID
                        let isDefault = store.isDefault(item)

                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                                store.selectPreset(item.id)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(item.name)
                                    .font(.system(size: 14, weight: isSelected ? .semibold : .medium, design: .rounded))
                                    .lineLimit(1)
                                if isDefault {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(isSelected ? Color.yellow : Color.orange)
                                }
                            }
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(item.theme.gradient)
                                        .shadow(color: item.theme.primary.opacity(0.32), radius: 8, y: 3)
                                }
                            }
                            .modifier(ConditionalGlassChipModifier(applyGlass: !isSelected))
                        }
                        .buttonStyle(TactileScaleButtonStyle(scale: 0.95))
                        .contextMenu {
                            Button {
                                editingActiveScheme = item
                            } label: {
                                Label("编辑方案名称", systemImage: "pencil")
                            }
                            Button {
                                store.toggleDefaultPreset(id: item.id)
                            } label: {
                                Label(isDefault ? "取消默认启动" : "设为默认启动", systemImage: isDefault ? "star.slash" : "star.fill")
                            }
                            Button {
                                store.duplicatePreset(id: item.id)
                            } label: {
                                Label("复制方案", systemImage: "plus.square.on.square")
                            }
                        }
                        .id(item.id)
                    }

                    Button {
                        Haptics.light()
                        showQuickCreateScheme = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                            Text("新方案")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .liquidGlassCapsule(tint: theme.primary.opacity(0.08))
                    }
                    .buttonStyle(TactileScaleButtonStyle(scale: 0.95))
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 2)
            }
            .onChange(of: store.activePresetID) { targetID in
                withAnimation(.easeInOut(duration: 0.3)) {
                    proxy.scrollTo(targetID, anchor: .center)
                }
            }
        }
    }

    // MARK: - Hero Result Stage Card

    private var resultStageCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.isRolling ? theme.secondary : (preset.lastResult != nil ? theme.primary : Color.secondary.opacity(0.4)))
                        .frame(width: 8, height: 8)
                        .shadow(color: theme.primary.opacity(0.6), radius: 4)
                    Text(store.isRolling ? "正在随机生成..." : (preset.lastResult != nil ? "最近一次结果" : "等待随机抽取"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                if let result = preset.lastResult, !store.isRolling {
                    Text("· \(formatResultTime(result.timestamp))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                if let result = preset.lastResult, !store.isRolling {
                    HStack(spacing: 8) {
                        Button {
                            UIPasteboard.general.string = result.formattedSummary
                            Haptics.light()
                            store.showToast("已复制结果到剪贴板")
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(theme.primary)
                                .frame(width: 30, height: 30)
                                .background(theme.primary.opacity(0.12), in: Circle())
                        }
                        .buttonStyle(TactileScaleButtonStyle())
                        .accessibilityLabel("复制结果")

                        Button {
                            Haptics.light()
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                store.clearCurrentResult()
                            }
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .buttonStyle(TactileScaleButtonStyle())
                        .accessibilityLabel("清除当前结果")
                    }
                }
            }

            resultStageBody
                .frame(maxWidth: .infinity)
                .frame(minHeight: 124)

            if let result = preset.lastResult, !store.isRolling {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.caption2)
                        .foregroundStyle(theme.primary)
                    Text("已自动保存 · 共 \(result.items.count) 项 · \(result.allowDuplicates ? "可重复" : "不重复")")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(theme.primary.opacity(0.09), in: Capsule())
            }
        }
        .padding(20)
        .liquidGlassCard(cornerRadius: 30, tint: theme.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
    }

    @ViewBuilder
    private var resultStageBody: some View {
        if store.isRolling {
            rollingStageView
        } else if let result = preset.lastResult, !result.items.isEmpty {
            if result.items.count == 1, let single = result.items.first {
                VStack(spacing: 8) {
                    Text(single.name)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: colorScheme == .dark
                                    ? [.white, theme.secondary.opacity(0.95)]
                                    : [.primary, theme.primary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.55)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 22)
                        .frame(maxWidth: .infinity)
                        .innerGlassWell(cornerRadius: 22)
                }
                .id(result.id)
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            } else {
                VStack(spacing: 12) {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 130), spacing: 10)],
                        spacing: 10
                    ) {
                        ForEach(result.items) { entry in
                            HStack(spacing: 8) {
                                Text("\(entry.order)")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .frame(width: 22, height: 22)
                                    .background(theme.gradient, in: Circle())

                                Text(entry.name)
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.8)
                                    .multilineTextAlignment(.leading)

                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 11)
                            .innerGlassWell(cornerRadius: 16)
                        }
                    }

                    let summary = result.duplicateSummary
                    if result.allowDuplicates && summary.count < result.items.count {
                        let summaryText = summary
                            .map { "\($0.name) ×\($0.count)" }
                            .joined(separator: "  ·  ")
                        Text("频次统计：\(summaryText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                }
                .id(result.id)
                .transition(.scale(scale: 0.94).combined(with: .opacity))
            }
        } else {
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(theme.primary.opacity(0.14))
                        .frame(width: 56, height: 56)
                    Image(systemName: "sparkles")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(theme.gradient)
                }

                Text("轻点下方按钮生成随机结果")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.88))

                Text("每次结果都会自动保存，重启 App 依旧保持原状")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 10)
        }
    }

    private var rollingStageView: some View {
        let previews = store.rollingPreviewNames
        return Group {
            if previews.count <= 1 {
                Text(previews.first ?? "...")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
                    .innerGlassWell(cornerRadius: 22)
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 130), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(Array(previews.enumerated()), id: \.offset) { offset, title in
                        HStack(spacing: 8) {
                            Text("\(offset + 1)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(
                                    LinearGradient(
                                        colors: [theme.primary.opacity(0.75), theme.secondary.opacity(0.75)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    in: Circle()
                                )
                            Text(title)
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.primary.opacity(0.75))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .innerGlassWell(cornerRadius: 16)
                    }
                }
            }
        }
    }

    // MARK: - Draw Rules Control Card

    private var drawRulesCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("每次随机数量")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text(
                        preset.allowDuplicates
                            ? "已允许重复，可自由设置 1–99 项"
                            : (preset.options.isEmpty
                                ? "请先添加可选项"
                                : "不重复模式下最多抽 \(preset.options.count) 项")
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    Button {
                        Haptics.selection()
                        store.decrementPickCount()
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(preset.clampedPickCount > 1 ? Color.primary : Color.secondary.opacity(0.4))
                            .frame(width: 36, height: 34)
                    }
                    .disabled(preset.clampedPickCount <= 1)

                    Text("\(preset.clampedPickCount)")
                        .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(theme.primary)
                        .frame(minWidth: 34)
                        .contentTransition(.numericText())

                    Button {
                        Haptics.selection()
                        store.incrementPickCount()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(preset.clampedPickCount < preset.effectiveMaxPickCount ? Color.primary : Color.secondary.opacity(0.4))
                            .frame(width: 36, height: 34)
                    }
                    .disabled(preset.clampedPickCount >= preset.effectiveMaxPickCount)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .innerGlassWell(cornerRadius: 16)
            }

            Divider()
                .overlay(Color.primary.opacity(0.08))

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("允许重复")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text(preset.allowDuplicates ? "同一可选项在单次抽取中可重复出现" : "单次抽出的所有结果互不重复")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Toggle(
                    "允许重复",
                    isOn: Binding(
                        get: { preset.allowDuplicates },
                        set: { newValue in
                            Haptics.selection()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                store.setAllowDuplicates(newValue)
                            }
                        }
                    )
                )
                .labelsHidden()
                .tint(theme.primary)
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 26)
    }

    // MARK: - Options Management Card

    private var optionsSectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("可选项")
                    .font(.system(size: 17, weight: .bold, design: .rounded))

                Text("\(preset.options.count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(theme.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(theme.primary.opacity(0.13), in: Capsule())

                Spacer()

                Button {
                    Haptics.light()
                    showBatchAdd = true
                } label: {
                    Label("批量", systemImage: "text.badge.plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.primary.opacity(0.11), in: Capsule())
                }
                .buttonStyle(TactileScaleButtonStyle())

                if preset.options.count > 1 {
                    Button {
                        Haptics.selection()
                        cancelInlineEdit()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            isReorderMode.toggle()
                        }
                    } label: {
                        Image(systemName: isReorderMode ? "checkmark" : "arrow.up.arrow.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isReorderMode ? Color.white : Color.secondary)
                            .frame(width: 30, height: 28)
                            .background(
                                Capsule().fill(
                                    isReorderMode
                                        ? AnyShapeStyle(theme.gradient)
                                        : AnyShapeStyle(Color.primary.opacity(0.06))
                                )
                            )
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                    .accessibilityLabel(isReorderMode ? "完成排序" : "调整顺序")
                }

                if !preset.options.isEmpty {
                    Button {
                        Haptics.light()
                        showClearOptionsConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 28)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                    .accessibilityLabel("清空可选项")
                }
            }

            // Quick-add input row
            HStack(spacing: 10) {
                TextField("输入新选项名称，点击 + 或回车添加", text: $newOptionText)
                    .focused($isNewOptionFocused)
                    .font(.subheadline)
                    .submitLabel(.done)
                    .onSubmit {
                        submitNewOption()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .innerGlassWell(cornerRadius: 16)

                Button {
                    submitNewOption()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(
                            Circle().fill(
                                newOptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? AnyShapeStyle(theme.primary.opacity(0.35))
                                    : AnyShapeStyle(theme.gradient)
                            )
                        )
                        .shadow(
                            color: newOptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? .clear
                                : theme.primary.opacity(0.32),
                            radius: 8,
                            y: 3
                        )
                }
                .buttonStyle(TactileScaleButtonStyle())
                .disabled(newOptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("添加可选项")
            }

            // Options list
            if preset.options.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text("还没有可选项")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("在上方输入自定义名称，或点右上角「批量」快速导入")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .innerGlassWell(cornerRadius: 18)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(Array(preset.options.enumerated()), id: \.element.id) { index, option in
                        optionRow(option: option, index: index)
                    }
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 26)
    }

    private func optionRow(option: RandomOption, index: Int) -> some View {
        let isEditing = editingOptionID == option.id

        return HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(theme.primary)
                .frame(width: 26, height: 26)
                .background(theme.primary.opacity(0.12), in: Circle())

            if isEditing {
                TextField("选项名称", text: $editingOptionText)
                    .focused($isInlineEditFocused)
                    .font(.subheadline.weight(.medium))
                    .submitLabel(.done)
                    .onSubmit {
                        commitInlineEdit(for: option.id)
                    }

                Button {
                    commitInlineEdit(for: option.id)
                } label: {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(theme.gradient, in: Circle())
                }
                .buttonStyle(TactileScaleButtonStyle())

                Button {
                    cancelInlineEdit()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(TactileScaleButtonStyle())
            } else {
                Button {
                    if !isReorderMode {
                        beginInlineEdit(for: option)
                    }
                } label: {
                    HStack {
                        Text(option.name)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isReorderMode {
                    HStack(spacing: 6) {
                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                store.moveOption(id: option.id, direction: -1)
                            }
                        } label: {
                            Image(systemName: "chevron.up")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(index > 0 ? Color.primary : Color.secondary.opacity(0.4))
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .disabled(index == 0)

                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                store.moveOption(id: option.id, direction: 1)
                            }
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(index < preset.options.count - 1 ? Color.primary : Color.secondary.opacity(0.4))
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .disabled(index >= preset.options.count - 1)
                    }
                } else {
                    HStack(spacing: 6) {
                        Button {
                            beginInlineEdit(for: option)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.05), in: Circle())
                        }
                        .buttonStyle(TactileScaleButtonStyle())
                        .accessibilityLabel("重命名选项")

                        Button {
                            Haptics.light()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                store.deleteOption(id: option.id)
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.05), in: Circle())
                        }
                        .buttonStyle(TactileScaleButtonStyle())
                        .accessibilityLabel("删除选项")
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .innerGlassWell(cornerRadius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isEditing ? theme.primary.opacity(0.65) : Color.clear, lineWidth: 1.2)
        )
    }

    // MARK: - Pinned Bottom Draw Action Dock

    private var floatingBottomActionDock: some View {
        VStack(spacing: 0) {
            Button {
                isNewOptionFocused = false
                cancelInlineEdit()
                Haptics.medium()
                store.performDraw()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: store.isRolling ? "sparkle" : "sparkles")
                        .font(.system(size: 19, weight: .bold))
                        .rotationEffect(.degrees(store.isRolling ? 180 : 0))
                        .animation(
                            store.isRolling
                                ? .linear(duration: 0.6).repeatForever(autoreverses: false)
                                : .default,
                            value: store.isRolling
                        )

                    Text(primaryButtonTitle)
                        .font(.system(size: 18, weight: .bold, design: .rounded))

                    if preset.canDraw {
                        Text(preset.ruleDescription)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.95))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.20), in: Capsule())
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(
                    Capsule().fill(
                        preset.canDraw
                            ? AnyShapeStyle(theme.gradient)
                            : AnyShapeStyle(Color.secondary.opacity(0.35))
                    )
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.55), .white.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                )
                .shadow(
                    color: preset.canDraw ? theme.primary.opacity(0.38) : .clear,
                    radius: 16,
                    x: 0,
                    y: 7
                )
            }
            .buttonStyle(TactileScaleButtonStyle(scale: 0.97))
            .disabled(!preset.canDraw)
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 8)
        }
        .background(
            LinearGradient(
                colors: [
                    (colorScheme == .dark ? Color.black : Color.white).opacity(0.0),
                    (colorScheme == .dark ? Color(red: 0.04, green: 0.05, blue: 0.09) : Color(red: 0.94, green: 0.96, blue: 0.99)).opacity(0.86)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private var primaryButtonTitle: String {
        if !preset.canDraw {
            return "请先添加可选项"
        }
        if store.isRolling {
            return "正在随机..."
        }
        return preset.lastResult == nil ? "开始随机" : "再抽一次"
    }

    // MARK: - Toast

    private func toastPill(_ message: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark.circle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(theme.primary)
            Text(message)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .liquidGlassCapsule(tint: theme.primary.opacity(0.08), interactive: false)
    }

    // MARK: - Helpers

    private func submitNewOption() {
        let trimmed = newOptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        Haptics.light()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            store.addOption(named: trimmed)
            newOptionText = ""
        }
    }

    private func beginInlineEdit(for option: RandomOption) {
        Haptics.selection()
        editingOptionID = option.id
        editingOptionText = option.name
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            isInlineEditFocused = true
        }
    }

    private func commitInlineEdit(for id: UUID) {
        let trimmed = editingOptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            Haptics.light()
            store.renameOption(id: id, newName: trimmed)
        }
        cancelInlineEdit()
    }

    private func cancelInlineEdit() {
        editingOptionID = nil
        editingOptionText = ""
        isInlineEditFocused = false
    }

    private func formatResultTime(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return "今天 \(Self.timeFormatter.string(from: date))"
        }
        return Self.dateTimeFormatter.string(from: date)
    }
}

private struct ConditionalGlassChipModifier: ViewModifier {
    let applyGlass: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if applyGlass {
            content.liquidGlassCapsule()
        } else {
            content
        }
    }
}
