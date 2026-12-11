import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct DietView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var healthKit: HealthKitService
    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var allMeals: [MealEntry]
    @Query(
        filter: #Predicate<WorkoutSession> { $0.statusRaw == "completed" },
        sort: \WorkoutSession.startedAt,
        order: .reverse
    ) private var completedSessions: [WorkoutSession]

    @State private var selectedDate = Date()
    @State private var profile = BodyProfile.load()
    @State private var showBodyProfile = false
    @State private var showAISettings = false
    @State private var showAIMealSheet = false
    @State private var showManualMealSheet = false
    @State private var showEvidenceSheet = false
    @State private var mealToDelete: MealEntry?

    private var dayMeals: [MealEntry] {
        allMeals.filter { Calendar.current.isDate($0.loggedAt, inSameDayAs: selectedDate) }
    }

    private var daySessions: [WorkoutSession] {
        completedSessions.filter { Calendar.current.isDate($0.startedAt, inSameDayAs: selectedDate) }
    }

    private var effectiveBurnInfo: (kcal: Double, sourceLabel: String) {
        let estimated = NutritionCalculator.estimateWorkoutBurnKcal(sessions: daySessions, bodyWeightKg: profile.weightKg)
        let hkBurn = Calendar.current.isDateInToday(selectedDate) ? healthKit.todayActiveBurnKcal : nil
        return HealthKitService.effectiveWorkoutBurnKcal(
            healthKitActiveBurn: hkBurn,
            estimatedSessionBurn: estimated
        )
    }

    private var budget: DailyCalorieBudget {
        let consumed = dayMeals.reduce(0) { $0 + $1.totalKcal }
        return NutritionCalculator.calculateDailyBudget(
            profile: profile,
            todayWorkoutBurnKcal: effectiveBurnInfo.kcal,
            todayConsumedKcal: consumed
        )
    }

    private var progressRatio: Double {
        guard budget.recommendedMaxKcal > 0 else { return 0 }
        return min(1.0, budget.consumedKcal / budget.recommendedMaxKcal)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        dateSelectorRow
                        calorieBudgetCard
                        actionButtonsRow
                        mealsListSection
                    }
                    .padding()
                }
            }
            .navigationTitle("饮食热量")
            .task {
                if healthKit.isAuthorized {
                    await healthKit.refreshActiveBurn(for: selectedDate)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        if healthKit.isAvailable {
                            Button {
                                Task { await healthKit.requestAuthorization() }
                            } label: {
                                Image(systemName: healthKit.isAuthorized ? "heart.fill" : "heart")
                                    .foregroundStyle(healthKit.isAuthorized ? AppTheme.failureRed : AppTheme.textSecondary)
                            }
                            .accessibilityLabel(healthKit.isAuthorized ? "已连接苹果健康" : "连接苹果健康")
                        }

                        Button {
                            showBodyProfile = true
                        } label: {
                            Image(systemName: "person.crop.circle")
                                .foregroundStyle(AppTheme.workingBlue)
                        }
                        .accessibilityLabel("身体档案与目标")

                        Button {
                            showAISettings = true
                        } label: {
                            Image(systemName: "sparkles")
                                .foregroundStyle(AppTheme.primaryAccent)
                        }
                        .accessibilityLabel("AI 引擎设置")
                    }
                }
            }
            .sheet(isPresented: $showBodyProfile) {
                BodyProfileSheet(profile: $profile)
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
            .sheet(isPresented: $showAIMealSheet) {
                AIMealEstimatorSheet(targetDate: selectedDate)
            }
            .sheet(isPresented: $showManualMealSheet) {
                ManualMealSheet(targetDate: selectedDate)
            }
            .sheet(isPresented: $showEvidenceSheet) {
                ScienceEvidenceSheet(initialTopic: ScienceEvidenceLibrary.all.first)
            }
            .alert("确认删除这餐记录？", isPresented: Binding(
                get: { mealToDelete != nil },
                set: { if !$0 { mealToDelete = nil } }
            )) {
                Button("删除", role: .destructive) {
                    if let target = mealToDelete {
                        modelContext.delete(target)
                        try? modelContext.save()
                    }
                    mealToDelete = nil
                }
                Button("取消", role: .cancel) {
                    mealToDelete = nil
                }
            }
        }
    }

    private var dateSelectorRow: some View {
        HStack {
            Button {
                if let prev = Calendar.current.date(byAdding: .day, value: -1, to: selectedDate) {
                    selectedDate = prev
                }
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(8)
            }

            Spacer()

            Text(Calendar.current.isDateInToday(selectedDate)
                 ? "今天 · \(selectedDate.formatted(date: .abbreviated, time: .omitted))"
                 : selectedDate.formatted(date: .abbreviated, time: .omitted))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Button {
                if let next = Calendar.current.date(byAdding: .day, value: 1, to: selectedDate) {
                    selectedDate = next
                }
            } label: {
                Image(systemName: "chevron.right")
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(8)
            }
        }
        .glassCard(padding: 8)
    }

    private var calorieBudgetCard: some View {
        VStack(spacing: 14) {
            Picker("目标模式", selection: Binding(
                get: { profile.dietGoal },
                set: { newGoal in
                    profile.dietGoal = newGoal
                    profile.customDeltaKcal = nil
                    profile.save()
                }
            )) {
                ForEach(DietGoalMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            VStack(spacing: 4) {
                Text(budget.isOverBudget ? "今日已超出上限" : "今日还可摄入")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                Text("\(Int(abs(budget.remainingKcal))) kcal")
                    .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(budget.isOverBudget ? AppTheme.failureRed : AppTheme.primaryAccent)
            }

            ProgressView(value: progressRatio)
                .tint(budget.isOverBudget ? AppTheme.failureRed : AppTheme.primaryAccent)

            HStack(spacing: 0) {
                budgetMetric("今日上限", "\(Int(budget.recommendedMaxKcal))", AppTheme.textPrimary)
                Divider().frame(height: 26).overlay(AppTheme.cardBorder)
                budgetMetric("已摄入", "\(Int(budget.consumedKcal))", AppTheme.workingBlue)
                Divider().frame(height: 26).overlay(AppTheme.cardBorder)
                budgetMetric("运动加成(\(effectiveBurnInfo.sourceLabel))", "+\(Int(budget.workoutBonusKcal))", AppTheme.warmupAmber)
            }

            Button {
                showBodyProfile = true
            } label: {
                HStack(spacing: 4) {
                    Text("按 \(Int(profile.heightCm))cm / \(String(format: "%.1f", profile.weightKg))kg · \(profile.dietGoal.displayName)(\(budget.goalDeltaKcal > 0 ? "+\(budget.goalDeltaKcal)" : "\(budget.goalDeltaKcal)")) 计算")
                    Image(systemName: "chevron.right")
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(AppTheme.textTertiary)
            }
            .buttonStyle(.plain)

            Button {
                showEvidenceSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "book.closed.fill")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.workingBlue)
                    Text("热量与减肥测算依据：Mifflin-St Jeor & ACSM 指南")
                    Spacer()
                    Text("2 篇依据")
                    Image(systemName: "chevron.right")
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 4)
            }
            .buttonStyle(.plain)
        }
        .glassCard()
    }

    private func budgetMetric(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    private var actionButtonsRow: some View {
        HStack(spacing: 12) {
            Button {
                showAIMealSheet = true
            } label: {
                Label("AI 识热量", systemImage: "sparkles")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(AppTheme.primaryAccent)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                showManualMealSheet = true
            } label: {
                Label("手动记一餐", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(AppTheme.elevatedSurface)
                    .foregroundStyle(AppTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private var mealsListSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("当日饮食记录")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            if dayMeals.isEmpty {
                VStack(spacing: 8) {
                    Text("今天还没有饮食记录")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text("可用 AI 拍照/文字快速估算热量，或手动录入。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .glassCard()
            } else {
                ForEach(dayMeals) { meal in
                    mealCard(meal)
                }
            }
        }
    }

    private func mealCard(_ meal: MealEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(meal.mealType.displayName)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.workingBlue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.workingBlue.opacity(0.15))
                    .clipShape(Capsule())

                Text(meal.loggedAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)

                Spacer()

                Text("\(Int(meal.totalKcal)) kcal")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(AppTheme.primaryAccent)

                Button(role: .destructive) {
                    mealToDelete = meal
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .buttonStyle(.plain)
            }

            ForEach(meal.sortedItems) { item in
                HStack {
                    Text(item.portion.isEmpty ? item.name : "\(item.name)（\(item.portion)）")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text("\(Int(item.kcal)) kcal")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if meal.proteinG > 0 || meal.carbsG > 0 || meal.fatG > 0 {
                Text("参考：蛋白 \(Int(meal.proteinG))g · 碳水 \(Int(meal.carbsG))g · 脂肪 \(Int(meal.fatG))g")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .glassCard()
    }
}

private struct AIMealEstimatorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var aiConfig: AIConfigurationStore
    @EnvironmentObject private var healthKit: HealthKitService

    let targetDate: Date

    @State private var descriptionText = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImageData: Data?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var draft: MealDraft?
    @State private var showAISettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("描述这顿吃了什么，或选择食物照片")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)

                            TextEditor(text: $descriptionText)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 86)
                                .padding(8)
                                .background(AppTheme.elevatedSurface)
                                .foregroundStyle(AppTheme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            HStack(spacing: 10) {
                                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                    Label(selectedImageData == nil ? "选食物照片（需视觉模型）" : "已选照片（点击更换）", systemImage: "photo")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.workingBlue)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(AppTheme.workingBlue.opacity(0.14))
                                        .clipShape(Capsule())
                                }

                                if selectedImageData != nil {
                                    Button("移除照片") {
                                        selectedImageData = nil
                                        selectedPhotoItem = nil
                                    }
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.failureRed)
                                }
                            }

                            Button {
                                Task { await estimate() }
                            } label: {
                                HStack {
                                    if isLoading { ProgressView().tint(.black) }
                                    else { Image(systemName: "sparkles") }
                                    Text(isLoading ? "正在估算热量..." : "AI 识别热量")
                                }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(AppTheme.primaryAccent)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .disabled(isLoading || (descriptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedImageData == nil))
                            .buttonStyle(.plain)
                        }
                        .glassCard()

                        if isLoading {
                            AIThinkingCard(scene: .mealCalorie)
                        }

                        if let errorMessage {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(AppTheme.failureRed)
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                            }
                            .glassCard()
                        }

                        if let currentDraft = draft {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("估算结果（可微调）")
                                        .font(.headline)
                                        .foregroundStyle(AppTheme.primaryAccent)
                                    Spacer()
                                    Text("共 \(Int(currentDraft.totalKcal)) kcal")
                                        .font(.headline.monospacedDigit())
                                        .foregroundStyle(AppTheme.primaryAccent)
                                }

                                Picker("餐次", selection: Binding(
                                    get: { draft?.mealType ?? .lunch },
                                    set: { draft?.mealType = $0 }
                                )) {
                                    ForEach(MealType.allCases) { type in
                                        Text(type.displayName).tag(type)
                                    }
                                }
                                .pickerStyle(.segmented)

                                if !currentDraft.uncertainties.isEmpty {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ForEach(currentDraft.uncertainties, id: \.self) { note in
                                            Text("• \(note)")
                                                .font(.caption)
                                                .foregroundStyle(AppTheme.warmupAmber)
                                        }
                                    }
                                }

                                ForEach(Array(currentDraft.items.enumerated()), id: \.element.id) { idx, item in
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(AppTheme.textPrimary)
                                            if !item.portion.isEmpty {
                                                Text(item.portion)
                                                    .font(.caption2)
                                                    .foregroundStyle(AppTheme.textSecondary)
                                            }
                                        }
                                        Spacer()
                                        TextField("kcal", value: Binding(
                                            get: { draft?.items[idx].kcal ?? 0 },
                                            set: { draft?.items[idx].kcal = max(0, $0) }
                                        ), format: .number)
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .font(.subheadline.weight(.bold).monospacedDigit())
                                        .frame(width: 72)
                                        .padding(6)
                                        .background(AppTheme.elevatedSurface)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        Text("kcal")
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                }

                                Button {
                                    saveMeal()
                                } label: {
                                    Text("确认保存这餐热量")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(AppTheme.primaryAccent)
                                        .foregroundStyle(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .glassCard()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("AI 识别热量")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAISettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(AppTheme.workingBlue)
                    }
                }
            }
            .sheet(isPresented: $showAISettings) {
                AISettingsSheet()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    guard let newItem,
                          let rawData = try? await newItem.loadTransferable(type: Data.self),
                          let uiImage = UIImage(data: rawData),
                          let jpeg = uiImage.jpegData(compressionQuality: 0.65) else {
                        return
                    }
                    await MainActor.run {
                        selectedImageData = jpeg
                    }
                }
            }
        }
    }

    @MainActor
    private func estimate() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        let provider = aiConfig.makeProvider()
        do {
            let result = try await provider.estimateMeal(
                text: descriptionText.isEmpty ? nil : descriptionText,
                imageJPEGData: selectedImageData
            )
            draft = result
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveMeal() {
        guard let currentDraft = draft else { return }
        let entry = AIDraftParser.makeMealEntry(from: currentDraft, now: targetDate)
        modelContext.insert(entry)
        try? modelContext.save()
        let kcal = entry.totalKcal
        Task { await healthKit.saveDietaryEnergy(kcal: kcal, date: targetDate) }
        dismiss()
    }
}

private struct ManualMealSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var healthKit: HealthKitService

    let targetDate: Date

    @State private var mealType: MealType = .lunch
    @State private var foodName = ""
    @State private var portion = ""
    @State private var kcalText = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("餐次", selection: $mealType) {
                            ForEach(MealType.allCases) { type in
                                Text(type.displayName).tag(type)
                            }
                        }
                        .pickerStyle(.segmented)

                        TextField("食物名称（如：鸡胸肉便当）", text: $foodName)
                            .padding(10)
                            .background(AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        TextField("份量（可选，如：1份）", text: $portion)
                            .padding(10)
                            .background(AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        TextField("热量（大卡 kcal）", text: $kcalText)
                            .keyboardType(.decimalPad)
                            .padding(10)
                            .background(AppTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .glassCard()

                    Button {
                        saveManual()
                    } label: {
                        Text("保存记录")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppTheme.primaryAccent)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .disabled(foodName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (Double(kcalText) ?? -1) < 0)
                    .buttonStyle(.plain)

                    Spacer()
                }
                .padding()
            }
            .navigationTitle("手动记一餐")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
    }

    private func saveManual() {
        let trimmedName = foodName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, let kcal = Double(kcalText), kcal >= 0 else { return }

        let entry = MealEntry(loggedAt: targetDate, mealType: mealType)
        let item = FoodItem(order: 0, name: trimmedName, portion: portion.trimmingCharacters(in: .whitespacesAndNewlines), kcal: kcal)
        item.meal = entry
        entry.items = [item]
        entry.recalculateTotals()

        modelContext.insert(entry)
        try? modelContext.save()
        let savedKcal = entry.totalKcal
        Task { await healthKit.saveDietaryEnergy(kcal: savedKcal, date: targetDate) }
        dismiss()
    }
}
