import Foundation

enum EvidenceCategory: String, CaseIterable, Identifiable {
    case calorie = "热量计算"
    case weightLoss = "科学减肥"
    case training = "力量训练"
    case recovery = "恢复与热身"

    var id: String { rawValue }
}

struct EvidenceReference: Identifiable, Equatable {
    let id: String
    let citation: String
    let takeaway: String
}

struct ScienceEvidenceTopic: Identifiable, Equatable {
    let id: String
    let category: EvidenceCategory
    let title: String
    let subtitle: String
    let practicalRule: String
    let references: [EvidenceReference]
}

enum ScienceEvidenceLibrary {
    static let all: [ScienceEvidenceTopic] = [
        ScienceEvidenceTopic(
            id: "calorie_tdee",
            category: .calorie,
            title: "每日参考热量如何计算",
            subtitle: "静息消耗、日常活动与额外活动",
            practicalRule: "Vigor 以静息消耗乘日常活动系数为基准。苹果健康记录了活动消耗时，只补入超过已计入日常活动的部分。缺少活动数据时改用已完成训练估算。叠加目标调整后得到参考值。此处的去重方法与下限属于应用设定，不能代替个人营养评估。",
            references: [
                EvidenceReference(
                    id: "mifflin_1990",
                    citation: "Mifflin MD et al., American Journal of Clinical Nutrition (1990)",
                    takeaway: "该研究用成年人的体重、身高、年龄和性别估算静息能量消耗。实际消耗存在个体差异。"
                ),
                EvidenceReference(
                    id: "hall_2011",
                    citation: "Hall KD et al., The Lancet (2011) - Quantification of the effect of energy imbalance on bodyweight",
                    takeaway: "体重变化遵循动态能量平衡规律，结合实际活动消耗与体重趋势微调摄入比固定死板卡路里更可持续。"
                )
            ]
        ),
        ScienceEvidenceTopic(
            id: "weight_loss_deficit",
            category: .weightLoss,
            title: "科学减肥：温和热量缺口与保肌策略",
            subtitle: "参考目标的适用范围",
            practicalRule: "减重向导按体重差与周期粗估调整量，不保证达到目标体重。成人热量估算不适用于未成年人、孕期或哺乳期。需要个体化方案时请咨询专业人员。",
            references: [
                EvidenceReference(
                    id: "helms_2014",
                    citation: "Helms ER et al., Journal of the International Society of Sports Nutrition (2014)",
                    takeaway: "抗阻训练人群采用适度能量缺口与高蛋白摄入能显著减少减重期的肌肉流失。"
                ),
                EvidenceReference(
                    id: "acsm_2009",
                    citation: "Donnelly JE et al., ACSM Position Stand, Medicine & Science in Sports & Exercise (2009)",
                    takeaway: "美国运动医学会建议将规律运动与适度能量限制结合，作为长期安全减重与防止反弹的核心策略。"
                )
            ]
        ),
        ScienceEvidenceTopic(
            id: "training_split_frequency",
            category: .training,
            title: "分化训练 vs 全身训练与周频次",
            subtitle: "每周 2–6 练如何安排才能高效增肌塑形",
            practicalRule: "同等周总容量下，每个主要肌群每周刺激 2 次通常优于每周仅练 1 次；每周 2–3 练优先全身/推拉腿，每周 4 练以上适合上下肢或推拉腿分化。",
            references: [
                EvidenceReference(
                    id: "schoenfeld_2016_freq",
                    citation: "Schoenfeld BJ et al., Sports Medicine (2016) - Effects of Resistance Training Frequency on Measures of Muscle Hypertrophy",
                    takeaway: "荟萃分析表明，每周对同一肌群训练 2 次在肌肥大效果上显著优于每周 1 次。"
                ),
                EvidenceReference(
                    id: "schoenfeld_2016_rest",
                    citation: "Schoenfeld BJ et al., Journal of Strength and Conditioning Research (2016)",
                    takeaway: "多关节复合动作采用 90–180 秒较长组间休息，更有助于维持正式组重量与总有效容量。"
                )
            ]
        ),
        ScienceEvidenceTopic(
            id: "warmup_and_recovery",
            category: .recovery,
            title: "热身组为何单独标记且不计入正式容量",
            subtitle: "渐进激活、睡眠恢复与有效训练容量口径",
            practicalRule: "正式大重量前安排 1–2 组低重量热身组可提升神经募集效率并保护关节；但热身组机械张力低，统计正式训练容量与进步曲线时应自动剔除。睡眠不足 6 小时时应主动减载。",
            references: [
                EvidenceReference(
                    id: "mcgowan_2015",
                    citation: "McGowan CJ et al., Sports Medicine (2015) - Warm-Up Strategies for Sport and Exercise",
                    takeaway: "渐进式专项热身可提升肌肉温度、神经传导速度与后续正式组力量表现。"
                ),
                EvidenceReference(
                    id: "dattilo_2011",
                    citation: "Dattilo M et al., Medical Hypotheses (2011) - Sleep and muscle recovery",
                    takeaway: "睡眠不足会降低合成代谢环境并升高疲劳信号，影响抗阻训练后的肌纤维修复。"
                )
            ]
        )
    ]

    static func topics(for category: EvidenceCategory) -> [ScienceEvidenceTopic] {
        all.filter { $0.category == category }
    }
}
