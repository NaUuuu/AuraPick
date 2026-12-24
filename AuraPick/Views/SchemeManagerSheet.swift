import SwiftUI
import UniformTypeIdentifiers

struct SchemeManagerSheet: View {
    @EnvironmentObject private var store: PresetStore
    @Environment(\.dismiss) private var dismiss

    @State private var editorMode: SchemeEditorSheet.Mode?
    @State private var pendingDeletePreset: RandomPreset?
    @State private var isReordering: Bool = false
    @State private var draggingPresetID: UUID?

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientAuroraBackground(theme: store.activePreset.theme)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        startupModeBanner

                        schemesListSection

                        appearanceSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 104)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomCreateDock
            }
            .navigationTitle("随机方案")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(item: $editorMode) { mode in
                SchemeEditorSheet(mode: mode)
                    .environmentObject(store)
            }
            .onChange(of: store.presets.count) { count in
                if count <= 1 && isReordering {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                        isReordering = false
                    }
                }
            }
            .alert(
                "删除方案",
                isPresented: Binding(
                    get: { pendingDeletePreset != nil },
                    set: { if !$0 { pendingDeletePreset = nil } }
                ),
                presenting: pendingDeletePreset
            ) { preset in
                Button("删除", role: .destructive) {
                    Haptics.medium()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        store.deletePreset(id: preset.id)
                    }
                    pendingDeletePreset = nil
                }
                Button("取消", role: .cancel) {
                    pendingDeletePreset = nil
                }
            } message: { preset in
                Text("确定删除「\(preset.name)」吗？该方案的可选项与历史记录也会一并清除。")
            }
        }
        .adaptiveSheetRadius(32)
    }

    private var startupModeBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        store.defaultPreset != nil
                            ? Color.orange.opacity(0.18)
                            : store.activePreset.theme.primary.opacity(0.16)
                    )
                    .frame(width: 42, height: 42)
                Image(systemName: store.defaultPreset != nil ? "star.fill" : "clock.badge.checkmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(store.defaultPreset != nil ? Color.orange : store.activePreset.theme.primary)
            }

            VStack(alignment: .leading, spacing: 3) {
                if let def = store.defaultPreset {
                    Text("默认启动：\(def.name)")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text("每次重新打开都会直接进入该方案")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("自动记忆上次方案")
                        .font(.subheadline.weight(.semibold))
                    Text("未设默认，重新打开将恢复上次关闭时的方案")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            if store.defaultPreset != nil {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        store.clearDefaultPreset()
                    }
                } label: {
                    Text("取消默认")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.orange)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Color.orange.opacity(0.14), in: Capsule())
                }
                .buttonStyle(TactileScaleButtonStyle())
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 24)
    }

    private var schemesListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("全部方案 (\(store.presets.count))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(isReordering ? "长按拖动卡片，或点击上下箭头调整顺序" : "点星标设默认 · 长按拖动或点排序可调整顺序")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Spacer(minLength: 6)

                if store.presets.count > 1 {
                    Button {
                        Haptics.selection()
                        draggingPresetID = nil
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            isReordering.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isReordering ? "checkmark" : "arrow.up.arrow.down")
                                .font(.caption2.weight(.bold))
                            Text(isReordering ? "完成" : "排序")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isReordering ? Color.white : store.activePreset.theme.primary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(
                                isReordering
                                    ? AnyShapeStyle(store.activePreset.theme.gradient)
                                    : AnyShapeStyle(store.activePreset.theme.primary.opacity(0.12))
                            )
                        )
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                }
            }
            .padding(.horizontal, 4)

            LazyVStack(spacing: 12) {
                ForEach(Array(store.presets.enumerated()), id: \.element.id) { index, preset in
                    schemeRow(for: preset, at: index)
                }
            }
        }
    }

    private func schemeRow(for preset: RandomPreset, at index: Int) -> some View {
        let isActive = preset.id == store.activePresetID
        let isDefault = store.isDefault(preset)
        let canMoveUp = index > 0
        let canMoveDown = index < store.presets.count - 1

        return HStack(spacing: 12) {
            Button {
                guard !isReordering else { return }
                Haptics.selection()
                draggingPresetID = nil
                store.selectPreset(preset.id)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(preset.theme.gradient)
                            .frame(width: 44, height: 44)
                            .shadow(color: preset.theme.primary.opacity(0.28), radius: 7, y: 3)
                        Image(systemName: preset.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(preset.name)
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)

                            if isActive {
                                Text("当前")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(preset.theme.gradient, in: Capsule())
                            }

                            if isDefault {
                                Text("默认")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Color.orange)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.16), in: Capsule())
                            }
                        }

                        Text(presetMetaText(for: preset))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        if let last = preset.lastResult {
                            Text("上次结果：\(last.compactSummary)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isReordering {
                HStack(spacing: 6) {
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            store.movePreset(id: preset.id, direction: -1)
                        }
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(canMoveUp ? Color.primary : Color.secondary.opacity(0.32))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(TactileScaleButtonStyle(scale: 0.9))
                    .disabled(!canMoveUp)
                    .accessibilityLabel("上移方案")

                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            store.movePreset(id: preset.id, direction: 1)
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(canMoveDown ? Color.primary : Color.secondary.opacity(0.32))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(TactileScaleButtonStyle(scale: 0.9))
                    .disabled(!canMoveDown)
                    .accessibilityLabel("下移方案")

                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 32)
                }
            } else {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        store.toggleDefaultPreset(id: preset.id)
                    }
                } label: {
                    Image(systemName: isDefault ? "star.fill" : "star")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isDefault ? Color.orange : Color.secondary)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle().fill(isDefault ? Color.orange.opacity(0.16) : Color.primary.opacity(0.05))
                        )
                }
                .buttonStyle(TactileScaleButtonStyle())
                .accessibilityLabel(isDefault ? "取消默认方案" : "设为默认方案")

                Menu {
                    Button {
                        editorMode = .edit(preset)
                    } label: {
                        Label("重命名与外观", systemImage: "pencil")
                    }

                    Button {
                        Haptics.selection()
                        store.toggleDefaultPreset(id: preset.id)
                    } label: {
                        Label(isDefault ? "取消默认启动" : "设为默认启动", systemImage: isDefault ? "star.slash" : "star.fill")
                    }

                    Button {
                        Haptics.light()
                        store.duplicatePreset(id: preset.id)
                    } label: {
                        Label("复制方案", systemImage: "plus.square.on.square")
                    }

                    if store.presets.count > 1 {
                        Divider()
                        if canMoveUp {
                            Button {
                                Haptics.selection()
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                    store.movePreset(id: preset.id, direction: -1)
                                }
                            } label: {
                                Label("上移一位", systemImage: "arrow.up")
                            }
                        }
                        if canMoveDown {
                            Button {
                                Haptics.selection()
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                    store.movePreset(id: preset.id, direction: 1)
                                }
                            } label: {
                                Label("下移一位", systemImage: "arrow.down")
                            }
                        }
                        if canMoveUp {
                            Button {
                                Haptics.selection()
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                                    store.movePresetToFirst(id: preset.id)
                                }
                            } label: {
                                Label("置顶方案", systemImage: "arrow.up.to.line")
                            }
                        }

                        Divider()
                        Button(role: .destructive) {
                            pendingDeletePreset = preset
                        } label: {
                            Label("删除方案", systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 34, height: 36)
                        .background(Circle().fill(Color.primary.opacity(0.05)))
                }
            }
        }
        .padding(14)
        .liquidGlassCard(
            cornerRadius: 24,
            tint: isActive ? preset.theme.primary.opacity(0.10) : .clear
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(isActive ? preset.theme.primary.opacity(0.55) : Color.clear, lineWidth: 1.4)
        )
        .contentShape([.interaction, .dragPreview], RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onDrag {
            draggingPresetID = preset.id
            Haptics.light()
            return NSItemProvider(object: preset.id.uuidString as NSString)
        }
        .onDrop(
            of: [.plainText],
            delegate: SchemeReorderDropDelegate(
                targetID: preset.id,
                store: store,
                draggingID: $draggingPresetID
            )
        )
    }

    private func presetMetaText(for preset: RandomPreset) -> String {
        if preset.isMultiGroup {
            return "\(preset.groups.count) 个分组 · \(preset.totalOptionsCount) 项 · \(preset.ruleDescription)"
        }
        return "\(preset.totalOptionsCount) 个选项 · \(preset.ruleDescription)"
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("外观模式")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            HStack(spacing: 8) {
                ForEach(AppAppearance.allCases) { mode in
                    let isSelected = store.appearance == mode
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            store.setAppearance(mode)
                        }
                    } label: {
                        Text(mode.title)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                Capsule().fill(
                                    isSelected
                                        ? AnyShapeStyle(store.activePreset.theme.gradient)
                                        : AnyShapeStyle(Color.primary.opacity(0.05))
                                )
                            )
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                }
            }
            .padding(6)
            .liquidGlassCard(cornerRadius: 22)
        }
    }

    private var bottomCreateDock: some View {
        Button {
            Haptics.light()
            editorMode = .create
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 19, weight: .semibold))
                Text("新建随机方案")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(store.activePreset.theme.gradient, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.9)
            )
            .shadow(color: store.activePreset.theme.primary.opacity(0.35), radius: 14, y: 6)
        }
        .buttonStyle(TactileScaleButtonStyle())
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }
}
