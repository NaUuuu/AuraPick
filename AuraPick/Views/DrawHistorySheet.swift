import SwiftUI
import UIKit

struct DrawHistorySheet: View {
    @EnvironmentObject private var store: PresetStore
    @Environment(\.dismiss) private var dismiss
    @State private var showClearConfirm = false

    private var preset: RandomPreset {
        store.activePreset
    }

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "MM月dd日 HH:mm:ss"
        return df
    }()

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientAuroraBackground(theme: preset.theme)

                if preset.history.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 42, weight: .light))
                            .foregroundStyle(preset.theme.primary.opacity(0.75))
                        Text("暂无随机记录")
                            .font(.headline)
                        Text("方案「\(preset.name)」的每次抽取结果都会自动保存在这里")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(preset.history.enumerated()), id: \.element.id) { index, record in
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        if index == 0 {
                                            Text("最近一次")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(Color.white)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(preset.theme.gradient, in: Capsule())
                                        }
                                        Text(Self.dateFormatter.string(from: record.timestamp))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)

                                        Spacer()

                                        Text(recordBadgeText(for: record))
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.secondary)

                                        Button {
                                            UIPasteboard.general.string = record.formattedSummary
                                            Haptics.light()
                                            store.showToast("已复制该条结果")
                                        } label: {
                                            Image(systemName: "doc.on.doc")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(preset.theme.primary)
                                                .padding(6)
                                                .background(preset.theme.primary.opacity(0.12), in: Circle())
                                        }
                                        .buttonStyle(TactileScaleButtonStyle())
                                    }

                                    if record.isMultiGroup {
                                        VStack(alignment: .leading, spacing: 6) {
                                            ForEach(record.groupResults) { groupRes in
                                                HStack(alignment: .top, spacing: 8) {
                                                    Text(groupRes.groupName)
                                                        .font(.caption.weight(.semibold))
                                                        .foregroundStyle(preset.theme.primary)
                                                        .padding(.horizontal, 8)
                                                        .padding(.vertical, 3)
                                                        .background(preset.theme.primary.opacity(0.12), in: Capsule())

                                                    Text(groupRes.items.map(\.name).joined(separator: "、"))
                                                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                                                        .foregroundStyle(Color.primary)
                                                        .fixedSize(horizontal: false, vertical: true)
                                                }
                                            }
                                        }
                                    } else {
                                        Text(record.formattedSummary)
                                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                                            .foregroundStyle(Color.primary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .padding(16)
                                .liquidGlassCard(cornerRadius: 22)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 28)
                    }
                }
            }
            .navigationTitle("抽取记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !preset.history.isEmpty {
                        Button("清空", role: .destructive) {
                            showClearConfirm = true
                        }
                        .foregroundStyle(Color.red)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .confirmationDialog("确定清空「\(preset.name)」的抽取记录吗？", isPresented: $showClearConfirm, titleVisibility: .visible) {
                Button("清空历史记录", role: .destructive) {
                    Haptics.medium()
                    store.clearHistoryForActivePreset()
                }
                Button("取消", role: .cancel) {}
            }
        }
        .adaptiveSheetRadius(32)
    }

    private func recordBadgeText(for record: DrawResult) -> String {
        if record.isMultiGroup {
            return "\(record.groupResults.count) 组 · 共 \(record.totalCount) 项"
        }
        if let single = record.groupResults.first {
            return "抽 \(single.items.count) 项 · \(single.allowDuplicates ? "可重复" : "不重复")"
        }
        return "共 \(record.totalCount) 项"
    }
}
