import SwiftUI
import UIKit

enum AIThinkingScene {
    case mealCalorie
    case workoutPlan
    case workoutLog

    var phrases: [String] {
        switch self {
        case .mealCalorie:
            return [
                "正在检索中国食物成分表（CFCT）与 USDA 营养库…",
                "多模态解析菜品形态、克重与烹调用油系数…",
                "测算蛋白质、碳水化合物与脂肪配比…",
                "结合今日热量预算生成本餐估算报告…"
            ]
        case .workoutPlan:
            return [
                "评估目标肌群渐进超负荷（Progressive Overload）梯度…",
                "编排 RAMP 神经激活热身组与正式组负荷…",
                "匹配复合动作 90–120s 磷酸原系统恢复窗口…",
                "校验单周有效训练容量与恢复周期…"
            ]
        case .workoutLog:
            return [
                "语义切分动作条目与逐组重量/次数差异…",
                "识别热身组、正式组与递减/力竭标记…",
                "核算正式训练容量与待确认项…"
            ]
        }
    }
}

struct AIThinkingCard: View {
    let scene: AIThinkingScene

    @State private var phraseIndex = 0
    @State private var ringRotation: Double = 0
    @State private var pulseScale: CGFloat = 0.92

    private let timer = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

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

struct MealScanningCard: View {
    let imageData: Data?

    @State private var phraseIndex = 0
    @State private var scanProgress: CGFloat = 0
    @State private var ringRotation: Double = 0

    private let timer = Timer.publish(every: 1.45, on: .main, in: .common).autoconnect()

    private let badges = ["CFCT 成分库", "USDA 热量库", "宏量营养解析", "TEF 热效应"]
    private let phrases = [
        "正在检索中国食物成分表（CFCT）与 USDA 热量库…",
        "多模态视觉解析菜品形态、估算克重与烹调用油…",
        "计算蛋白质、碳水化合物与脂肪配比…",
        "生成本餐总热量与营养构成报告…"
    ]

    var body: some View {
        VStack(spacing: 14) {
            if let imageData, let uiImage = UIImage(data: imageData) {
                GeometryReader { geo in
                    ZStack {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                            .overlay(Color.black.opacity(0.16))

                        LinearGradient(
                            colors: [
                                AppTheme.sunshineYellow.opacity(0),
                                AppTheme.sunshineYellow.opacity(0.85),
                                AppTheme.neonLime,
                                AppTheme.sunshineYellow.opacity(0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 26)
                        .offset(y: (scanProgress - 0.5) * (geo.size.height - 26))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .frame(height: 168)
            }

            HStack(spacing: 12) {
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
                        .frame(width: 38, height: 38)
                        .rotationEffect(.degrees(ringRotation))

                    Image(systemName: "sparkles")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("智能营养知识库分析中")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.workingBlue)

                    Text(phrases[phraseIndex % phrases.count])
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .id(phraseIndex)
                        .transition(.opacity)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(badges.enumerated()), id: \.offset) { idx, tag in
                        let active = idx == phraseIndex % badges.count
                        Text(tag)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(active ? AppTheme.textPrimary : AppTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(active ? AppTheme.sunshineYellow.opacity(0.65) : AppTheme.elevatedSurface)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .glassCard(padding: 16)
        .onAppear {
            withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                ringRotation = 360
            }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                scanProgress = 1.0
            }
        }
        .onReceive(timer) { _ in
            withAnimation(.easeInOut(duration: 0.35)) {
                phraseIndex = (phraseIndex + 1) % phrases.count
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
