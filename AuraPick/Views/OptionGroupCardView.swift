import SwiftUI

struct OptionGroupCardView: View {
    @EnvironmentObject private var store: PresetStore

    let group: OptionGroup
    let groupIndex: Int
    let totalGroups: Int
    let theme: SchemeTheme
    let isMultiGroup: Bool
    let onRequestBatchAdd: (BatchAddOptionsSheet.Target) -> Void
    let onRequestAddGroup: () -> Void

    @State private var newOptionText: String = ""
    @State private var editingOptionID: UUID?
    @State private var editingOptionText: String = ""
    @State private var isEditingGroupName: Bool = false
    @State private var editingGroupNameText: String = ""
    @State private var isReorderMode: Bool = false
    @State private var isCollapsed: Bool = false
    @State private var showClearConfirm: Bool = false
    @State private var showDeleteGroupConfirm: Bool = false

    @FocusState private var isNewOptionFocused: Bool
    @FocusState private var isInlineOptionFocused: Bool
    @FocusState private var isGroupNameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerRow

            if isMultiGroup {
                compactGroupRuleStrip
            }

            if !isCollapsed || !isMultiGroup {
                quickAddBar

                optionsListSection
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 26)
        .confirmationDialog(
            "清空「\(group.name)」的全部可选项？",
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button("全部清空", role: .destructive) {
                Haptics.medium()
                cancelOptionEdit()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    store.clearAllOptions(in: group.id)
                }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(
            "删除分组「\(group.name)」？",
            isPresented: $showDeleteGroupConfirm,
            titleVisibility: .visible
        ) {
            Button("删除该分组", role: .destructive) {
                Haptics.medium()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    store.deleteGroup(groupID: group.id)
                }
            }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: - Header Row

    private var headerRow: some View {
        HStack(spacing: 8) {
            if isMultiGroup {
                Text("\(groupIndex + 1)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(Color.white)
                    .frame(width: 24, height: 24)
                    .background(theme.gradient, in: Circle())

                if isEditingGroupName {
                    TextField("分组名称", text: $editingGroupNameText)
                        .focused($isGroupNameFocused)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .submitLabel(.done)
                        .onSubmit {
                            commitGroupRename()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .innerGlassWell(cornerRadius: 12)

                    Button {
                        commitGroupRename()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 28, height: 28)
                            .background(theme.gradient, in: Circle())
                    }
                    .buttonStyle(TactileScaleButtonStyle())

                    Button {
                        cancelGroupRename()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Color.primary.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                } else {
                    Button {
                        beginGroupRename()
                    } label: {
                        HStack(spacing: 5) {
                            Text(group.name)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                            Image(systemName: "pencil")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)

                    Text("\(group.options.count) 项")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(theme.primary.opacity(0.13), in: Capsule())

                    Spacer(minLength: 4)

                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            isCollapsed.toggle()
                        }
                    } label: {
                        Image(systemName: isCollapsed ? "chevron.down" : "chevron.up")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 28)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(TactileScaleButtonStyle())

                    groupOverflowMenu
                }
            } else {
                Text("可选项")
                    .font(.system(size: 17, weight: .bold, design: .rounded))

                Text("\(group.options.count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(theme.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(theme.primary.opacity(0.13), in: Capsule())

                Spacer(minLength: 4)

                Button {
                    Haptics.light()
                    onRequestAddGroup()
                } label: {
                    Label("分组", systemImage: "rectangle.stack.badge.plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.primary.opacity(0.11), in: Capsule())
                }
                .buttonStyle(TactileScaleButtonStyle())

                Button {
                    Haptics.light()
                    onRequestBatchAdd(BatchAddOptionsSheet.Target(id: group.id, groupName: group.name))
                } label: {
                    Label("批量", systemImage: "text.badge.plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.primary.opacity(0.11), in: Capsule())
                }
                .buttonStyle(TactileScaleButtonStyle())

                if group.options.count > 1 {
                    Button {
                        Haptics.selection()
                        cancelOptionEdit()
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
                }

                if !group.options.isEmpty {
                    Button {
                        Haptics.light()
                        showClearConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 28)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                }
            }
        }
    }

    private var groupOverflowMenu: some View {
        Menu {
            Button {
                beginGroupRename()
            } label: {
                Label("重命名分组", systemImage: "pencil")
            }

            Button {
                onRequestBatchAdd(BatchAddOptionsSheet.Target(id: group.id, groupName: group.name))
            } label: {
                Label("批量添加选项", systemImage: "text.badge.plus")
            }

            if group.options.count > 1 {
                Button {
                    cancelOptionEdit()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        isCollapsed = false
                        isReorderMode.toggle()
                    }
                } label: {
                    Label(isReorderMode ? "完成排序" : "调整选项顺序", systemImage: "arrow.up.arrow.down")
                }
            }

            if groupIndex > 0 {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        store.moveGroup(groupID: group.id, direction: -1)
                    }
                } label: {
                    Label("上移分组", systemImage: "arrow.up")
                }
            }

            if groupIndex < totalGroups - 1 {
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        store.moveGroup(groupID: group.id, direction: 1)
                    }
                } label: {
                    Label("下移分组", systemImage: "arrow.down")
                }
            }

            if !group.options.isEmpty {
                Divider()
                Button(role: .destructive) {
                    showClearConfirm = true
                } label: {
                    Label("清空本组选项", systemImage: "eraser")
                }
            }

            if totalGroups > 1 {
                Divider()
                Button(role: .destructive) {
                    if group.options.isEmpty {
                        Haptics.medium()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            store.deleteGroup(groupID: group.id)
                        }
                    } else {
                        showDeleteGroupConfirm = true
                    }
                } label: {
                    Label("删除该分组", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 30, height: 28)
                .background(Color.primary.opacity(0.06), in: Capsule())
        }
    }

    // MARK: - Per-Group Compact Rules Strip (Multi-Group Mode)

    private var compactGroupRuleStrip: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Text("抽取")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 2) {
                    Button {
                        Haptics.selection()
                        store.decrementPickCount(in: group.id)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(group.clampedPickCount > 1 ? Color.primary : Color.secondary.opacity(0.4))
                            .frame(width: 30, height: 28)
                    }
                    .disabled(group.clampedPickCount <= 1)

                    Text("\(group.clampedPickCount)")
                        .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(theme.primary)
                        .frame(minWidth: 26)
                        .contentTransition(.numericText())

                    Button {
                        Haptics.selection()
                        store.incrementPickCount(in: group.id)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(group.clampedPickCount < group.effectiveMaxPickCount ? Color.primary : Color.secondary.opacity(0.4))
                            .frame(width: 30, height: 28)
                    }
                    .disabled(group.clampedPickCount >= group.effectiveMaxPickCount)
                }
                .padding(.horizontal, 2)
                .innerGlassWell(cornerRadius: 12)

                Text("项")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                    store.setAllowDuplicates(!group.allowDuplicates, in: group.id)
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: group.allowDuplicates ? "repeat" : "checkmark.circle")
                        .font(.system(size: 11, weight: .bold))
                    Text(group.allowDuplicates ? "可重复" : "不重复")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(group.allowDuplicates ? Color.white : Color.secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(
                        group.allowDuplicates
                            ? AnyShapeStyle(theme.gradient)
                            : AnyShapeStyle(Color.primary.opacity(0.06))
                    )
                )
            }
            .buttonStyle(TactileScaleButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .innerGlassWell(cornerRadius: 16)
    }

    // MARK: - Quick Add Bar

    private var quickAddBar: some View {
        HStack(spacing: 9) {
            TextField(
                isMultiGroup ? "向「\(group.name)」添加选项..." : "输入新选项名称，点击 + 或回车添加",
                text: $newOptionText
            )
            .focused($isNewOptionFocused)
            .font(.subheadline)
            .submitLabel(.done)
            .onSubmit {
                submitNewOption()
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .innerGlassWell(cornerRadius: 15)

            if isMultiGroup {
                Button {
                    Haptics.light()
                    onRequestBatchAdd(BatchAddOptionsSheet.Target(id: group.id, groupName: group.name))
                } label: {
                    Image(systemName: "text.badge.plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.primary)
                        .frame(width: 40, height: 40)
                        .background(theme.primary.opacity(0.11), in: Circle())
                }
                .buttonStyle(TactileScaleButtonStyle())
                .accessibilityLabel("批量添加")
            }

            Button {
                submitNewOption()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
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
                            : theme.primary.opacity(0.30),
                        radius: 7,
                        y: 3
                    )
            }
            .buttonStyle(TactileScaleButtonStyle())
            .disabled(newOptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("添加可选项")
        }
    }

    // MARK: - Options List

    @ViewBuilder
    private var optionsListSection: some View {
        if group.options.isEmpty {
            VStack(spacing: 7) {
                Image(systemName: "tray")
                    .font(.system(size: 23, weight: .light))
                    .foregroundStyle(.tertiary)
                Text(isMultiGroup ? "「\(group.name)」还没有可选项" : "还没有可选项")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Text("在上方输入自定义名称，或使用批量导入")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .innerGlassWell(cornerRadius: 16)
        } else {
            LazyVStack(spacing: 8) {
                ForEach(Array(group.options.enumerated()), id: \.element.id) { index, option in
                    optionRow(option: option, index: index)
                }
            }
        }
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
                    .focused($isInlineOptionFocused)
                    .font(.subheadline.weight(.medium))
                    .submitLabel(.done)
                    .onSubmit {
                        commitOptionEdit(for: option.id)
                    }

                Button {
                    commitOptionEdit(for: option.id)
                } label: {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 30, height: 30)
                        .background(theme.gradient, in: Circle())
                }
                .buttonStyle(TactileScaleButtonStyle())

                Button {
                    cancelOptionEdit()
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
                        beginOptionEdit(for: option)
                    }
                } label: {
                    HStack {
                        Text(option.name)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.primary)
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
                                store.moveOption(id: option.id, in: group.id, direction: -1)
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
                                store.moveOption(id: option.id, in: group.id, direction: 1)
                            }
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(index < group.options.count - 1 ? Color.primary : Color.secondary.opacity(0.4))
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .disabled(index >= group.options.count - 1)
                    }
                } else {
                    HStack(spacing: 6) {
                        Button {
                            beginOptionEdit(for: option)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.05), in: Circle())
                        }
                        .buttonStyle(TactileScaleButtonStyle())

                        Button {
                            Haptics.light()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                store.deleteOption(id: option.id, in: group.id)
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                                .background(Color.primary.opacity(0.05), in: Circle())
                        }
                        .buttonStyle(TactileScaleButtonStyle())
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

    // MARK: - Actions

    private func submitNewOption() {
        let trimmed = newOptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        Haptics.light()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            store.addOption(named: trimmed, to: group.id)
            newOptionText = ""
        }
    }

    private func beginOptionEdit(for option: RandomOption) {
        Haptics.selection()
        editingOptionID = option.id
        editingOptionText = option.name
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            isInlineOptionFocused = true
        }
    }

    private func commitOptionEdit(for optionID: UUID) {
        let trimmed = editingOptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            Haptics.light()
            store.renameOption(id: optionID, in: group.id, newName: trimmed)
        }
        cancelOptionEdit()
    }

    private func cancelOptionEdit() {
        editingOptionID = nil
        editingOptionText = ""
        isInlineOptionFocused = false
    }

    private func beginGroupRename() {
        Haptics.selection()
        isEditingGroupName = true
        editingGroupNameText = group.name
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            isGroupNameFocused = true
        }
    }

    private func commitGroupRename() {
        let trimmed = editingGroupNameText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            Haptics.light()
            store.renameGroup(groupID: group.id, newName: trimmed)
        }
        cancelGroupRename()
    }

    private func cancelGroupRename() {
        isEditingGroupName = false
        editingGroupNameText = ""
        isGroupNameFocused = false
    }
}
