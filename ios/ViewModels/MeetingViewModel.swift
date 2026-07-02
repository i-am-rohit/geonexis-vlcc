import Combine
import Foundation

@MainActor
final class MeetingViewModel: ObservableObject {
    @Published var liveTranscript = ""
    @Published var detectedLanguage = "Unknown"
    @Published var isRecording = false

    func startLiveTranscription() {
        isRecording = true
        // TODO: Stream audio chunks to backend websocket. Do not store raw audio.
    }

    func stopLiveTranscription() {
        isRecording = false
        // TODO: Request summary, MoM, sentiment, and follow-up suggestions.
    }
}
