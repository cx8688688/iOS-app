import Foundation

enum TemplateScene: String, CaseIterable, Identifiable {
    case gym
    case home

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .gym: return "健身房器械"
        case .home: return "居家 / 徒手"
        }
    }
}

struct BuiltinTemplateSpec: Identifiable {
    let id: String
    let scene: TemplateScene
    let focusTag: String
    let name: String
    let summary: String
    let builder: () -> WorkoutTemplate
}

enum TemplateLibrary {
    static let all: [BuiltinTemplateSpec] = [
        BuiltinTemplateSpec(
            id: "gym_push",
            scene: .gym,
            focusTag: "胸 · 肩 · 三头",
            name: "胸肩三头（推日）",
            summary: "卧推+上斜哑铃+飞鸟，含渐进热身组与递减组",
            builder: { buildGymPush() }
        ),
        BuiltinTemplateSpec(
            id: "gym_pull",
            scene: .gym,
            focusTag: "背 · 二头",
            name: "背部二头（拉日）",
            summary: "高位下拉+坐姿划船+哑铃弯举，强化背部厚度",
            builder: { buildGymPull() }
        ),
        BuiltinTemplateSpec(
            id: "gym_legs",
            scene: .gym,
            focusTag: "臀 · 腿 · 核心",
            name: "臀腿核心（腿日）",
            summary: "深蹲+罗马尼亚硬拉+倒蹬，含2组低重量热身",
            builder: { buildGymLegs() }
        ),
        BuiltinTemplateSpec(
            id: "gym_upper",
            scene: .gym,
            focusTag: "上肢综合",
            name: "上肢综合分化",
            summary: "适合每周4练上下肢分化，兼顾推拉平衡",
            builder: { buildGymUpper() }
        ),
        BuiltinTemplateSpec(
            id: "gym_shoulders_arms",
            scene: .gym,
            focusTag: "肩 · 手臂",
            name: "肩部与手臂精雕",
            summary: "推举+侧平举递减组+绳索下压，泵感拉满",
            builder: { buildGymShouldersArms() }
        ),
        BuiltinTemplateSpec(
            id: "home_bodyweight",
            scene: .home,
            focusTag: "无器械全身",
            name: "居家徒手全身",
            summary: "俯卧撑+徒手深蹲+平板支撑，零器械随时开练",
            builder: { buildHomeBodyweight() }
        ),
        BuiltinTemplateSpec(
            id: "home_dumbbell",
            scene: .home,
            focusTag: "居家哑铃",
            name: "居家哑铃全身",
            summary: "一对可调哑铃覆盖胸背腿肩，高效省时",
            builder: { buildHomeDumbbell() }
        ),
        BuiltinTemplateSpec(
            id: "home_core",
            scene: .home,
            focusTag: "核心 · 激活",
            name: "核心稳定与体态激活",
            summary: "卷腹+死虫式+臀桥，适合休息日或练后加练",
            builder: { buildHomeCore() }
        )
    ]

    static func templates(for scene: TemplateScene) -> [BuiltinTemplateSpec] {
        all.filter { $0.scene == scene }
    }

    private static func makeTemplate(
        name: String,
        notes: String,
        specs: [(String, Int, [(SetType, Double?, Int?)])]
    ) -> WorkoutTemplate {
        let template = WorkoutTemplate(name: name, notes: notes)
        template.exercises = specs.enumerated().map { exIdx, item in
            let ex = TemplateExercise(order: exIdx, name: item.0, defaultRestSeconds: item.1)
            ex.template = template
            ex.sets = item.2.enumerated().map { setIdx, s in
                let set = TemplateSet(order: setIdx, type: s.0, targetWeightKg: s.1, targetReps: s.2)
                set.exercise = ex
                return set
            }
            return ex
        }
        return template
    }

    private static func buildGymPush() -> WorkoutTemplate {
        makeTemplate(
            name: "胸肩三头（推日）",
            notes: "热身组充分激活肩袖与胸肌",
            specs: [
                ("杠铃平板卧推", 120, [(.warmup, 20, 15), (.warmup, 40, 8), (.working, 60, 8), (.working, 60, 8), (.working, 60, 8)]),
                ("上斜哑铃卧推", 90, [(.warmup, 15, 10), (.working, 22.5, 10), (.working, 22.5, 10), (.dropset, 17.5, 12)]),
                ("龙门架夹胸", 60, [(.working, 15, 12), (.working, 15, 12), (.failure, 12.5, 15)])
            ]
        )
    }

    private static func buildGymPull() -> WorkoutTemplate {
        makeTemplate(
            name: "背部二头（拉日）",
            notes: "下拉与划船注意沉肩后缩",
            specs: [
                ("高位下拉", 90, [(.warmup, 30, 12), (.working, 50, 10), (.working, 50, 10), (.working, 50, 10)]),
                ("坐姿绳索划船", 90, [(.warmup, 30, 12), (.working, 45, 10), (.working, 45, 10), (.dropset, 35, 12)]),
                ("哑铃交替弯举", 60, [(.working, 10, 12), (.working, 10, 12), (.failure, 10, 10)])
            ]
        )
    }

    private static func buildGymLegs() -> WorkoutTemplate {
        makeTemplate(
            name: "臀腿核心（腿日）",
            notes: "深蹲前先活动髋踝关节",
            specs: [
                ("杠铃颈后深蹲", 150, [(.warmup, 20, 12), (.warmup, 50, 8), (.working, 80, 6), (.working, 80, 6), (.working, 80, 6)]),
                ("罗马尼亚硬拉", 120, [(.warmup, 40, 10), (.working, 70, 8), (.working, 70, 8), (.working, 70, 8)]),
                ("腿举机倒蹬", 90, [(.working, 100, 12), (.working, 100, 12), (.dropset, 80, 15)])
            ]
        )
    }

    private static func buildGymUpper() -> WorkoutTemplate {
        makeTemplate(
            name: "上肢综合分化",
            notes: "推拉交替，控制组间节奏",
            specs: [
                ("上斜杠铃卧推", 120, [(.warmup, 20, 12), (.working, 50, 8), (.working, 50, 8), (.working, 50, 8)]),
                ("引体向上 / 辅助引体", 120, [(.warmup, nil, 6), (.working, nil, 8), (.working, nil, 8), (.working, nil, 8)]),
                ("坐姿哑铃推举", 90, [(.working, 15, 10), (.working, 15, 10), (.working, 15, 10)])
            ]
        )
    }

    private static func buildGymShouldersArms() -> WorkoutTemplate {
        makeTemplate(
            name: "肩部与手臂精雕",
            notes: "小肌群注重控制，避免借力",
            specs: [
                ("器械肩推", 90, [(.warmup, 20, 12), (.working, 35, 10), (.working, 35, 10), (.working, 35, 10)]),
                ("哑铃侧平举", 60, [(.working, 7.5, 15), (.working, 7.5, 15), (.dropset, 5, 15)]),
                ("绳索三头下压", 60, [(.working, 20, 12), (.working, 20, 12), (.failure, 20, 12)])
            ]
        )
    }

    private static func buildHomeBodyweight() -> WorkoutTemplate {
        makeTemplate(
            name: "居家徒手全身",
            notes: "零器械，注重离心控制",
            specs: [
                ("标准俯卧撑", 60, [(.warmup, nil, 10), (.working, nil, 15), (.working, nil, 15), (.failure, nil, 15)]),
                ("徒手深蹲", 60, [(.warmup, nil, 15), (.working, nil, 20), (.working, nil, 20), (.working, nil, 20)]),
                ("弓箭步蹲（每侧）", 60, [(.working, nil, 12), (.working, nil, 12), (.working, nil, 12)])
            ]
        )
    }

    private static func buildHomeDumbbell() -> WorkoutTemplate {
        makeTemplate(
            name: "居家哑铃全身",
            notes: "一对哑铃完成全身刺激",
            specs: [
                ("哑铃地板卧推", 75, [(.warmup, 10, 12), (.working, 15, 12), (.working, 15, 12), (.working, 15, 12)]),
                ("单臂哑铃划船", 75, [(.warmup, 10, 10), (.working, 17.5, 10), (.working, 17.5, 10), (.working, 17.5, 10)]),
                ("高脚杯深蹲", 90, [(.working, 15, 12), (.working, 15, 12), (.working, 15, 12)])
            ]
        )
    }

    private static func buildHomeCore() -> WorkoutTemplate {
        makeTemplate(
            name: "核心稳定与体态激活",
            notes: "保持核心收紧，不塌腰",
            specs: [
                ("卷腹", 45, [(.working, nil, 20), (.working, nil, 20), (.working, nil, 20)]),
                ("死虫式核心控制", 45, [(.working, nil, 12), (.working, nil, 12), (.working, nil, 12)]),
                ("仰卧臀桥", 45, [(.working, nil, 15), (.working, nil, 15), (.working, nil, 15)])
            ]
        )
    }
}
