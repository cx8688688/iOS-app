import Foundation
import ImageIO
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
        XCTAssertTrue(settings.visionModel.isEmpty)
        settings.applyPreset(.custom)
        XCTAssertNil(settings.endpoint)
        XCTAssertTrue(settings.textModel.isEmpty)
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
    func testPlanActivationRollbackAndMealRetryInSwiftData() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: WeeklyPlan.self, WeeklyPlanItem.self, WorkoutTemplate.self, TemplateExercise.self,
            TemplateSet.self, MealEntry.self, FoodItem.self, configurations: config
        )
        let context = container.mainContext
        var draft = try AIDraftParser.parseWeeklyPlanDraft(
            from: PreviewProtocol.validPlan, rawInput: "两天", expectedTrainingDays: 2
        )
        draft.dietAdvice = "示例建议"
        try RecordStore.activate(draft, in: context)
        let first = try XCTUnwrap(context.fetch(FetchDescriptor<WeeklyPlan>()).first)
        XCTAssertEqual(first.sourceText, "两天")
        XCTAssertEqual(first.dietAdvice, "示例建议")
        XCTAssertEqual(first.days.count, 7)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WorkoutTemplate>()), 2)
        let firstID = first.id
        draft.days[0].templateDraft?.exercises[0].name = "  "
        XCTAssertThrowsError(try RecordStore.activate(draft, in: context))
        XCTAssertEqual(try context.fetch(FetchDescriptor<WeeklyPlan>()).first?.id, firstID)

        struct Interrupted: Error {}
        XCTAssertThrowsError(try RecordStore.commit(in: context) {
            first.name = "未保存"
            context.insert(MealEntry())
            throw Interrupted()
        })
        XCTAssertEqual(try context.fetch(FetchDescriptor<WeeklyPlan>()).first?.id, firstID)
        XCTAssertEqual(first.name, "居家练习")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MealEntry>()), 0)
        let dayIDs = Set(first.days.map(\.id))
        XCTAssertThrowsError(try RecordStore.replaceRecords(in: context) { writer in
            let old = try XCTUnwrap(writer.fetch(FetchDescriptor<WeeklyPlan>()).first)
            XCTAssertEqual(old.id, firstID)
            writer.delete(old)
            writer.insert(MealEntry())
            throw Interrupted()
        }) { XCTAssertTrue($0 is Interrupted) }
        let restored = try XCTUnwrap(context.fetch(FetchDescriptor<WeeklyPlan>()).first)
        XCTAssertEqual(restored.id, firstID)
        XCTAssertEqual(Set(restored.days.map(\.id)), dayIDs)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MealEntry>()), 0)
        draft.days[0].templateDraft?.exercises[0].name = "窄距俯卧撑"
        try RecordStore.activate(draft, in: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WeeklyPlan>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WorkoutTemplate>()), 4)
        let saved = try XCTUnwrap(context.fetch(FetchDescriptor<WeeklyPlan>()).first)
        XCTAssertNotEqual(saved.id, firstID)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WeeklyPlanItem>()), 7)
        XCTAssertTrue(saved.days.allSatisfy { $0.plan?.id == saved.id })
        XCTAssertTrue(try context.fetch(FetchDescriptor<WorkoutTemplate>()).contains {
            $0.exercises.first?.name == "窄距俯卧撑"
        })
        var meal = MealDraft(mealType: .lunch, items: [], notes: "", uncertainties: [], rawInput: "午餐")
        XCTAssertThrowsError(try RecordStore.saveMeal(meal, date: Date(), in: context))
        meal.items = [MealDraftItem(name: "饭", portion: "一碗", kcal: 230)]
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
            let messages = try XCTUnwrap(body["messages"] as? [[String: String]])
            XCTAssertEqual(messages.count, 2)
            let userText = try XCTUnwrap(messages.last?["content"])
            let isPlan = userText.hasPrefix("每周训练天数")
            if isPlan { XCTAssertEqual(userText, "每周训练天数：2 天\n训练场景：居家 / 徒手\n目标：维持\n补充要求：周三休息") }
            let answer = isPlan ? Self.validPlan : userText
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            let reply = try JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": answer]]]])
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: reply)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
}
