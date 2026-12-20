import SwiftUI

struct BatchAddOptionsSheet: View {
    struct Target: Identifiable {
        let id: UUID
        let groupName: String
    }

    @EnvironmentObject private var store: PresetStore
    @Environment(\.dismiss) private var dismiss

    let target: Target

    @State private var rawText: String = ""
    @FocusState private var isEditorFocused: Bool

    private var previewItems: [String] {
        let separators = CharacterSet(charactersIn: "\n\r,，、;；")
        return rawText
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientAuroraBackground(theme: store.activePreset.theme)

                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("添加到「\(target.groupName)」", systemImage: "text.badge.plus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Text("已识别 \(previewItems.count) 项")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(store.activePreset.theme.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(store.activePreset.theme.primary.opacity(0.12), in: Capsule())
                        }

                        TextEditor(text: $rawText)
                            .focused($isEditorFocused)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 190)
                            .padding(10)
                            .innerGlassWell(cornerRadius: 18)
                            .overlay(alignment: .topLeading) {
                                if rawText.isEmpty {
                                    Text("支持换行、逗号、顿号或分号分隔，例如：\n选项一\n选项二\n选项三")
                                        .font(.callout)
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 18)
                                        .allowsHitTesting(false)
                                }
                            }
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 26)

                    if !previewItems.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(previewItems.prefix(20).enumerated()), id: \.offset) { _, item in
                                    Text(item)
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .liquidGlassCapsule(tint: store.activePreset.theme.primary.opacity(0.08), interactive: false)
                                }
                                if previewItems.count > 20 {
                                    Text("+\(previewItems.count - 20)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 10)
                                }
                            }
                            .padding(.horizontal, 4)
                        }
                    }

                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            .navigationTitle("批量添加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加 \(previewItems.count > 0 ? "(\(previewItems.count))" : "")") {
                        let added = store.addOptionsBatch(from: rawText, to: target.id)
                        if added > 0 {
                            Haptics.success()
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(previewItems.isEmpty)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    isEditorFocused = true
                }
            }
        }
        .adaptiveSheetRadius(32)
    }
}
