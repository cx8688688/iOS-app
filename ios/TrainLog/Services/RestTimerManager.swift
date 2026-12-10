import Foundation

@MainActor
final class RestTimerManager: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var totalSeconds = 0
    @Published private(set) var remainingSeconds = 0
    @Published private(set) var nextSet: NextSetInfo?

    var endDateSnapshot: Date? { endDate }

    private var endDate: Date?
    private var timer: Timer?
    private var didAnnounceFiveSeconds = false
    private weak var audioCueService: AudioCueService?

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return max(0, min(1, Double(remainingSeconds) / Double(totalSeconds)))
    }

    func start(seconds: Int, nextSet: NextSetInfo?, audioCue: AudioCueService) {
        guard seconds > 0 else {
            skip()
            return
        }
        timer?.invalidate()
        self.audioCueService = audioCue
        self.totalSeconds = seconds
        self.remainingSeconds = seconds
        self.nextSet = nextSet
        self.endDate = Date().addingTimeInterval(TimeInterval(seconds))
        self.didAnnounceFiveSeconds = seconds <= 5
        self.isRunning = true

        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    func adjust(by delta: Int) {
        guard isRunning, let currentEnd = endDate else { return }
        let newEnd = currentEnd.addingTimeInterval(TimeInterval(delta))
        let newRemaining = Int(ceil(newEnd.timeIntervalSinceNow))

        if newRemaining <= 0 {
            finish()
            return
        }

        endDate = newEnd
        remainingSeconds = newRemaining
        totalSeconds = max(totalSeconds, newRemaining)
        if newRemaining > 5 {
            didAnnounceFiveSeconds = false
        }
    }

    func skip() {
        timer?.invalidate()
        timer = nil
        endDate = nil
        isRunning = false
        remainingSeconds = 0
        totalSeconds = 0
        nextSet = nil
        didAnnounceFiveSeconds = false
    }

    private func tick() {
        guard let endDate else { return }
        let left = Int(ceil(endDate.timeIntervalSinceNow))

        if left <= 0 {
            finish()
            return
        }

        if left != remainingSeconds {
            remainingSeconds = left
            if left == 5 && !didAnnounceFiveSeconds {
                didAnnounceFiveSeconds = true
                audioCueService?.announceFiveSecondsLeft()
            }
        }
    }

    private func finish() {
        let upcoming = nextSet
        let cue = audioCueService
        skip()
        cue?.announceRestFinished(nextSet: upcoming)
    }
}
