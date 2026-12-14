import AVFoundation
import Combine

/// AVAudioEngine-based playback, replacing the desktop rodio thread.
///
/// All public API must be called on the main thread; delegate callbacks are
/// dispatched back to the main queue.
final class AudioEngine: ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0

    /// Fired when a track reaches its natural end (not on seek/stop).
    var onFinish: (() -> Void)?

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var file: AVAudioFile?
    private var timer: Timer?
    private var startOffset: Double = 0
    private var volume: Float = 1.0
    private var scheduleGeneration = 0
    private var observers: [NSObjectProtocol] = []

    init() {
        engine.attach(player)
        configureSession()
        registerNotifications()
    }

    deinit {
        timer?.invalidate()
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    // MARK: - Session

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("[AudioEngine] audio session setup failed: \(error)")
        }
    }

    private func registerNotifications() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            self?.handleInterruption(note)
        })
        observers.append(center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            self?.handleRouteChange(note)
        })
    }

    private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw)
        else { return }

        switch type {
        case .began:
            pause()
        case .ended:
            let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            if AVAudioSession.InterruptionOptions(rawValue: optionsRaw).contains(.shouldResume) {
                play()
            }
        @unknown default:
            break
        }
    }

    private func handleRouteChange(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: raw)
        else { return }
        if reason == .oldDeviceUnavailable {
            pause()
        }
    }

    // MARK: - Loading

    /// Loads a local audio file. Returns false when the file cannot be decoded.
    @discardableResult
    func load(filePath: String) -> Bool {
        stop()
        guard let newFile = try? AVAudioFile(forReading: URL(fileURLWithPath: filePath)) else {
            return false
        }
        file = newFile
        duration = Double(newFile.length) / newFile.processingFormat.sampleRate
        startOffset = 0
        currentTime = 0
        engine.disconnectNodeOutput(player)
        engine.connect(player, to: engine.mainMixerNode, format: newFile.processingFormat)
        player.volume = volume
        schedule(from: 0)
        return true
    }

    private func schedule(from offset: Double) {
        guard let file = file else { return }
        scheduleGeneration += 1
        let generation = scheduleGeneration
        let sampleRate = file.processingFormat.sampleRate
        let startFrame = AVAudioFramePosition(offset * sampleRate)
        let remaining = AVAudioFrameCount(max(0, file.length - startFrame))
        guard remaining > 0 else { return }

        player.scheduleSegment(
            file,
            startingFrame: startFrame,
            frameCount: remaining,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self = self, generation == self.scheduleGeneration else { return }
                self.handlePlaybackFinished()
            }
        }
    }

    private func handlePlaybackFinished() {
        guard isPlaying else { return }
        isPlaying = false
        stopTimer()
        onFinish?()
    }

    // MARK: - Transport

    func play() {
        guard file != nil else { return }

        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                print("[AudioEngine] engine start failed: \(error)")
                return
            }
        }

        player.play()
        isPlaying = true
        startTimer()
    }

    func pause() {
        player.pause()
        isPlaying = false
        stopTimer()
    }

    func stop() {
        player.stop()
        engine.stop()
        timer?.invalidate()
        timer = nil
        isPlaying = false
        currentTime = 0
        startOffset = 0
    }

    func seek(to time: Double) {
        let target = min(max(time, 0), duration)
        let resume = isPlaying
        player.stop()
        startOffset = target
        currentTime = target
        schedule(from: target)
        if resume {
            play()
        }
    }

    func setVolume(_ value: Float) {
        volume = value
        player.volume = value
    }

    // MARK: - Progress

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard let nodeTime = player.lastRenderTime,
              let playerTime = player.playerTime(forNodeTime: nodeTime)
        else { return }
        let position = startOffset + Double(playerTime.sampleTime) / playerTime.sampleRate
        currentTime = min(max(position, 0), duration)
    }
}
