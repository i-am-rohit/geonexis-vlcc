import Combine
import Foundation

@MainActor
final class MeetingViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var activeMeeting: MeetingDTO?
    @Published var completedMeeting: MeetingDTO?

    let customer: CustomerDTO
    private let meetingService: MeetingServiceProtocol
    private let speechService: SpeechRecognitionService
    private let locationResolver = LocationResolver()
    private var manualNotes = ""

    init(customer: CustomerDTO, meetingService: MeetingServiceProtocol, speechService: SpeechRecognitionService) {
        self.customer = customer
        self.meetingService = meetingService
        self.speechService = speechService
    }

    func updateManualNotes(_ notes: String) {
        manualNotes = notes
    }

    var isSpeechRecording: Bool {
        speechService.isRecording
    }

    func startMeeting() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            try await speechService.requestPermissions()
            var latitude: Double?
            var longitude: Double?
            if let location = try? await locationResolver.resolveCurrentLocation() {
                latitude = location.coordinate.latitude
                longitude = location.coordinate.longitude
            }
            let meeting = try await meetingService.startMeeting(
                customerID: customer.id,
                latitude: latitude,
                longitude: longitude
            )
            activeMeeting = meeting
            speechService.resetTranscript()
            try speechService.startStreaming(meetingID: meeting.id)
        } catch let error as SpeechRecognitionError {
            errorMessage = error.localizedDescription
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to start meeting."
        } catch {
            errorMessage = "Unable to start meeting."
        }
    }

    func endMeeting() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        guard let meeting = activeMeeting else { return }

        let speechText = await speechService.finalizeTranscript()
        let transcript = Self.combineTranscript(speech: speechText, manual: manualNotes)
        guard !transcript.isEmpty else {
            if let speechError = speechService.lastErrorMessage {
                errorMessage = "No notes captured. \(speechError)"
            } else {
                errorMessage = "No notes captured. Speak clearly during the meeting or type notes below."
            }
            return
        }

        do {
            completedMeeting = try await meetingService.completeMeeting(
                meetingID: meeting.id,
                transcript: transcript,
                language: speechService.detectedLanguage == "Unknown" ? nil : speechService.detectedLanguage
            )
            activeMeeting = nil
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to save and send meeting notes."
        } catch {
            errorMessage = "Unable to save and send meeting notes."
        }
    }

    private static func combineTranscript(speech: String, manual: String) -> String {
        let speechTrimmed = speech.trimmingCharacters(in: .whitespacesAndNewlines)
        let manualTrimmed = manual.trimmingCharacters(in: .whitespacesAndNewlines)
        if speechTrimmed.isEmpty { return manualTrimmed }
        if manualTrimmed.isEmpty { return speechTrimmed }
        return "\(speechTrimmed)\n\n\(manualTrimmed)"
    }
}

@MainActor
final class ExecutiveMeetingsViewModel: ObservableObject {
    @Published var customers: [CustomerDTO] = []
    @Published var meetings: [MeetingDTO] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var meetingService: MeetingServiceProtocol

    init(meetingService: MeetingServiceProtocol) {
        self.meetingService = meetingService
    }

    func updateMeetingService(_ service: MeetingServiceProtocol) {
        meetingService = service
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let customersTask = meetingService.listCustomers()
            async let meetingsTask = meetingService.listMyMeetings(limit: 20)
            let (loadedCustomers, loadedMeetings) = try await (customersTask, meetingsTask)
            customers = loadedCustomers
            meetings = loadedMeetings
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to load meetings."
        } catch {
            errorMessage = "Unable to load meetings."
        }
    }

    func createCustomer(
        name: String,
        phone: String,
        email: String,
        address: String,
        city: String,
        state: String
    ) async throws -> CustomerDTO {
        let customer = try await meetingService.createCustomer(
            name: name,
            phone: phone.isEmpty ? nil : phone,
            email: email.isEmpty ? nil : email,
            address: address.isEmpty ? nil : address,
            city: city.isEmpty ? nil : city,
            state: state.isEmpty ? nil : state
        )
        customers.insert(customer, at: 0)
        return customer
    }
}
