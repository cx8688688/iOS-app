import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif
import ImageIO
import Security
import SwiftData
import UIKit
import XCTest
@testable import TrainLog

final class AIFlowTests: XCTestCase {
    func testEndpointScopeAndPresetReset() throws {
        let a = try AIEndpoint(" https://EXAMPLE.invalid:443/v1/// ")
        XCTAssertEqual(a.url.absoluteString, "https://example.invalid/v1/chat/completions")
        XCTAssertEqual(a, try AIEndpoint("https://example.invalid/v1/chat/completions/"))
        XCTAssertNotEqual(a.keychainAccount, try AIEndpoint("https://other.invalid/v1").keychainAccount)
        XCTAssertNotEqual(a.keychainAccount, try AIEndpoint("https://example.invalid/v2").keychainAccount)
        for invalid in ["", "http://example.invalid", "/v1", "https://", "https://name:pass@example.invalid",
                        "https://example.invalid/?token=sample", "https://example.invalid/#other", "https://example.invalid/a/../b"] {
            XCTAssertThrowsError(try AIEndpoint(invalid), invalid)
        }
        var settings = AISettings()
        settings.applyPreset(.deepseek)
        XCTAssertEqual(settings.textModel, "deepseek-flash")
        XCTAssertEqual(settings.visionModel, "deepseek-flash")
        settings.applyPreset(.custom)
        XCTAssertNil(settings.endpoint)
        XCTAssertTrue(settings.textModel.isEmpty)
    }

    func testKeychainErrorsDistinguishSigningFromLockedDevice() {
        let unsigned = KeychainService.AccessError(status: errSecMissingEntitlement).localizedDescription
        let locked = KeychainService.AccessError(status: errSecInteractionNotAllowed).localizedDescription
        XCTAssertTrue(unsigned.contains("签名"))
        XCTAssertFalse(unsigned.contains("解锁"))
        XCTAssertTrue(locked.contains("解锁"))
    }

    func testProbeUsesDraftKeyOrOnlyTheMatchingSavedKey() throws {
        var draft = AISettings()
        draft.baseURL = "https://example.invalid/current"
        let expected = try AIEndpoint(draft.baseURL).keychainAccount
        var lookups: [String] = []
        func read(_ account: String) -> String {
            lookups.append(account)
            return account == expected ? "saved" : ""
        }
        _ = try AIConfigurationStore.cloudProvider(for: draft, enteredKey: " new-key ", readKey: read)
        XCTAssertThrowsError(try AIConfigurationStore.cloudProvider(for: draft, enteredKey: "bad key", readKey: read))
        XCTAssertThrowsError(try AIConfigurationStore.cloudProvider(for: draft, deletingKey: true, readKey: read))
        XCTAssertTrue(lookups.isEmpty)
        _ = try AIConfigurationStore.cloudProvider(for: draft, readKey: read)
        XCTAssertEqual(lookups, [expected])
        draft.baseURL = "https://example.invalid/other"
        XCTAssertThrowsError(try AIConfigurationStore.cloudProvider(for: draft, readKey: read))
        XCTAssertEqual(lookups.last, try AIEndpoint(draft.baseURL).keychainAccount)
        draft.baseURL = "http://example.invalid/other"
        XCTAssertThrowsError(try AIConfigurationStore.cloudProvider(for: draft, enteredKey: "new", readKey: read))
        XCTAssertEqual(lookups.count, 2)
    }

    func testCloudProbesUseOnlyTestContentAndCheckReply() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PreviewProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        func provider(_ model: String) -> OpenAICompatibleProvider {
            OpenAICompatibleProvider(
                baseURL: "https://example.invalid/v1", apiKey: "test-only",
                textModel: model, visionModel: "check-picture", urlSession: session
            )
        }
        let text = try await provider("check-text").probe(.text)
        let image = try await provider("check-text").probe(.vision)
        let unrelated = try await provider("check-unexpected").probe(.text)
        XCTAssertTrue(text)
        XCTAssertTrue(image)
        XCTAssertFalse(unrelated)
        for (model, expected) in [
            ("check-auth", AIError.httpError(statusCode: 401, message: "请检查模型 ID 和接口配置。")),
            ("check-timeout", .requestTimedOut), ("", .missingTextModel)
        ] {
            do {
                _ = try await provider(model).probe(.text)
                XCTFail("Unexpected probe success")
            } catch let error as AIError {
                XCTAssertEqual(error, expected)
                XCTAssertFalse(error.localizedDescription.contains("test-only"))
            }
        }
    }

    func testOnDeviceTextPathsValidateDraftsAndNeverPassImages() async throws {
        let input = WeeklyPlanInput(daysPerWeek: 2, scene: .home, goal: .maintain, extraNotes: "周三休息")
        var visited = [LocalAIProvider.Request]()
        let local = LocalAIProvider { request, text, image in
            XCTAssertNil(image)
            visited.append(request)
            switch request {
            case .workout:
                XCTAssertEqual(text, "深蹲 8 次")
                return #"{"title":"训练","exercises":[{"name":"深蹲","sets":[{"reps":8}]}]}"#
            case .template:
                XCTAssertEqual(text, "居家")
                return #"{"name":"居家","exercises":[{"name":"深蹲","sets":[{"reps":8}]}]}"#
            case .templatePhoto:
                XCTFail("Text-only request must not use image extraction")
                throw AIError.localImageUnsupported
            case .week:
                XCTAssertEqual(text, input.userText)
                return PreviewProtocol.validPlan
            case .meal:
                XCTAssertEqual(text, "米饭")
                return #"{"meal_type":"lunch","items":[{"name":"米饭","kcal":150}]}"#
            case .advice: return text
            case .probe:
                XCTAssertEqual(text, "请只回复 OK")
                return "OK。"
            }
        }
        let workout = try await local.parseWorkout(text: " 深蹲 8 次 ")
        let template = try await local.generateTemplate(prompt: "居家")
        let week = try await local.generateWeeklyPlan(input)
        let meal = try await local.estimateMeal(text: "米饭", imageJPEGData: nil)
        let advice = try await local.generatePersonalAdvice(text: "自主提问")
        let probe = try await local.probe(.text)
        XCTAssertEqual(workout.exercises.first?.sets.first?.reps, 8)
        XCTAssertEqual(template.name, "居家")
        XCTAssertEqual(week.days.count, 7)
        XCTAssertEqual(meal.totalKcal, 150)
        XCTAssertEqual(advice, "自主提问")
        XCTAssertTrue(probe)
        XCTAssertEqual(visited, [.workout, .template, .week, .meal, .advice, .probe])
    }

    func testOnDeviceVisionUsesOnlyReviewedImageAndTextAndChecksDrafts() async throws {
        let tile = AIImagePreparation.testTile()
        var visited = [LocalAIProvider.Request]()
        let local = LocalAIProvider { request, text, image in
            visited.append(request)
            XCTAssertEqual(image, tile)
            switch request {
            case .probe:
                XCTAssertEqual(text, AIProbe.vision.prompt)
                return "蓝色。"
            case .meal:
                XCTAssertEqual(text, "半碗")
                return #"{"meal_type":"lunch","items":[{"name":"米饭","kcal":90}]}"#
            case .templatePhoto:
                XCTAssertTrue(text.isEmpty)
                return #"{"name":"截图","exercises":[{"name":"卧推","sets":[{"reps":6}]}]}"#
            default:
                XCTFail("Unexpected request")
                throw AIError.localImageUnsupported
            }
        }
        let result = try await local.probe(.vision)
        XCTAssertTrue(result)
        let meal = try await local.estimateMeal(text: " 半碗 ", imageJPEGData: tile)
        XCTAssertEqual(meal.totalKcal, 90)
        XCTAssertEqual(meal.rawInput, "半碗")
        let template = try await local.importTemplateFromImage(text: nil, imageJPEGData: tile)
        XCTAssertEqual(template.exercises.first?.sets.first?.reps, 6)
        XCTAssertNil(template.exercises.first?.sets.first?.weightKg)
        XCTAssertEqual(template.rawInput, "图片导入计划")
        do {
            _ = try await local.estimateMeal(text: "半碗", imageJPEGData: Data())
            XCTFail("Do not silently drop the photo")
        } catch let error as AIError { XCTAssertEqual(error, .emptyInput) }
        XCTAssertEqual(visited, [.probe, .meal, .templatePhoto])
        let invalid = LocalAIProvider { _, _, _ in #"{"meal_type":"lunch","items":[]}"# }
        do {
            _ = try await invalid.estimateMeal(text: nil, imageJPEGData: tile)
            XCTFail("An empty meal cannot be saved")
        } catch let error as AIError {
            guard case .invalidResponse = error else { return XCTFail("Expected validation failure") }
        }
    }

    func testAppleAvailabilityGatesTextAndImageProbesIndependently() async {
        for status in [DeviceAIStatus.disabled, .unsupportedDevice, .preparing, .requiresUpdate, .unsupportedLanguage, .unavailable] {
            let disabled = DeviceAIStatus.Capabilities(status: status, images: true)
            XCTAssertFalse(disabled.canTest(.text))
            XCTAssertFalse(disabled.canTest(.vision))
            XCTAssertFalse(status.message.isEmpty)
        }
        let textOnly = DeviceAIStatus.Capabilities(status: .ready, images: false)
        XCTAssertTrue(textOnly.canTest(.text))
        XCTAssertFalse(textOnly.canTest(.vision))
        XCTAssertTrue(DeviceAIStatus.Capabilities(status: .ready, images: true).canTest(.vision))
        let capabilities = await DeviceAIStatus.check()
        if capabilities.status != .ready { XCTAssertFalse(capabilities.images) }
        XCTAssertEqual(capabilities.canTest(.text), capabilities.status == .ready)
        XCTAssertEqual(capabilities.canTest(.vision), capabilities.images)
    }

    func testAppleProbeFailureDoesNotReportSuccessOrRetry() async {
        let failure = AIError.localGeneration("本机生成未完成")
        var calls = [AIProbe]()
        let local = LocalAIProvider { request, text, image in
            let kind: AIProbe = image == nil ? .text : .vision
            XCTAssertEqual(request, .probe)
            XCTAssertEqual(text, kind.prompt)
            calls.append(kind)
            throw failure
        }
        for kind in [AIProbe.text, .vision] {
            do {
                _ = try await local.probe(kind)
                XCTFail("模型执行失败时不能报告成功")
            } catch {
                XCTAssertEqual(error as? AIError, failure)
            }
        }
        XCTAssertEqual(calls, [.text, .vision])
    }

    #if canImport(FoundationModels)
    func testAppleProbesWithWorkingSystemModel() async throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("本系统没有 Foundation Models") }
        let capabilities = await DeviceAIStatus.check()
        guard capabilities.status == .ready else {
            throw XCTSkip("Apple probe: system model unavailable. " + capabilities.status.message)
        }
        #if targetEnvironment(simulator)
        do {
            let control = LanguageModelSession(model: .default)
            _ = try await control.respond(to: AIProbe.text.prompt)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw XCTSkip("Apple probe: simulator cannot run a direct system prompt. 本机真实生成待在支持的设备上验证。")
        }
        #endif
        let local = LocalAIProvider()
        let text = try await local.probe(.text)
        XCTAssertTrue(text, "系统模型未按测试要求返回 OK")
        if text { print("Apple probe: system text matched") }
        if capabilities.images {
            let image = try await local.probe(.vision)
            XCTAssertTrue(image, "系统模型未能识别测试色块")
            if image { print("Apple probe: system image matched") }
        } else {
            print("Apple probe: system vision unavailable")
        }
    }
    #endif

    func testFoundationModelsPromptRejectsUnsupportedOrDamagedPhotos() throws {
        XCTAssertFalse(DeviceAIStatus.disabled.supportsImages)
        XCTAssertFalse(DeviceAIStatus.unavailable.supportsImages)
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let tile = AIImagePreparation.testTile()
            XCTAssertNoThrow(try DeviceGeneration.prompt("文字", image: nil, supportsImages: false))
            XCTAssertThrowsError(try DeviceGeneration.prompt("图片", image: tile, supportsImages: false)) {
                XCTAssertEqual($0 as? AIError, .localImageUnsupported)
            }
            #if compiler(>=6.4)
            if #available(iOS 27.0, *) {
                XCTAssertNoThrow(try DeviceGeneration.prompt("", image: tile, supportsImages: true))
                XCTAssertThrowsError(try DeviceGeneration.prompt("", image: Data([1]), supportsImages: true)) {
                    XCTAssertTrue($0 is AIImagePreparation.ImageError)
                }
            }
            #endif
        }
        #endif
    }

    func testOnDeviceErrorsAvoidEchoingUnderlyingData() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let error = NSError(domain: "example", code: 1, userInfo: [NSLocalizedDescriptionKey: "sensitive-input"])
            let message = DeviceGeneration.userError(error).localizedDescription
            XCTAssertFalse(message.contains("sensitive-input"))
            XCTAssertTrue(message.contains("输入已保留"))
            #if compiler(>=6.4)
            if #available(iOS 27.0, *) {
                let busy = DeviceGeneration.userError(LanguageModelSession.Error.concurrentRequests)
                XCTAssertTrue(busy.localizedDescription.contains("正在忙"))
            }
            #endif
        }
        #endif
    }

    func testOnDeviceRefusesInvalidDraftAndEmptyInput() async throws {
        let local = LocalAIProvider { _, _, _ in #"{"days":[]}"# }
        do {
            _ = try await local.generateWeeklyPlan(WeeklyPlanInput(daysPerWeek: 4, scene: .home, goal: .maintain, extraNotes: ""))
            XCTFail("Empty week cannot become a valid draft")
        } catch let error as AIError {
            guard case .invalidResponse = error else { return XCTFail("Expected validation failure") }
        }
        do {
            _ = try await local.parseWorkout(text: "\n  ")
            XCTFail("Expected empty input")
        } catch let error as AIError { XCTAssertEqual(error, .emptyInput) }
    }

    func testWeeklyInputAndAdviceSendOnlyReviewedFields() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PreviewProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let provider = OpenAICompatibleProvider(
            baseURL: "https://example.invalid/v1", apiKey: "test-only",
            textModel: "unit-test", visionModel: "unit-test", urlSession: session
        )
        let input = WeeklyPlanInput(daysPerWeek: 2, scene: .home, goal: .maintain, extraNotes: " 周三休息 ")
        XCTAssertEqual(input.userText, "每周训练天数：2 天\n训练场景：居家 / 徒手\n目标：维持\n补充要求：周三休息")
        let result = try await provider.generateWeeklyPlan(input)
        XCTAssertEqual(result.rawInput, input.userText)
        XCTAssertEqual(result.days.filter { !$0.isRestDay }.count, 2)
        let advice = try await provider.generatePersonalAdvice(text: "怎样安排自由训练？")
        XCTAssertEqual(advice, "怎样安排自由训练？")
    }

    func testPhotoRequestHasOnlyReviewedImageAndDescriptionAndRequiresVisionModel() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PreviewProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let provider = OpenAICompatibleProvider(
            baseURL: "https://example.invalid/v1", apiKey: "test-only",
            textModel: "text", visionModel: "vision-unit-test", urlSession: session
        )
        let photo = Data([0xff, 0xd8, 0xff, 0xd9])
        let meal = try await provider.estimateMeal(text: " 只吃了半碗 ", imageJPEGData: photo)
        XCTAssertEqual(meal.rawInput, "只吃了半碗")
        XCTAssertEqual(meal.items.count, 1)
        XCTAssertEqual(meal.totalKcal, 180)
        XCTAssertNil(meal.items[0].fatG)
        let noVision = OpenAICompatibleProvider(
            baseURL: "https://example.invalid/v1", apiKey: "test-only",
            textModel: "text", visionModel: "", urlSession: session
        )
        do {
            _ = try await noVision.estimateMeal(text: "只吃了半碗", imageJPEGData: photo)
            XCTFail("Should not submit a photo to the text model")
        } catch let error as AIError {
            XCTAssertEqual(error, .missingVisionModel)
        }
    }

    func testWorkoutTemplateAndTextMealRequestsCarryOnlyTheirReviewedInputs() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PreviewProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let provider = OpenAICompatibleProvider(
            baseURL: "https://example.invalid/v1", apiKey: "test-only",
            textModel: "text-draft", visionModel: "plan-image", urlSession: session
        )
        let workout = try await provider.parseWorkout(text: "坐姿划船八次")
        XCTAssertEqual(workout.rawInput, "坐姿划船八次")
        XCTAssertEqual(workout.exercises.first?.sets.first?.reps, 8)
        let template = try await provider.generateTemplate(prompt: "帮我做个居家模板")
        XCTAssertEqual(template.rawInput, "帮我做个居家模板")
        let meal = try await provider.estimateMeal(text: "早餐一个鸡蛋", imageJPEGData: nil)
        XCTAssertEqual(meal.rawInput, "早餐一个鸡蛋")
        XCTAssertEqual(meal.mealType, .breakfast)
        let imported = try await provider.importTemplateFromImage(
            text: "识别左栏", imageJPEGData: Data([0xff, 0xd8, 0xff, 0xd9])
        )
        XCTAssertEqual(imported.rawInput, "识别左栏")
        XCTAssertNil(imported.exercises.first?.sets.first?.weightKg)
    }

    func testServiceFailuresDoNotEchoRawReplies() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PreviewProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        for code in [302, 401, 429, 503] {
            let provider = OpenAICompatibleProvider(
                baseURL: "https://example.invalid/v1", apiKey: "test-only",
                textModel: "status-\(code)", visionModel: "", urlSession: session
            )
            do {
                _ = try await provider.generatePersonalAdvice(text: "用户的私密文字")
                XCTFail("Unexpected success")
            } catch let error as AIError {
                guard case .httpError(let status, _) = error else { return XCTFail("Unexpected error") }
                XCTAssertEqual(status, code)
                XCTAssertFalse(error.localizedDescription.contains("用户的私密文字"))
                XCTAssertFalse(error.localizedDescription.contains("test-only"))
            }
        }
    }

    func testStrictPlanValidationRejectsIncompleteConflictingOrSilentlyDroppedDays() throws {
        let valid = PreviewProtocol.validPlan
        let day = #"{"weekday":7,"is_rest_day":true,"exercises":[]}"#
        let variants = [
            valid.replacingOccurrences(of: "," + day, with: ""),
            valid.replacingOccurrences(of: #""weekday":7"#, with: #""weekday":6"#),
            valid.replacingOccurrences(of: #""weekday":7"#, with: #""weekday":9"#),
            valid.replacingOccurrences(of: day, with: #"{"weekday":7,"is_rest_day":false,"exercises":[]}"#),
            valid.replacingOccurrences(of: #""is_rest_day":false"#, with: #""is_rest_day":true"#),
            valid.replacingOccurrences(of: "俯卧撑", with: " "),
            valid.replacingOccurrences(of: "working", with: "unrecognized"),
            valid.replacingOccurrences(of: #""reps":8"#, with: #""reps":-1"#)
        ]
        for variant in variants {
            XCTAssertNotEqual(variant, valid)
            XCTAssertThrowsError(try AIDraftParser.parseWeeklyPlanDraft(
                from: variant, rawInput: "", expectedTrainingDays: 2
            ))
        }
        XCTAssertThrowsError(try AIDraftParser.parseWeeklyPlanDraft(from: valid, rawInput: "", expectedTrainingDays: 3))
    }

    func testSwapDayKeepsEditedSetsAndWeeklyTrainingCount() throws {
        var draft = try AIDraftParser.parseWeeklyPlanDraft(
            from: PreviewProtocol.validPlan, rawInput: "两天", expectedTrainingDays: 2
        )
        draft.days[0].templateDraft?.exercises[0].sets[0].reps = 14
        draft.swapSchedule(.monday, with: .sunday)
        XCTAssertEqual(draft.days.map(\.weekday), Weekday.allCases)
        XCTAssertTrue(draft.days[0].isRestDay)
        XCTAssertEqual(draft.days[6].label, "周日训练")
        XCTAssertEqual(draft.days[6].templateDraft?.exercises[0].sets[0].reps, 14)
        draft.days[6].label = "我的计划"
        draft.swapSchedule(.thursday, with: .sunday)
        XCTAssertEqual(draft.days[3].label, "我的计划")
        XCTAssertEqual(draft.days[3].templateDraft?.exercises[0].name, "俯卧撑")
        XCTAssertEqual(draft.days.filter { !$0.isRestDay }.count, 2)
        XCTAssertEqual(Set(draft.days.map(\.id)).count, 7)
    }

    func testManualAndPhotoCorrectionsRetainIndependentFields() throws {
        let now = Date()
        let source = try AIDraftParser.parseMealDraft(
            from: #"{"meal_type":"lunch","items":[{"name":"米饭","portion":"一碗","kcal":230}]}"#,
            rawInput: "午餐"
        )
        var photo = MealForm(source: source, targetDate: now)
        var manual = MealForm(targetDate: now)
        XCTAssertFalse(manual.hasContent)
        XCTAssertNil(manual.edited)
        photo.rows[0].energy = "115"
        photo.rows[0].portion = "半碗"
        manual.rows[0].name = "豆浆"
        manual.rows[0].energy = "90"
        manual.mealType = .breakfast
        XCTAssertTrue(manual.hasContent)
        XCTAssertEqual(photo.edited?.totalKcal, 115)
        XCTAssertEqual(photo.edited?.items.first?.portion, "半碗")
        XCTAssertEqual(photo.source.totalKcal, 230)
        XCTAssertEqual(photo.edited?.rawInput, "午餐")
        XCTAssertEqual(manual.edited?.totalKcal, 90)
        XCTAssertEqual(manual.edited?.mealType, .breakfast)
        XCTAssertEqual(photo.edited?.mealType, .lunch)
        manual.rows.append(EditableFood())
        XCTAssertNil(manual.edited)
    }

    func testResizingAnEstimatedPortionUsesTheOriginalAndKeepsUnknownsMissing() throws {
        let original = MealDraftItem(name: "面", portion: "一碗", kcal: 550.5, proteinG: 14, fatG: 0)
        var row = EditableFood(original)
        row.name = "面条"
        row.scaleEstimate(original, by: 0.5)
        XCTAssertEqual(row.validated?.kcal, 275.25)
        XCTAssertEqual(row.validated?.proteinG, 7)
        XCTAssertNil(row.validated?.carbsG)
        XCTAssertEqual(row.validated?.fatG, 0)
        row.scaleEstimate(original, by: 1.5)
        XCTAssertEqual(row.validated?.kcal, 825.75)
        row.scaleEstimate(original, by: 1)
        XCTAssertEqual(row.name, "面条")
        XCTAssertEqual(row.validated?.portion, "一碗")
        XCTAssertEqual(row.validated?.kcal, original.kcal)

        let fractional = MealDraftItem(name: "豆浆", portion: "一杯", kcal: 80.1, proteinG: 7.1, carbsG: 1.1, fatG: 0.1)
        var drink = EditableFood(fractional)
        drink.scaleEstimate(fractional, by: 1.5)
        XCTAssertEqual(drink.energy, "120.15")
        XCTAssertEqual(drink.protein, "10.65")
        XCTAssertEqual(drink.carbs, "1.65")
        XCTAssertEqual(drink.fat, "0.15")
        drink.scaleEstimate(fractional, by: 1)
        XCTAssertEqual(drink.validated, fractional)

        let entry = MealEntry(items: [
            FoodItem(order: 0, name: "面", kcal: 550.5, proteinG: 14, fatG: 0),
            FoodItem(order: 1, name: "汤", kcal: 10)
        ])
        let summary = try XCTUnwrap(entry.nutrientSummary)
        XCTAssertTrue(summary.contains("1/2"))
        XCTAssertTrue(summary.contains("蛋白质 14 g"))
        XCTAssertTrue(summary.contains("脂肪 0 g"))
        XCTAssertFalse(summary.contains("碳水"))
        XCTAssertNil(MealEntry(items: [FoodItem(order: 0, name: "饭", kcal: 110)]).nutrientSummary)
    }

    func testMealCorrectionDoesNotInventMissingMacrosOrAcceptImpossibleNumbers() throws {
        let draft = try AIDraftParser.parseMealDraft(
            from: #"{"meal_type":"lunch","items":[{"name":"拌面","portion":"一碗","kcal":420.5,"protein_g":18}]}"#,
            rawInput: "午餐"
        )
        var row = EditableFood(draft.items[0])
        XCTAssertEqual(row.validated, draft.items[0])
        row.energy = "210,25"
        row.protein = ""
        row.portion = "半碗"
        XCTAssertEqual(row.validated?.kcal, 210.25)
        XCTAssertNil(row.validated?.proteinG)
        for invalid in ["", "nan", "infinity", "1e600", "1e20", "-1", "3.1.5"] {
            row.energy = invalid
            XCTAssertNil(row.validated)
        }
        for invalid in ["-1", "1e100", "null"] {
            let json = #"{"meal_type":"lunch","items":[{"name":"饭","kcal":\#(invalid)}]}"#
            XCTAssertThrowsError(try AIDraftParser.parseMealDraft(from: json, rawInput: "饭"))
        }
    }

    @MainActor
    func testPhotoResizingAndReencodingRemovesSourceMetadata() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 2400, height: 1200), format: format).image { renderer in
            UIColor.orange.setFill()
            renderer.fill(CGRect(x: 0, y: 0, width: 2400, height: 1200))
        }
        let source = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(source, "public.jpeg" as CFString, 1, nil))
        let metadata = [kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: "not-for-upload"]]
        CGImageDestinationAddImage(destination, try XCTUnwrap(image.cgImage), metadata as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let original = try XCTUnwrap(CGImageSourceCreateWithData(source as CFData, nil))
        let properties = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(original, 0, nil) as? [String: Any])
        let exif = properties[kCGImagePropertyExifDictionary as String] as? [String: Any]
        XCTAssertNotNil(exif?[kCGImagePropertyExifUserComment as String])
        let jpeg = try await AIImagePreparation.jpeg(from: source as Data)
        XCTAssertLessThanOrEqual(jpeg.count, AIImagePreparation.maximumBytes)
        let prepared = try XCTUnwrap(CGImageSourceCreateWithData(jpeg as CFData, nil))
        let output = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(prepared, 0, nil) as? [String: Any])
        XCTAssertEqual(output[kCGImagePropertyPixelWidth as String] as? Int, 1600)
        XCTAssertEqual(output[kCGImagePropertyPixelHeight as String] as? Int, 800)
        let cleanExif = output[kCGImagePropertyExifDictionary as String] as? [String: Any]
        XCTAssertNil(cleanExif?[kCGImagePropertyExifUserComment as String])
        do {
            _ = try await AIImagePreparation.jpeg(from: Data([0, 1, 2]))
            XCTFail("Invalid input must fail")
        } catch is AIImagePreparation.ImageError {}
    }

    @MainActor
    func testTemplateDraftIsDetachedAndPreservesExistingIdentifiers() async throws {
        let container = try ModelContainer(
            for: WorkoutTemplate.self, TemplateExercise.self, TemplateSet.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let template = WorkoutEngine.sampleTemplates()[0]
        context.insert(template)
        try context.save()
        let original = TemplateDraft(editing: template)
        var draft = original
        draft.name = "改版"
        draft.exercises.removeLast()
        draft.exercises[0].sets.removeFirst()
        draft.exercises[0].sets[0].weightKg = -1
        XCTAssertThrowsError(try RecordStore.saveTemplate(draft, replacing: template, in: context))
        XCTAssertEqual(original, TemplateDraft(editing: template))
        draft.exercises[0].sets[0].weightKg = 12.5
        draft.exercises[0].sets.insert(WorkoutDraftSet(type: .warmup), at: 0)
        draft.exercises.append(TemplateDraftExercise(
            name: "平板支撑", defaultRestSeconds: 45, notes: "", sets: [WorkoutDraftSet(type: .working)]
        ))
        try RecordStore.saveTemplate(draft, replacing: template, in: context)
        let reader = ModelContext(container)
        let edited = try XCTUnwrap(reader.fetch(FetchDescriptor<WorkoutTemplate>()).first)
        XCTAssertEqual(edited.id, template.id)
        XCTAssertEqual(TemplateDraft(editing: edited), draft)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<TemplateExercise>()), 2)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<TemplateSet>()), 6)
        XCTAssertTrue(edited.exercises.allSatisfy { $0.template?.id == template.id })
        try RecordStore.saveTemplate(draft, in: context)
        let copies = try context.fetch(FetchDescriptor<WorkoutTemplate>())
        XCTAssertEqual(copies.count, 2)
        let copy = try XCTUnwrap(copies.first { $0.id != template.id })
        XCTAssertNotEqual(copy.sortedExercises.first?.id, draft.exercises.first?.id)
    }

    @MainActor
    func testEditedWorkoutDoesNotSaveInvalidRowsOrLoseUserText() async throws {
        let container = try ModelContainer(
            for: WorkoutSession.self, ExerciseEntry.self, SetEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        var draft = try AIDraftParser.parseWorkoutDraft(
            from: #"{"title":"训练","exercises":[{"name":"划船","sets":[{"reps":8}]}]}"#,
            rawInput: "昨天划船"
        )
        let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: Date()))
        XCTAssertThrowsError(try RecordStore.saveWorkout(draft, date: .distantFuture, in: context)) { error in
            XCTAssertFalse(error is AIError)
        }
        draft.exercises[0].name = " "
        XCTAssertThrowsError(try RecordStore.saveWorkout(draft, date: yesterday, in: context))
        draft.exercises[0].name = "坐姿划船"
        draft.exercises[0].sets[0].reps = -1
        XCTAssertThrowsError(try RecordStore.saveWorkout(draft, date: yesterday, in: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WorkoutSession>()), 0)
        draft.exercises[0].sets[0].reps = 12
        draft.exercises[0].sets.insert(WorkoutDraftSet(type: .warmup, reps: 5), at: 0)
        try RecordStore.saveWorkout(draft, date: yesterday, in: context)
        let reader = ModelContext(container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<WorkoutSession>()).first)
        XCTAssertEqual(saved.status, .completed)
        XCTAssertEqual(saved.startedAt, yesterday)
        XCTAssertEqual(saved.endedAt, yesterday)
        XCTAssertEqual(saved.exercises.first?.sortedSets.first?.completedAt, yesterday)
        XCTAssertEqual(NutritionCalculator.dailySummary(
            on: Date(), profile: BodyProfile(), sessions: [saved], meals: [], healthKitActiveBurn: nil
        ).budget.workoutBonusKcal, 0)
        XCTAssertTrue(saved.notes.contains("昨天划船"))
        XCTAssertEqual(saved.exercises.first?.name, "坐姿划船")
        XCTAssertEqual(saved.exercises.first?.sortedSets.first?.type, .warmup)
        XCTAssertEqual(saved.exercises.first?.sortedSets.last?.reps, 12)
        XCTAssertEqual(WorkoutEngine.calculateStats(for: saved).completedWorkingSets, 1)
    }

    private func planContainer() throws -> ModelContainer {
        try ModelContainer(
            for: WeeklyPlan.self, WeeklyPlanItem.self, WorkoutTemplate.self, TemplateExercise.self,
            TemplateSet.self, MealEntry.self, FoodItem.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    @MainActor
    func testPlanActivationRetriesWithoutInvalidatingDaysOrOverwritingTemplates() async throws {
        let container = try planContainer()
        let context = container.mainContext
        var draft = try AIDraftParser.parseWeeklyPlanDraft(
            from: PreviewProtocol.validPlan, rawInput: "两天", expectedTrainingDays: 2
        )
        draft.dietAdvice = "示例建议"
        try RecordStore.activate(draft, in: context)
        let first = try XCTUnwrap(context.fetch(FetchDescriptor<WeeklyPlan>()).first)
        XCTAssertEqual(first.sourceText, "两天")
        XCTAssertEqual(first.dietAdvice, "示例建议")
        let visibleDays = first.sortedDays
        XCTAssertEqual(visibleDays.count, 7)
        let initialIDs = visibleDays.map(\.id)
        let initialTemplateIDs = Set(visibleDays.compactMap(\.templateId))
        XCTAssertEqual(initialTemplateIDs.count, 2)
        let firstID = first.id
        draft.days[0].templateDraft?.exercises[0].name = "  "
        XCTAssertThrowsError(try RecordStore.activate(draft, in: context))
        XCTAssertEqual(Set(first.days.compactMap(\.templateId)), initialTemplateIDs)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WorkoutTemplate>()), 2)
        draft.name = "下一周"
        draft.days[0].templateDraft?.exercises[0].name = "窄距俯卧撑"
        draft.days[0].label = "窄距训练"
        draft.dietAdvice = nil
        try RecordStore.activate(draft, in: context)
        XCTAssertEqual(visibleDays.first?.label, "窄距训练")
        XCTAssertEqual(visibleDays.map(\.id), initialIDs)
        let reader = ModelContext(container)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<WeeklyPlan>()), 1)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<WeeklyPlanItem>()), 7)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<WeeklyPlan>()).first)
        XCTAssertEqual(saved.id, firstID)
        XCTAssertEqual(saved.name, "下一周")
        XCTAssertEqual(saved.sortedDays.map(\.id), initialIDs)
        XCTAssertNil(saved.dietAdvice)
        XCTAssertTrue(saved.days.allSatisfy { $0.plan?.id == saved.id })
        let templates = try reader.fetch(FetchDescriptor<WorkoutTemplate>())
        XCTAssertEqual(templates.count, 4)
        XCTAssertEqual(templates.filter { initialTemplateIDs.contains($0.id) }.count, 2)
        XCTAssertTrue(templates.contains {
            $0.id == saved.item(for: .monday)?.templateId && $0.exercises.first?.name == "窄距俯卧撑"
        })
    }

    @MainActor
    func testInterruptedWeekUpdateRollsBackNewTemplatesAndSupportsRetry() async throws {
        struct Interrupted: Error {}
        let container = try planContainer()
        let context = container.mainContext
        var draft = try AIDraftParser.parseWeeklyPlanDraft(
            from: PreviewProtocol.validPlan, rawInput: "旧要求", expectedTrainingDays: 2
        )
        try RecordStore.activate(draft, in: context)
        let first = try XCTUnwrap(context.fetch(FetchDescriptor<WeeklyPlan>()).first)
        let dayIDs = first.sortedDays.map(\.id)
        let templateIDs = first.sortedDays.compactMap(\.templateId)
        draft.name = "新计划"
        draft.days[0].label = "新训练日"
        XCTAssertThrowsError(try RecordStore.commit(in: context) {
            let replacement = AIDraftParser.materializeWeeklyPlan(from: draft, updating: first)
            for template in replacement.templates { context.insert(template) }
            context.insert(MealEntry())
            throw Interrupted()
        }) { XCTAssertTrue($0 is Interrupted) }
        let reader = ModelContext(container)
        let restored = try XCTUnwrap(reader.fetch(FetchDescriptor<WeeklyPlan>()).first)
        XCTAssertEqual(restored.name, "居家练习")
        XCTAssertEqual(restored.sortedDays.map(\.id), dayIDs)
        XCTAssertEqual(restored.sortedDays.compactMap(\.templateId), templateIDs)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<MealEntry>()), 0)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<WorkoutTemplate>()), 2)
        try RecordStore.activate(draft, in: context)
        XCTAssertEqual(first.name, "新计划")
        XCTAssertEqual(first.sortedDays.first?.label, "新训练日")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WorkoutTemplate>()), 4)
    }

    @MainActor
    func testMealRetryCreatesOneEntryWithOriginalText() async throws {
        let container = try planContainer()
        let context = container.mainContext
        var meal = MealDraft(mealType: .lunch, items: [], notes: "", uncertainties: [], rawInput: "午餐")
        XCTAssertThrowsError(try RecordStore.saveMeal(meal, date: Date(), in: context))
        meal.items = [MealDraftItem(name: "饭", portion: "一碗", kcal: 230)]
        XCTAssertThrowsError(try RecordStore.saveMeal(meal, date: .distantFuture, in: context)) { error in
            XCTAssertFalse(error is AIError)
        }
        let entry = try RecordStore.saveMeal(meal, date: Date(), in: context)
        XCTAssertEqual(entry.totalKcal, 230)
        XCTAssertEqual(entry.rawInput, "午餐")
        XCTAssertEqual(entry.items.first?.meal?.id, entry.id)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MealEntry>()), 1)
    }
}

private final class PreviewProtocol: URLProtocol {
    static let validPlan = """
    {"name":"居家练习","days":[{"weekday":1,"is_rest_day":false,"exercises":[{"name":"俯卧撑","sets":[{"type":"working","reps":8}]}]},{"weekday":2,"is_rest_day":true},{"weekday":3,"is_rest_day":true},{"weekday":4,"is_rest_day":false,"exercises":[{"name":"深蹲","sets":[{"type":"warmup","reps":8}]}]},{"weekday":5,"is_rest_day":true},{"weekday":6,"is_rest_day":true},{"weekday":7,"is_rest_day":true,"exercises":[]}]}
    """

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        do {
            let url = try XCTUnwrap(request.url)
            XCTAssertEqual(url.absoluteString, "https://example.invalid/v1/chat/completions")
            var data = request.httpBody ?? Data()
            if data.isEmpty, let stream = request.httpBodyStream {
                stream.open()
                defer { stream.close() }
                var bytes = [UInt8](repeating: 0, count: 4096)
                while true {
                    let length = stream.read(&bytes, maxLength: 4096)
                    guard length > 0 else { break }
                    data.append(contentsOf: bytes.prefix(length))
                }
            }
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(Set(body.keys), ["model", "temperature", "stream", "messages"])
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-only")
            let model = try XCTUnwrap(body["model"] as? String)
            let messages = try XCTUnwrap(body["messages"] as? [[String: Any]])
            if model.hasPrefix("check-") {
                XCTAssertEqual(messages.count, 1)
                XCTAssertEqual(request.timeoutInterval, 15)
            } else {
                XCTAssertEqual(messages.count, 2)
                XCTAssertEqual(messages.first?["role"] as? String, "system")
            }
            XCTAssertEqual(messages.last?["role"] as? String, "user")
            for message in messages { XCTAssertEqual(Set(message.keys), ["role", "content"]) }
            let answer: String
            var status = 200
            if model == "check-picture" {
                let parts = try XCTUnwrap(messages.last?["content"] as? [[String: Any]])
                XCTAssertEqual(parts.count, 2)
                XCTAssertEqual(parts[0]["text"] as? String, "请用一个词回答图片的主要颜色。")
                let uri = try XCTUnwrap((parts[1]["image_url"] as? [String: String])?["url"])
                let bytes = try XCTUnwrap(Data(base64Encoded: String(uri.dropFirst("data:image/jpeg;base64,".count))))
                let image = try XCTUnwrap(UIImage(data: bytes))
                XCTAssertEqual(image.size, CGSize(width: 224, height: 224))
                answer = "蓝色。"
            } else if model.hasPrefix("check-") {
                XCTAssertEqual(messages.last?["content"] as? String, "请只回复 OK")
                if model == "check-timeout" { throw URLError(.timedOut) }
                if model == "check-auth" { status = 401 }
                answer = model == "check-text" ? " OK " : "unexpected test-only"
            } else if model == "vision-unit-test" || model == "plan-image" {
                let parts = try XCTUnwrap(messages.last?["content"] as? [[String: Any]])
                XCTAssertEqual(parts.count, 2)
                XCTAssertEqual(parts.first?["type"] as? String, "text")
                let expected = model == "plan-image" ? "请结合备注识别图片中的训练计划：识别左栏" : "请结合描述估算热量：只吃了半碗"
                XCTAssertEqual(parts.first?["text"] as? String, expected)
                XCTAssertEqual(parts.last?["type"] as? String, "image_url")
                let image = try XCTUnwrap(parts.last?["image_url"] as? [String: String])
                let bytes = Data([0xff, 0xd8, 0xff, 0xd9]).base64EncodedString()
                XCTAssertEqual(image, ["url": "data:image/jpeg;base64,\(bytes)"])
                answer = model == "plan-image"
                    ? #"{"name":"手写计划","exercises":[{"name":"深蹲","sets":[{"type":"working"}]}]}"#
                    : #"{"meal_type":"lunch","items":[{"name":"饭","kcal":180}]}"#
            } else if model == "text-draft" {
                let text = try XCTUnwrap(messages.last?["content"] as? String)
                switch text {
                case "坐姿划船八次":
                    answer = #"{"title":"划船","exercises":[{"name":"坐姿划船","sets":[{"reps":8}]}]}"#
                case "帮我做个居家模板":
                    answer = #"{"name":"居家","exercises":[{"name":"俯卧撑","sets":[{"reps":8}]}]}"#
                case "早餐一个鸡蛋":
                    answer = #"{"meal_type":"breakfast","items":[{"name":"鸡蛋","kcal":70}]}"#
                default:
                    XCTFail("Unexpected draft request")
                    throw AIError.emptyInput
                }
            } else if model.hasPrefix("status-") {
                status = try XCTUnwrap(Int(model.dropFirst("status-".count)))
                answer = "用户的私密文字 test-only"
            } else {
                XCTAssertEqual(model, "unit-test")
                let userText = try XCTUnwrap(messages.last?["content"] as? String)
                let isPlan = userText.hasPrefix("每周训练天数")
                if isPlan { XCTAssertEqual(userText, "每周训练天数：2 天\n训练场景：居家 / 徒手\n目标：维持\n补充要求：周三休息") }
                answer = isPlan ? Self.validPlan : userText
            }
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            let reply = try JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": answer]]]])
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: reply)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
}
