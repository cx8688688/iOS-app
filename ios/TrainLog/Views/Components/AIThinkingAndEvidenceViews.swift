import SwiftUI

enum AIThinkingScene {
    case mealCalorie
    case workoutPlan
    case workoutLog

    var phrases: [String] {
        switch self {
        case .mealCalorie:
            return [
                "正在检索中国食物成分表（CFCT）与 USDA 营养库…",
                "多模态语义解析：估算食材克重与烹调用油系数…",
                "测算宏量营养素配比与食物热效应（TEF）…",
                "结合今日 TDEE 与目标热量缺口校验饮食预算…"
            ]
        case .workoutPlan:
            return [
                "评估目标肌群渐进超负荷（Progressive Overload）曲线…",
                "编排 RAMP 渐进神经激活热身组与正式组梯度…",
                "匹配复合动作 90–120s 磷酸原系统恢复窗口…",
                "校验单周有效训练容量（Effective Volume）与恢复周期…"
            ]
        case .workoutLog:
            return [
                "语义切分训练动作与逐组重量/次数差异…",
                "识别热身组、正式组与递减/力竭组标记…",
                "校对有效训练容量口径与待确认缺失项…"
            ]
        }
    }
}

struct AIThinkingCard: View {
    let scene: AIThinkingScene

    @State private var phraseIndex = 0
    @State private var ringRotation: Double = 0
    @State private var pulseScale: CGFloat = 0.92

    private let timer = Timer.publish(every: 1.6, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(
                        AngularGradient(
                            colors: [
                                AppTheme.sunshineYellow,
                                AppTheme.primaryAccent,
                                AppTheme.workingBlue,
                                AppTheme.dropsetPurple,
                                AppTheme.sunshineYellow
                            ],
                            center: .center
                        ),
                        lineWidth: 3.5
                    )
                    .frame(width: 40, height: 40)
                    .rotationEffect(.degrees(ringRotation))

                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .scaleEffect(pulseScale)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("运动营养知识库推理中")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.workingBlue)

                Text(scene.phrases[phraseIndex % scene.phrases.count])
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .id(phraseIndex)
                    .transition(.opacity)
                    .lineLimit(2)

                HStack(spacing: 4) {
                    ForEach(0..<scene.phrases.count, id: \.self) { idx in
                        Capsule()
                            .fill(idx == phraseIndex % scene.phrases.count ? AppTheme.sunshineYellow : AppTheme.elevatedSurface)
                            .frame(width: idx == phraseIndex % scene.phrases.count ? 16 : 6, height: 4)
                    }
                }
                .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .glassCard(padding: 14)
        .onAppear {
            withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                ringRotation = 360
            }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulseScale = 1.12
            }
        }
        .onReceive(timer) { _ in
            withAnimation(.easeInOut(duration: 0.35)) {
                phraseIndex = (phraseIndex + 1) % scene.phrases.count
            }
        }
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
                                    Text("\(topic.references.count) 篇依据")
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
                                        Text("• \(ref.citation)")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(AppTheme.workingBlue)
                                        Text(ref.takeaway)
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassCard()
                        }

                        Text("以上循证文献仅用于运动与营养科普参考，不构成医疗诊断或治疗建议。")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                            .padding(.top, 4)
                    }
                    .padding()
                }
            }
            .navigationTitle("科学依据与知识库")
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
