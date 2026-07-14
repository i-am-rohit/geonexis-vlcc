import Combine
import Foundation

@MainActor
final class MeetingSessionHolder: ObservableObject {
    let viewModel: MeetingViewModel
    let speechService: SpeechRecognitionService
    private var cancellables = Set<AnyCancellable>()

    init(customer: CustomerDTO? = nil, meetingService: MeetingServiceProtocol) {
        let speech = SpeechRecognitionService(meetingService: meetingService)
        speechService = speech
        viewModel = MeetingViewModel(
            customer: customer,
            meetingService: meetingService,
            speechService: speech
        )

        // Forward nested ObservableObject updates so SwiftUI refreshes Start/End/transcript UI.
        viewModel.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        speech.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }
}

@MainActor
final class MeetingViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var activeMeeting: MeetingDTO?
    @Published var completedMeeting: MeetingDTO?
    @Published var customerName: String = ""
    @Published private(set) var resolvedCustomer: CustomerDTO?

    private let initialCustomer: CustomerDTO?
    private let meetingService: MeetingServiceProtocol
    private let speechService: SpeechRecognitionService
    private let locationResolver = LocationResolver()
    private var manualNotes = ""

    var sessionTitle: String {
        let trimmed = customerName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return resolvedCustomer?.name ?? initialCustomer?.name ?? "Meeting"
    }

    var canStartMeeting: Bool {
        let trimmed = customerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return initialCustomer != nil || resolvedCustomer != nil || !trimmed.isEmpty
    }

    init(
        customer: CustomerDTO? = nil,
        meetingService: MeetingServiceProtocol,
        speechService: SpeechRecognitionService
    ) {
        self.initialCustomer = customer
        self.resolvedCustomer = customer
        self.customerName = customer?.name ?? ""
        self.meetingService = meetingService
        self.speechService = speechService
    }

    func updateManualNotes(_ notes: String) {
        manualNotes = notes
    }

    var isSpeechRecording: Bool {
        speechService.isRecording
    }

    func resetSession() {
        speechService.stopStreaming()
        speechService.resetTranscript()
        activeMeeting = nil
        completedMeeting = nil
        manualNotes = ""
        errorMessage = nil
        if initialCustomer == nil {
            resolvedCustomer = nil
            customerName = ""
        }
    }

    func startMeeting() async {
        if activeMeeting != nil {
            errorMessage = "Meeting already in progress. Tap End Meeting & Send when finished."
            return
        }

        let trimmedName = customerName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canStartMeeting else {
            errorMessage = "Enter the customer name before starting the meeting."
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            var customerID = resolvedCustomer?.id ?? initialCustomer?.id
            if customerID == nil {
                let created = try await meetingService.createCustomer(
                    name: trimmedName,
                    phone: nil,
                    email: nil,
                    address: nil,
                    city: nil,
                    state: nil
                )
                resolvedCustomer = created
                customerID = created.id
                customerName = created.name
            }

            var latitude: Double?
            var longitude: Double?
            if let location = try? await locationResolver.resolveCurrentLocation() {
                latitude = location.coordinate.latitude
                longitude = location.coordinate.longitude
            }
            let meeting = try await meetingService.startMeeting(
                customerID: customerID,
                latitude: latitude,
                longitude: longitude
            )
            activeMeeting = meeting
            completedMeeting = nil
            speechService.resetTranscript()

            do {
                try await speechService.requestPermissions()
                try speechService.startStreaming(meetingID: meeting.id)
            } catch let error as SpeechRecognitionError {
                // Meeting is active — still allow End; surface mic issue clearly.
                errorMessage = error.localizedDescription
                speechService.reportIssue(error.localizedDescription)
            } catch {
                errorMessage = error.localizedDescription
                speechService.reportIssue(error.localizedDescription)
            }
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to start meeting."
        } catch {
            errorMessage = "Unable to start meeting."
        }
    }

    func endMeeting() async {
        guard let meeting = activeMeeting else {
            errorMessage = "Start the meeting first."
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let speechText = await speechService.finalizeTranscript()
        let transcript = Self.combineTranscript(speech: speechText, manual: manualNotes)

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
            customers = try await meetingService.listCustomers()
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to load customers."
        } catch {
            errorMessage = "Unable to load customers."
        }

        do {
            meetings = try await meetingService.listMyMeetings(limit: 20)
        } catch let error as APIClientError {
            if errorMessage == nil {
                errorMessage = error.userMessage ?? "Unable to load meetings."
            }
        } catch {
            if errorMessage == nil {
                errorMessage = "Unable to load meetings."
            }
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
