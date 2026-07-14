import Foundation

enum FaceAuthErrorMapper {
    static func message(for apiError: APIClientError) -> String? {
        guard case .httpError(_, let message) = apiError, let message, !message.isEmpty else {
            return nil
        }
        let lowered = message.lowercased()
        if lowered.contains("face authentication failed")
            || lowered.contains("does not match your registered face")
            || lowered.contains("does not match check-in selfie") {
            return "Face does not match your registered profile photo. Please try again."
        }
        if lowered.contains("no face detected") {
            return "Verification failed. Use good lighting and look at the camera."
        }
        if lowered.contains("face registration required") {
            return "Complete your photo setup before starting work."
        }
        if lowered.contains("photo already registered") {
            return "Photo already registered for this employee ID."
        }
        if lowered.contains("complete your profile details") {
            return "Enter your name and phone number first."
        }
        return nil
    }
}
