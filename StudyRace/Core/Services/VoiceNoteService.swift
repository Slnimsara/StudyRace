import Foundation
import AVFoundation
import SwiftUI
import CryptoKit

@MainActor
@Observable
final class VoicePlaybackController {
    static let shared = VoicePlaybackController()

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private(set) var playingMessageID: UUID?
    private(set) var progress: Double = 0
    private(set) var isPlaying: Bool = false
    var rate: Float = 1.0

    func toggle(messageID: UUID, url: URL) {
        if playingMessageID == messageID {
            if isPlaying { pause() } else { resume() }
            return
        }
        play(messageID: messageID, url: url)
    }

    func play(messageID: UUID, url: URL) {
        stop()
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        self.player = player
        self.playingMessageID = messageID
        configureSessionForPlayback()
        player.playImmediately(atRate: rate)
        isPlaying = true

        let interval = CMTime(seconds: 0.05, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self else { return }
            let duration = item.duration.seconds
            guard duration.isFinite, duration > 0 else { return }
            self.progress = min(max(time.seconds / duration, 0), 1)
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.isPlaying = false
                self?.progress = 0
                self?.playingMessageID = nil
                self?.cleanupPlayer()
            }
        }
    }

    func pause() {
        player?.pause()
        isPlaying = false
    }

    func resume() {
        guard let player else { return }
        configureSessionForPlayback()
        player.rate = rate
        isPlaying = true
    }

    func setRate(_ rate: Float, url: URL?) {
        self.rate = rate
        if isPlaying {
            player?.rate = rate
        }
    }

    func stop() {
        player?.pause()
        cleanupPlayer()
        isPlaying = false
        progress = 0
        playingMessageID = nil
    }

    private func cleanupPlayer() {
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        timeObserver = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        player = nil
    }

    private func configureSessionForPlayback() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }
}

enum VoiceFileCache {
    static func localURL(for remoteURLString: String) -> URL {
        let name = SHA256.hash(data: Data(remoteURLString.utf8)).map { String(format: "%02x", $0) }.joined()
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = dir.appendingPathComponent("VoiceCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(name).appendingPathExtension("m4a")
    }

    static func ensureLocalFile(for remoteURLString: String) async throws -> URL {
        let local = localURL(for: remoteURLString)
        if FileManager.default.fileExists(atPath: local.path) { return local }
        guard let remote = URL(string: remoteURLString) else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: remote)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        try data.write(to: local, options: .atomic)
        return local
    }
}

@MainActor
@Observable
final class VoiceRecorder {
    enum State: Equatable {
        case idle
        case recording
        case denied
    }

    private var recorder: AVAudioRecorder?
    private var meterTimer: Timer?
    private(set) var state: State = .idle
    private(set) var elapsed: TimeInterval = 0
    private(set) var levels: [CGFloat] = Array(repeating: 0.15, count: 28)
    private(set) var currentLevel: CGFloat = 0.1
    var onAutoStop: (() -> Void)?

    private(set) var currentURL: URL?

    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func start() async -> Bool {
        let granted = await requestPermission()
        guard granted else {
            state = .denied
            return false
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
        } catch {
            return false
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("voice-\(UUID().uuidString)")
            .appendingPathExtension("m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
            AVEncoderBitRateKey: 64_000
        ]
        do {
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.isMeteringEnabled = true
            recorder.prepareToRecord()
            guard recorder.record() else { return false }
            self.recorder = recorder
            self.currentURL = url
            self.elapsed = 0
            self.levels = Array(repeating: 0.15, count: 28)
            self.state = .recording
            startMetering()
            return true
        } catch {
            return false
        }
    }

    func stop() -> (url: URL, durationMs: Int)? {
        guard state == .recording, let recorder else { return nil }
        recorder.stop()
        let duration = recorder.currentTime
        stopMetering()
        state = .idle
        let url = recorder.url
        self.recorder = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        guard duration >= 1.0 else {
            try? FileManager.default.removeItem(at: url)
            currentURL = nil
            return nil
        }
        currentURL = nil
        return (url, Int(duration * 1000))
    }

    func cancel() {
        guard let recorder else {
            state = .idle
            stopMetering()
            return
        }
        recorder.stop()
        let url = recorder.url
        stopMetering()
        self.recorder = nil
        state = .idle
        currentURL = nil
        try? FileManager.default.removeItem(at: url)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startMetering() {
        meterTimer?.invalidate()
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func stopMetering() {
        meterTimer?.invalidate()
        meterTimer = nil
    }

    private func tick() {
        guard let recorder, recorder.isRecording else { return }
        recorder.updateMeters()
        elapsed = recorder.currentTime
        let power = recorder.averagePower(forChannel: 0) // -160...0
        let normalized = max(0.08, min(1, CGFloat((power + 50) / 50)))
        currentLevel = normalized
        levels.append(normalized)
        if levels.count > 28 { levels.removeFirst() }
        if elapsed >= 120 {
            onAutoStop?()
        }
    }
}
