import AVFoundation
import Foundation

enum SpeechRecognitionError: LocalizedError {
    case notAuthorized
    case unavailable
    case audioEngineFailure

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Microphone permission is required for meeting transcription."
        case .unavailable:
            return "Meeting transcription is unavailable."
        case .audioEngineFailure:
            return "Unable to start audio recording."
        }
    }
}

@MainActor
final class SpeechRecognitionService: ObservableObject {
    @Published private(set) var liveTranscript = ""
    @Published private(set) var detectedLanguage = "Unknown"
    @Published private(set) var isRecording = false
    @Published private(set) var isTranscribing = false
    @Published private(set) var lastErrorMessage: String?

    private let meetingService: MeetingServiceProtocol
    private var meetingID: UUID?
    private var recorder: AVAudioRecorder?
    private var chunkURL: URL?
    private var chunkTimer: Timer?
    private var segments: [String] = []
    private var pendingTasks: [Task<Void, Never>] = []
    private var activeTranscriptionCount = 0
    private var languageHint: String?
    /// Longer chunks give Whisper more context for Hindi/English.
    private let firstChunkDelay: TimeInterval = 5
    private let chunkDuration: TimeInterval = 8
    private let minimumChunkBytes = 4_096

    init(meetingService: MeetingServiceProtocol) {
        self.meetingService = meetingService
    }

    func requestPermissions() async throws {
        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard micGranted else { throw SpeechRecognitionError.notAuthorized }
    }

    func resetTranscript() {
        segments = []
        liveTranscript = ""
        detectedLanguage = "Unknown"
        languageHint = nil
        lastErrorMessage = nil
    }

    func reportIssue(_ message: String) {
        lastErrorMessage = message
    }

    func startStreaming(meetingID: UUID) throws {
        guard !isRecording else { return }
        self.meetingID = meetingID
        resetTranscript()

        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try session.setCategory(
            .playAndRecord,
            mode: .spokenAudio,
            options: [.defaultToSpeaker, .allowBluetooth]
        )
        try session.setActive(true)

        try startNewChunkRecorder()
        isRecording = true

        let timer = Timer(timeInterval: firstChunkDelay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.rotateChunk()
                self?.scheduleRepeatingChunks()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        chunkTimer = timer
    }

    func finalizeTranscript() async -> String {
        isRecording = false
        chunkTimer?.invalidate()
        chunkTimer = nil

        if let meetingID, let finalURL = stopCurrentChunk() {
            enqueueTranscription(meetingID: meetingID, fileURL: finalURL)
        }

        for task in pendingTasks {
            await task.value
        }
        pendingTasks.removeAll()
        isTranscribing = false

        recorder = nil
        chunkURL = nil
        meetingID = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        return combinedTranscript().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func stopStreaming() {
        isRecording = false
        chunkTimer?.invalidate()
        chunkTimer = nil
        recorder?.stop()
        recorder = nil
        if let chunkURL {
            try? FileManager.default.removeItem(at: chunkURL)
        }
        chunkURL = nil
        meetingID = nil
        pendingTasks.forEach { $0.cancel() }
        pendingTasks.removeAll()
        isTranscribing = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func scheduleRepeatingChunks() {
        guard isRecording else { return }
        chunkTimer?.invalidate()
        let timer = Timer(timeInterval: chunkDuration, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.rotateChunk()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        chunkTimer = timer
    }

    private func startNewChunkRecorder() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-chunk-\(UUID().uuidString).wav")
        chunkURL = url

        // Linear PCM WAV — best quality for Whisper (no AAC compression loss).
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]

        recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder?.isMeteringEnabled = true
        guard recorder?.prepareToRecord() == true, recorder?.record() == true else {
            throw SpeechRecognitionError.audioEngineFailure
        }
    }

    private func rotateChunk() async {
        guard isRecording, let meetingID else { return }
        guard let audioURL = stopCurrentChunk() else { return }
        enqueueTranscription(meetingID: meetingID, fileURL: audioURL)
        do {
            try startNewChunkRecorder()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    private func stopCurrentChunk() -> URL? {
        recorder?.stop()
        recorder = nil
        defer { chunkURL = nil }
        return chunkURL
    }

    private func enqueueTranscription(meetingID: UUID, fileURL: URL) {
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            self.beginTranscription()
            defer { self.endTranscription() }
            defer { try? FileManager.default.removeItem(at: fileURL) }

            do {
                let data = try Data(contentsOf: fileURL)
                guard data.count >= self.minimumChunkBytes else { return }
                let result = try await self.meetingService.transcribeMeetingAudio(
                    meetingID: meetingID,
                    audioData: data,
                    filename: "chunk.wav",
                    mimeType: "audio/wav",
                    languageHint: self.languageHint,
                    previousText: self.combinedTranscript()
                )
                let trimmed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                if self.segments.last != trimmed {
                    self.segments.append(trimmed)
                    self.refreshLiveTranscript()
                }
                if let language = result.language, !language.isEmpty {
                    self.languageHint = language.lowercased()
                    self.detectedLanguage = language.uppercased()
                }
            } catch let error as APIClientError {
                if case .httpError(let statusCode, _) = error, statusCode == 400 {
                    return
                }
                self.lastErrorMessage = error.userMessage ?? "Speech transcription failed."
            } catch {
                self.lastErrorMessage = error.localizedDescription
            }
        }
        pendingTasks.append(task)
    }

    private func beginTranscription() {
        activeTranscriptionCount += 1
        isTranscribing = true
    }

    private func endTranscription() {
        activeTranscriptionCount = max(0, activeTranscriptionCount - 1)
        isTranscribing = activeTranscriptionCount > 0
    }

    private func combinedTranscript() -> String {
        segments.joined(separator: " ")
    }

    private func refreshLiveTranscript() {
        liveTranscript = combinedTranscript()
    }
}
