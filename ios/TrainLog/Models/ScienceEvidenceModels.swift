import Foundation

enum EvidenceCategory: String, CaseIterable, Identifiable {
    case calorie = "热量计算"
    case weightLoss = "体重管理"
    case training = "力量训练"
    case recovery = "恢复与热身"

    var id: String { rawValue }
}

struct EvidenceReference: Identifiable, Equatable {
    let pubMedID: Int
    let citation: String
    let takeaway: String

    var id: Int { pubMedID }
    var url: URL? { URL(string: "https://pubmed.ncbi.nlm.nih.gov/\(pubMedID)/") }
}

struct ScienceEvidenceTopic: Identifiable, Equatable {
    let id: String
    let category: EvidenceCategory
    let title: String
    let practicalRule: String
    let references: [EvidenceReference]
}

enum ScienceEvidenceLibrary {
    static let all: [ScienceEvidenceTopic] = [
        ScienceEvidenceTopic(
            id: "calorie_tdee",
            category: .calorie,
            title: "每日参考热量怎么算",
            practicalRule: "Vigor 把静息消耗乘以日常活动系数作为基准。苹果健康有活动记录时，只补超过已计入日常活动的部分。无记录时采用已完成训练的估算。最后加上目标调整值。活动去重方法和计算下限属于应用设定，不能替代个人营养评估。",
            references: [
                EvidenceReference(
                    pubMedID: 2305711,
                    citation: "Mifflin 等 · Am J Clin Nutr · 1990",
                    takeaway: "研究用 498 名健康成年人的数据建立了静息能量消耗估算公式。估算值和个人实测值可能有差异。"
                ),
                EvidenceReference(
                    pubMedID: 21872751,
                    citation: "Hall 等 · Lancet · 2011",
                    takeaway: "研究用动态模型描述能量收支与体重变化的关系。固定的每日热量差无法精确预测某一天的体重。"
                )
            ]
        ),
        ScienceEvidenceTopic(
            id: "weight_loss_deficit",
            category: .weightLoss,
            title: "怎样理解减重目标",
            practicalRule: "减重向导按体重差与周期粗估热量调整量，不保证如期达到目标。成人热量估算不适用于未成年人、孕期或哺乳期。需要个体化方案时请咨询专业人员。",
            references: [
                EvidenceReference(
                    pubMedID: 40909191,
                    citation: "Binmahfoz 等 · BMJ Open Sport Exerc Med · 2025",
                    takeaway: "针对超重或肥胖成人的研究显示，在饮食干预中加入抗阻训练有助于减少去脂体重的流失。两组体重降幅没有显著差异。"
                ),
                EvidenceReference(
                    pubMedID: 39277776,
                    citation: "Jakicic 等 · Med Sci Sports Exerc · 2024",
                    takeaway: "美国运动医学会的共识指出，现有证据不足以认定某一种活动方式最有利于控制体重。可根据自身条件安排多种活动。"
                )
            ]
        ),
        ScienceEvidenceTopic(
            id: "training_split_frequency",
            category: .training,
            title: "一周怎么安排训练",
            practicalRule: "生成周计划前，先确定可训练的天数和每次可用时间。核对草稿时，比较每个肌群一周的正式组数，再按自己的安排调换训练日。",
            references: [
                EvidenceReference(
                    pubMedID: 30558493,
                    citation: "Schoenfeld 等 · J Sports Sci · 2019",
                    takeaway: "在周训练量相近的研究中，改变每周训练频次对肌肉增长的影响没有显著差异。"
                ),
                EvidenceReference(
                    pubMedID: 38595233,
                    citation: "Ramos-Campo 等 · J Strength Cond Res · 2024",
                    takeaway: "训练量相同时，分化训练与全身训练在力量和肌肉增长上的差异不显著。可以按日程和偏好选择。"
                )
            ]
        ),
        ScienceEvidenceTopic(
            id: "warmup_and_recovery",
            category: .recovery,
            title: "热身组和恢复估算怎么看",
            practicalRule: "Vigor 单独统计热身组，方便比较正式容量。肌群恢复百分比按上次训练的间隔估算。今日状态分数使用睡眠时长和本周训练次数，两项指标都不能判断运动是否安全。",
            references: [
                EvidenceReference(
                    pubMedID: 26400696,
                    citation: "McGowan 等 · Sports Med · 2015",
                    takeaway: "这篇综述讨论了不同热身方式对肌肉温度、代谢和运动表现的影响。热身方式需结合运动项目选择。"
                ),
                EvidenceReference(
                    pubMedID: 35708888,
                    citation: "Craven 等 · Sports Med · 2022",
                    takeaway: "短期睡眠不足可能影响运动表现。研究中的平均效应无法决定个人当天应使用的训练重量。"
                )
            ]
        )
    ]

    static func topics(for category: EvidenceCategory) -> [ScienceEvidenceTopic] {
        all.filter { $0.category == category }
    }
}
