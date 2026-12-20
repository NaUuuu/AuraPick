import SwiftUI

struct SchemeEditorSheet: View {
    enum Mode: Identifiable {
        case create
        case edit(RandomPreset)

        var id: String {
            switch self {
            case .create: return "create"
            case .edit(let preset): return preset.id.uuidString
            }
        }
    }

    @EnvironmentObject private var store: PresetStore
    @Environment(\.dismiss) private var dismiss

    let mode: Mode

    @State private var name: String = ""
    @State private var selectedIcon: String = "sparkles"
    @State private var selectedTheme: SchemeTheme = .azure
    @State private var setAsDefault: Bool = false
    @State private var initialOptionsText: String = ""
    @FocusState private var isNameFocused: Bool

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var parsedInitialOptions: [String] {
        let separators = CharacterSet(charactersIn: "\n\r,，、;；")
        return initialOptionsText
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientAuroraBackground(theme: selectedTheme)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        previewCard

                        nameSection

                        themeSection

                        iconSection

                        defaultToggleSection

                        if !isEditing {
                            initialOptionsSection
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(isEditing ? "编辑方案" : "新建随机方案")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "保存" : "创建") {
                        commit()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                if case .edit(let preset) = mode {
                    name = preset.name
                    selectedIcon = preset.icon
                    selectedTheme = preset.theme
                    setAsDefault = store.isDefault(preset)
                } else {
                    selectedTheme = SchemeTheme.allCases[store.presets.count % SchemeTheme.allCases.count]
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        isNameFocused = true
                    }
                }
            }
        }
        .adaptiveSheetRadius(32)
    }

    private var previewCard: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(selectedTheme.gradient)
                    .frame(width: 52, height: 52)
                    .shadow(color: selectedTheme.primary.opacity(0.35), radius: 10, x: 0, y: 4)
                Image(systemName: selectedIcon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "未命名方案" : name)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    if setAsDefault {
                        Label("默认", systemImage: "star.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.orange)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.orange.opacity(0.15), in: Capsule())
                    }
                }
                Text("\(selectedTheme.title)主题 · 支持分组随机")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 24, tint: selectedTheme.primary.opacity(0.06))
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("方案名称")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            TextField("例如：午餐选择、分组抽签、今日任务...", text: $name)
                .focused($isNameFocused)
                .font(.body)
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .innerGlassWell(cornerRadius: 16)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 24)
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("主题光晕")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 10)], spacing: 10) {
                ForEach(SchemeTheme.allCases) { theme in
                    let isSelected = selectedTheme == theme
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                            selectedTheme = theme
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(theme.gradient)
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle().stroke(Color.white.opacity(0.6), lineWidth: 1)
                                )
                            Text(theme.title)
                                .font(.footnote.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? theme.primary.opacity(0.18) : Color.primary.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(isSelected ? theme.primary : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 24)
    }

    private var iconSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("方案图标")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(PresetIconCatalog.allIcons.count) 款可选")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 4)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 9)], spacing: 9) {
                ForEach(PresetIconCatalog.allIcons, id: \.self) { symbol in
                    let isSelected = selectedIcon == symbol
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                            selectedIcon = symbol
                        }
                    } label: {
                        Image(systemName: symbol)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .frame(width: 44, height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(isSelected ? AnyShapeStyle(selectedTheme.gradient) : AnyShapeStyle(Color.primary.opacity(0.05)))
                            )
                            .shadow(color: isSelected ? selectedTheme.primary.opacity(0.30) : .clear, radius: 7, y: 3)
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 24)
    }

    private var defaultToggleSection: some View {
        Toggle(isOn: $setAsDefault) {
            VStack(alignment: .leading, spacing: 3) {
                Text("设为默认启动方案")
                    .font(.body.weight(.medium))
                Text("开启后每次打开 App 都会直接进入此方案")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .tint(selectedTheme.primary)
        .padding(16)
        .liquidGlassCard(cornerRadius: 24)
    }

    private var initialOptionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("初始可选项（可选）")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !parsedInitialOptions.isEmpty {
                    Text("识别到 \(parsedInitialOptions.count) 项")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selectedTheme.primary)
                }
            }
            .padding(.horizontal, 4)

            TextEditor(text: $initialOptionsText)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 96)
                .padding(10)
                .innerGlassWell(cornerRadius: 16)
                .overlay(alignment: .topLeading) {
                    if initialOptionsText.isEmpty {
                        Text("每行输入一个可选项，或用逗号分隔\n创建后也可以随时添加多个分组")
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 18)
                            .allowsHitTesting(false)
                    }
                }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 24)
    }

    private func commit() {
        Haptics.medium()
        switch mode {
        case .create:
            store.createPreset(
                name: name,
                icon: selectedIcon,
                theme: selectedTheme,
                initialOptions: parsedInitialOptions,
                setAsDefault: setAsDefault
            )
        case .edit(let preset):
            store.updatePresetMetadata(
                id: preset.id,
                name: name,
                icon: selectedIcon,
                theme: selectedTheme,
                setAsDefault: setAsDefault
            )
        }
        dismiss()
    }
}
