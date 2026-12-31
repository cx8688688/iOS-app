import SwiftUI

@main
struct LightDayApp: App {
    @StateObject private var model = LightDayModel()
    @Environment(\.scenePhase) private var phase
    static var isUITest: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-LightDayUITests")
        #else
        return false
        #endif
    }

    static let preferences: UserDefaults = {
        if isUITest, let temporary = UserDefaults(suiteName: "com.chenghao.lightday.uitests") {
            temporary.removePersistentDomain(forName: "com.chenghao.lightday.uitests")
            return temporary
        }
        return .standard
    }()

    var body: some Scene {
        WindowGroup {
            Group {
                if let problem = model.loadError {
                    ContentUnavailableView {
                        Label("暂时无法读取日记", systemImage: "lock.doc")
                    } description: {
                        Text(problem)
                    } actions: {
                        Button("重新读取") { model.load() }
                    }
                } else if model.fileReady {
                    RootView()
                        .disabled(model.isSaving)
                } else {
                    ZStack { Daylight(); ProgressView("读取日记…") }
                }
            }
            .environmentObject(model)
            .defaultAppStorage(Self.preferences)
            .environment(\.locale, Locale(identifier: "zh_Hans_CN"))
            .environment(\.calendar, Day.calendar)
            .onChange(of: phase) { _, next in
                if next == .active { model.updateDay() }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                model.updateDay()
            }
        }
    }
}

enum SectionTab: String, CaseIterable, Identifiable {
    case today = "今天"
    case journal = "饮食"
    case trends = "趋势"
    case plan = "计划"
    var id: Self { self }
    var icon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .journal: return "fork.knife"
        case .trends: return "chart.xyaxis.line"
        case .plan: return "flag.fill"
        }
    }
}

enum Editor: Identifiable {
    case meal(Meal, ai: Bool)
    case weight(Day)
    case water(Day)
    case mood(Day)
    case bodyCheck(Day)
    case plan
    case menu
    case day
    case settings
    case energy

    var id: String {
        switch self {
        case .meal(let meal, _): return meal.id.uuidString
        case .weight(let day): return "weight" + day.iso
        case .water(let day): return "water" + day.iso
        case .mood(let day): return "mood" + day.iso
        case .bodyCheck(let day): return "body" + day.iso
        case .plan: return "plan"
        case .menu: return "menu"
        case .day: return "day"
        case .settings: return "settings"
        case .energy: return "energy"
        }
    }
}

@MainActor
final class LightDayModel: ObservableObject {
    @Published private(set) var diary = Diary()
    @Published private(set) var today = Day()
    @Published var day = Day()
    @Published var editor: Editor?
    @Published var tab = SectionTab.today
    @Published var loadError: String?
    @Published var actionError: String?
    @Published private(set) var fileReady = false
    @Published private(set) var isSaving = false
    @Published var refreshToken = UUID()
    private var file = DiaryFile(url: nil)

    init() { load() }

    func load() {
        loadError = nil
        Task { await readDiary() }
    }

    private func readDiary() async {
        do {
            if LightDayApp.isUITest {
                file = DiaryFile(url: nil)
                diary = Diary()
                fileReady = true
                loadError = nil
                return
            }
            let directory = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
            )
            let stored = DiaryFile(url: directory.appendingPathComponent("LightDay-v1.json"))
            diary = try await stored.loadInBackground()
            file = stored
            fileReady = true
            loadError = nil
        } catch {
            fileReady = false
            let note = (error as? InputError)?.message ?? "请解锁设备并检查存储空间后重试。"
            loadError = "\(note) 原文件保持不变。"
        }
    }

    func save(report: Binding<String?>? = nil, edit: (inout Diary) -> Void, onSaved: @escaping () -> Void = {}) {
        guard !isSaving else { return }
        guard fileReady else { actionError = "请先重新读取日记。"; return }
        var next = diary
        edit(&next)
        isSaving = true
        Task { [next] in
            defer { isSaving = false }
            do {
                diary = try await file.saveInBackground(next)
                onSaved()
            } catch {
                let message = (error as? InputError)?.message ?? "保存失败，原记录未变。请检查可用空间和设备解锁状态后重试。"
                if let report { report.wrappedValue = message }
                else { actionError = message }
            }
        }
    }

    func updateDay() {
        let current = Day()
        if day == today || day > current { day = current }
        today = current
        refreshToken = UUID()
    }

    func openMeal(type: MealType? = nil, ai: Bool = false) {
        let selected = tab == .today || tab == .journal ? day : today
        let resolved = type ?? diary.nextMealType(on: selected)
        editor = .meal(.new(day: selected, type: resolved), ai: ai)
    }

    func quickDrink(_ ml: Int = 250, on day: Day) {
        save(edit: { $0.log(Drink(day: day, ml: ml)) })
    }

    func toggle(_ habit: Habit, day: Day) {
        let next = !diary.checks.contains(HabitCheck(day: day, habit: habit))
        save(edit: { $0.setChecked(next, habit: habit, on: day) })
    }
}
