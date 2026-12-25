import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct MainContentView: View {
    @EnvironmentObject private var store: PresetStore
    @Environment(\.colorScheme) private var colorScheme

    private static let scrollTopAnchorID = "main-scroll-top-anchor"

    @State private var showSchemeManager: Bool = false
    @State private var showQuickCreateScheme: Bool = false
    @State private var batchAddTarget: BatchAddOptionsSheet.Target?
    @State private var showHistory: Bool = false
    @State private var editingActiveScheme: RandomPreset?
    @State private var scrollToTopToken: UUID = UUID()
    @State private var isReorderingSchemes: Bool = false
    @State private var draggingPresetID: UUID?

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

            ScrollViewReader { verticalProxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        Color.clear
                            .frame(height: 0.5)
                            .id(Self.scrollTopAnchorID)

                        VStack(spacing: 16) {
                            topHeaderBar

                            schemeQuickSwitcher

                            resultStageCard

                            if !preset.isMultiGroup, let onlyGroup = preset.groups.first {
                                singleGroupRulesCard(for: onlyGroup)
                            }

                            groupsWorkspaceSection
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 8)
                        .padding(.bottom, 26)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: scrollToTopToken) { _ in
                    withAnimation(.spring(response: 0.46, dampingFraction: 0.88)) {
                        verticalProxy.scrollTo(Self.scrollTopAnchorID, anchor: .top)
                    }
                }
            }

            if let toast = store.toastMessage {
                toastPill(toast)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .onChange(of: store.presets.count) { count in
            if count <= 1 && isReorderingSchemes {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                    isReorderingSchemes = false
                }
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
        .sheet(item: $batchAddTarget) { target in
            BatchAddOptionsSheet(target: target)
                .environmentObject(store)
        }
        .sheet(isPresented: $showHistory) {
            DrawHistorySheet()
                .environmentObject(store)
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
                            .foregroundStyle(Color.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(preset.name)
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)

                            if store.isDefault(preset) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Color.orange)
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
                        .foregroundStyle(Color.primary)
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
        if preset.isMultiGroup {
            return "\(startupHint) · \(preset.groups.count) 个分组 · \(preset.totalOptionsCount) 项"
        }
        return "\(startupHint) · \(preset.totalOptionsCount) 个可选项"
    }

    // MARK: - Horizontal Quick Scheme Switcher

    private var schemeQuickSwitcher: some View {
        VStack(spacing: 8) {
            if isReorderingSchemes && store.presets.count > 1 {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(theme.primary)

                    Text("拖动胶囊或点左右箭头调整方案顺序")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    Button {
                        Haptics.selection()
                        draggingPresetID = nil
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            isReorderingSchemes = false
                        }
                    } label: {
                        Text("完成")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(theme.gradient, in: Capsule())
                    }
                    .buttonStyle(TactileScaleButtonStyle(scale: 0.94))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .liquidGlassCapsule(tint: theme.primary.opacity(0.08), interactive: false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    AdaptiveGlassContainer(spacing: 8) {
                        HStack(spacing: 10) {
                            ForEach(Array(store.presets.enumerated()), id: \.element.id) { index, item in
                                schemeSwitcherChip(for: item, at: index, scrollProxy: proxy)
                                    .id(item.id)
                            }

                            if !isReorderingSchemes {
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

                                if store.presets.count > 1 {
                                    Button {
                                        Haptics.selection()
                                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                            isReorderingSchemes = true
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "arrow.left.arrow.right")
                                                .font(.system(size: 11, weight: .bold))
                                            Text("排序")
                                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        }
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                        .liquidGlassCapsule()
                                    }
                                    .buttonStyle(TactileScaleButtonStyle(scale: 0.95))
                                    .accessibilityLabel("调整方案顺序")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 14)
                }
                .padding(.horizontal, -18)
                .padding(.top, -6)
                .padding(.bottom, -10)
                .onChange(of: store.activePresetID) { targetID in
                    withAnimation(.easeInOut(duration: 0.3)) {
                        proxy.scrollTo(targetID, anchor: .center)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func schemeSwitcherChip(
        for item: RandomPreset,
        at index: Int,
        scrollProxy: ScrollViewProxy
    ) -> some View {
        let isSelected = item.id == store.activePresetID
        let isDefault = store.isDefault(item)
        let canMoveLeft = index > 0
        let canMoveRight = index < store.presets.count - 1

        HStack(spacing: isReorderingSchemes ? 4 : 6) {
            if isReorderingSchemes {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        store.movePreset(id: item.id, direction: -1)
                        scrollProxy.scrollTo(item.id, anchor: .center)
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(
                            isSelected
                                ? Color.white.opacity(canMoveLeft ? 0.95 : 0.32)
                                : Color.primary.opacity(canMoveLeft ? 0.8 : 0.25)
                        )
                        .frame(width: 24, height: 24)
                        .background(
                            (isSelected ? Color.white.opacity(0.18) : Color.primary.opacity(0.06)),
                            in: Circle()
                        )
                }
                .buttonStyle(TactileScaleButtonStyle(scale: 0.9))
                .disabled(!canMoveLeft)
                .accessibilityLabel("向左移动方案")
            }

            Button {
                Haptics.selection()
                draggingPresetID = nil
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
                    if isDefault && !isReorderingSchemes {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(isSelected ? Color.yellow : Color.orange)
                    }
                }
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, isReorderingSchemes ? 4 : 0)
            }
            .buttonStyle(.plain)

            if isReorderingSchemes {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        store.movePreset(id: item.id, direction: 1)
                        scrollProxy.scrollTo(item.id, anchor: .center)
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(
                            isSelected
                                ? Color.white.opacity(canMoveRight ? 0.95 : 0.32)
                                : Color.primary.opacity(canMoveRight ? 0.8 : 0.25)
                        )
                        .frame(width: 24, height: 24)
                        .background(
                            (isSelected ? Color.white.opacity(0.18) : Color.primary.opacity(0.06)),
                            in: Circle()
                        )
                }
                .buttonStyle(TactileScaleButtonStyle(scale: 0.9))
                .disabled(!canMoveRight)
                .accessibilityLabel("向右移动方案")
            }
        }
        .padding(.horizontal, isReorderingSchemes ? 7 : 14)
        .padding(.vertical, isReorderingSchemes ? 6 : 9)
        .background {
            if isSelected {
                Capsule()
                    .fill(item.theme.gradient)
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.45), Color.white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.75
                            )
                    )
                    .shadow(
                        color: item.theme.primary.opacity(colorScheme == .dark ? 0.22 : 0.14),
                        radius: 10,
                        x: 0,
                        y: 4
                    )
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.16 : 0.04),
                        radius: 3,
                        x: 0,
                        y: 1
                    )
            }
        }
        .modifier(ConditionalGlassChipModifier(applyGlass: !isSelected))
        .contentShape([.interaction, .dragPreview, .contextMenuPreview], Capsule())
        .onDrag {
            draggingPresetID = item.id
            Haptics.light()
            return NSItemProvider(object: item.id.uuidString as NSString)
        }
        .onDrop(
            of: [.plainText],
            delegate: SchemeReorderDropDelegate(
                targetID: item.id,
                store: store,
                draggingID: $draggingPresetID
            )
        )
        .contextMenu {
            if store.presets.count > 1 {
                if canMoveLeft {
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            store.movePreset(id: item.id, direction: -1)
                        }
                    } label: {
                        Label("向左移动", systemImage: "chevron.left")
                    }
                }
                if canMoveRight {
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            store.movePreset(id: item.id, direction: 1)
                        }
                    } label: {
                        Label("向右移动", systemImage: "chevron.right")
                    }
                }
                if canMoveLeft {
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                            store.movePresetToFirst(id: item.id)
                        }
                    } label: {
                        Label("移到最前", systemImage: "arrow.left.to.line")
                    }
                }
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        isReorderingSchemes.toggle()
                    }
                } label: {
                    Label(isReorderingSchemes ? "完成排序" : "调整方案顺序", systemImage: "arrow.left.arrow.right")
                }
                Divider()
            }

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
                    Text(resultFooterText(for: result))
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

    private func resultFooterText(for result: DrawResult) -> String {
        if result.isMultiGroup {
            return "已自动保存 · \(result.groupResults.count) 个分组 · 共抽出 \(result.totalCount) 项"
        }
        if let single = result.groupResults.first {
            return "已自动保存 · 共 \(single.items.count) 项 · \(single.allowDuplicates ? "可重复" : "不重复")"
        }
        return "已自动保存"
    }

    @ViewBuilder
    private var resultStageBody: some View {
        if store.isRolling {
            rollingStageView
        } else if let result = preset.lastResult, !result.allItems.isEmpty {
            if result.isMultiGroup {
                multiGroupResultView(groupResults: result.groupResults, isPreview: false)
                    .id(result.id)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
            } else if let singleGroup = result.groupResults.first {
                singleGroupResultView(groupResult: singleGroup, resultID: result.id)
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

    @ViewBuilder
    private func singleGroupResultView(groupResult: GroupDrawResult, resultID: UUID) -> some View {
        if groupResult.items.count == 1, let single = groupResult.items.first {
            VStack(spacing: 8) {
                Text(single.name)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white, theme.secondary.opacity(0.95)]
                                : [Color.primary, theme.primary],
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
            .id(resultID)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
        } else {
            VStack(spacing: 12) {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 130), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(groupResult.items) { entry in
                        HStack(spacing: 8) {
                            Text("\(entry.order)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color.white)
                                .frame(width: 22, height: 22)
                                .background(theme.gradient, in: Circle())

                            Text(entry.name)
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.primary)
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

                let summary = groupResult.duplicateSummary
                if groupResult.allowDuplicates && summary.count < groupResult.items.count {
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
            .id(resultID)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        }
    }

    private func multiGroupResultView(groupResults: [GroupDrawResult], isPreview: Bool) -> some View {
        VStack(spacing: 11) {
            ForEach(Array(groupResults.enumerated()), id: \.element.id) { gIndex, groupRes in
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 6) {
                        Text("\(gIndex + 1)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(Color.white)
                            .frame(width: 19, height: 19)
                            .background(theme.gradient, in: Circle())

                        Text(groupRes.groupName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)

                        Spacer()

                        Text("抽 \(groupRes.items.count) 项 · \(groupRes.allowDuplicates ? "可重复" : "不重复")")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    if groupRes.items.count == 1, let only = groupRes.items.first {
                        Text(only.name)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(isPreview ? theme.primary.opacity(0.8) : Color.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(theme.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    } else {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 112), spacing: 8)],
                            spacing: 8
                        ) {
                            ForEach(groupRes.items) { entry in
                                HStack(spacing: 6) {
                                    Text("\(entry.order)")
                                        .font(.caption2.weight(.bold).monospacedDigit())
                                        .foregroundStyle(theme.primary)
                                        .frame(width: 19, height: 19)
                                        .background(theme.primary.opacity(0.14), in: Circle())

                                    Text(entry.name)
                                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                                        .foregroundStyle(isPreview ? Color.primary.opacity(0.75) : Color.primary)
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.8)

                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(theme.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }

                    if !isPreview {
                        let summary = groupRes.duplicateSummary
                        if groupRes.allowDuplicates && summary.count < groupRes.items.count {
                            let summaryText = summary
                                .map { "\($0.name) ×\($0.count)" }
                                .joined(separator: " · ")
                            Text("频次：\(summaryText)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(13)
                .innerGlassWell(cornerRadius: 18)
            }
        }
    }

    private var rollingStageView: some View {
        let previews = store.rollingPreviewGroups
        return Group {
            if previews.count > 1 {
                multiGroupResultView(groupResults: previews, isPreview: true)
            } else if let firstGroup = previews.first {
                if firstGroup.items.count <= 1 {
                    Text(firstGroup.items.first?.name ?? "...")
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
                        ForEach(firstGroup.items) { entry in
                            HStack(spacing: 8) {
                                Text("\(entry.order)")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .foregroundStyle(Color.white)
                                    .frame(width: 22, height: 22)
                                    .background(
                                        LinearGradient(
                                            colors: [theme.primary.opacity(0.75), theme.secondary.opacity(0.75)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        in: Circle()
                                    )
                                Text(entry.name)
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
            } else {
                ProgressView()
                    .tint(theme.primary)
            }
        }
    }

    // MARK: - Single-Group Rules Card

    private func singleGroupRulesCard(for group: OptionGroup) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("每次随机数量")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text(
                        group.allowDuplicates
                            ? "已允许重复，可自由设置 1–99 项"
                            : (group.options.isEmpty
                                ? "请先添加可选项"
                                : "不重复模式下最多抽 \(group.options.count) 项")
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    Button {
                        Haptics.selection()
                        store.decrementPickCount(in: group.id)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(group.clampedPickCount > 1 ? Color.primary : Color.secondary.opacity(0.4))
                            .frame(width: 36, height: 34)
                    }
                    .disabled(group.clampedPickCount <= 1)

                    Text("\(group.clampedPickCount)")
                        .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(theme.primary)
                        .frame(minWidth: 34)
                        .contentTransition(.numericText())

                    Button {
                        Haptics.selection()
                        store.incrementPickCount(in: group.id)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(group.clampedPickCount < group.effectiveMaxPickCount ? Color.primary : Color.secondary.opacity(0.4))
                            .frame(width: 36, height: 34)
                    }
                    .disabled(group.clampedPickCount >= group.effectiveMaxPickCount)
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
                    Text(group.allowDuplicates ? "同一可选项在单次抽取中可重复出现" : "单次抽出的所有结果互不重复")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Toggle(
                    "允许重复",
                    isOn: Binding(
                        get: { group.allowDuplicates },
                        set: { newValue in
                            Haptics.selection()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                store.setAllowDuplicates(newValue, in: group.id)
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

    // MARK: - Groups Workspace Section

    private var groupsWorkspaceSection: some View {
        VStack(spacing: 14) {
            if preset.isMultiGroup {
                HStack(spacing: 8) {
                    Text("选项分组")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)

                    Text("\(preset.groups.count) 组 · 共 \(preset.totalOptionsCount) 项")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(theme.primary.opacity(0.12), in: Capsule())

                    Spacer()

                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                            _ = store.addGroup()
                        }
                    } label: {
                        Label("新增分组", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .liquidGlassCapsule(tint: theme.primary.opacity(0.10))
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                }
                .padding(.horizontal, 4)
            }

            ForEach(Array(preset.groups.enumerated()), id: \.element.id) { gIndex, group in
                OptionGroupCardView(
                    group: group,
                    groupIndex: gIndex,
                    totalGroups: preset.groups.count,
                    theme: theme,
                    isMultiGroup: preset.isMultiGroup,
                    onRequestBatchAdd: { target in
                        batchAddTarget = target
                    },
                    onRequestAddGroup: {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                            _ = store.addGroup()
                        }
                    }
                )
            }

            if preset.isMultiGroup {
                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                        _ = store.addGroup()
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                        Text("添加新分组")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(theme.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .liquidGlassCard(cornerRadius: 22, tint: theme.primary.opacity(0.06), interactive: true)
                }
                .buttonStyle(TactileScaleButtonStyle())
            }
        }
    }

    // MARK: - Pinned Bottom Draw Action Dock

    private var floatingBottomActionDock: some View {
        VStack(spacing: 0) {
            Button {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                Haptics.medium()
                scrollToTopToken = UUID()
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
                .foregroundStyle(Color.white)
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
                                colors: [Color.white.opacity(0.55), Color.white.opacity(0.12)],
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
                .foregroundStyle(Color.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .liquidGlassCapsule(tint: theme.primary.opacity(0.08), interactive: false)
    }

    // MARK: - Helpers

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
