import SwiftUI

enum AIThinkingScene {
    case mealCalorie
    case workoutPlan
    case workoutLog

    var hint: String {
        switch self {
        case .mealCalorie: return "估算结果需要你核对食物、份量和热量。"
        case .workoutPlan: return "生成后可逐组检查，确认后才会写入计划。"
        case .workoutLog: return "请核对每组重量和次数，缺失的数据可以留空。"
        }
    }
}

struct AIThinkingCard: View {
    let scene: AIThinkingScene

    var body: some View {
        HStack(spacing: 14) {
            ProgressView()
            VStack(alignment: .leading, spacing: 5) {
                Text("等待 AI 服务商返回结果").font(.subheadline.bold())
                Text(scene.hint).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .glassCard(padding: 14)
    }
}

struct ScienceEvidenceSheet: View {
    @Environment(\.dismiss) private var dismiss
    let initialTopic: ScienceEvidenceTopic?

    @State private var selectedCategory: EvidenceCategory?

    init(initialTopic: ScienceEvidenceTopic? = nil) {
        self.initialTopic = initialTopic
        self._selectedCategory = State(initialValue: initialTopic?.category)
    }

    private var displayedTopics: [ScienceEvidenceTopic] {
        if let cat = selectedCategory {
            return ScienceEvidenceLibrary.topics(for: cat)
        }
        return ScienceEvidenceLibrary.all
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background

                ScrollView {
                    VStack(spacing: 14) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                categoryPill(title: "全部", isSelected: selectedCategory == nil) {
                                    selectedCategory = nil
                                }
                                ForEach(EvidenceCategory.allCases) { cat in
                                    categoryPill(title: cat.rawValue, isSelected: selectedCategory == cat) {
                                        selectedCategory = cat
                                    }
                                }
                            }
                        }

                        ForEach(displayedTopics) { topic in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(topic.category.rawValue)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(AppTheme.sunshineYellow.opacity(0.45))
                                        .clipShape(Capsule())
                                    Spacer()
                                    Text("\(topic.references.count) 篇参考文献")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                }

                                Text(topic.title)
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)

                                Text(topic.practicalRule)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textSecondary)

                                Divider().overlay(AppTheme.cardBorder)

                                ForEach(topic.references) { ref in
                                    VStack(alignment: .leading, spacing: 3) {
                                        if let url = ref.url {
                                            Link(destination: url) {
                                                Label(ref.citation, systemImage: "arrow.up.right.square")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(AppTheme.workingBlue)
                                                    .frame(minHeight: 44)
                                            }
                                            .accessibilityHint("在 PubMed 查看文献摘要")
                                        } else {
                                            Text(ref.citation).font(.caption.bold())
                                        }
                                        Text(ref.takeaway)
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassCard()
                        }

                        Text("点文献标题可前往 PubMed 查看摘要。以上内容供理解训练和饮食记录使用，不能用于诊断或治疗。")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                            .padding(.top, 4)
                    }
                    .padding()
                }
            }
            .navigationTitle("计算方法与参考文献")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AppTheme.textPrimary)
                }
            }
        }
    }

    private func categoryPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? AppTheme.sunshineYellow : Color.white)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }
}
