import SwiftUI

struct LoginView: View {
    @StateObject var viewModel: LoginViewModel

    var body: some View {
        VStack(spacing: 16) {
            Text("Geonexis x VLCC")
                .font(.largeTitle.bold())
            RoundedCard {
                Text("TODO: Login Form + Face Login")
            }
            PrimaryButton(title: "Login") {
                // TODO: Trigger async login flow.
            }
        }
        .padding()
    }
}

struct ExecutiveHomeView: View {
    var body: some View {
        List {
            Text("GPS Check In")
            Text("GPS Check Out")
            Text("Selfie Capture")
            Text("Customer List")
            Text("Meeting")
            Text("Live Speech To Text")
            Text("AI Summary")
            Text("Meeting History")
            Text("Profile")
        }
        .navigationTitle("Executive")
    }
}

struct FaceLoginView: View {
    var body: some View {
        Text("TODO: Face login with AVFoundation + Vision + backend verification")
    }
}

struct CheckInView: View {
    var body: some View {
        Text("TODO: GPS Check-In with map and geofence validation")
    }
}

struct CheckOutView: View {
    var body: some View {
        Text("TODO: GPS Check-Out with location snapshot")
    }
}

struct SelfieCaptureView: View {
    var body: some View {
        Text("TODO: Selfie capture and liveness checks")
    }
}

struct CustomerListView: View {
    var body: some View {
        Text("TODO: Paginated customer list for executive meetings")
    }
}

struct MeetingView: View {
    @StateObject var viewModel: MeetingViewModel

    var body: some View {
        VStack(spacing: 12) {
            Text("Meeting Screen")
                .font(.title2.bold())
            Text("Language: \(viewModel.detectedLanguage)")
            RoundedCard {
                Text(viewModel.liveTranscript.isEmpty ? "Live transcript will appear here." : viewModel.liveTranscript)
            }
            HStack {
                PrimaryButton(title: "Start") { viewModel.startLiveTranscription() }
                PrimaryButton(title: "Stop") { viewModel.stopLiveTranscription() }
            }
        }
        .padding()
    }
}

struct AISummaryView: View {
    var body: some View {
        Text("TODO: Summary, MoM, action items, sentiment, follow-up suggestions")
    }
}

struct MeetingHistoryView: View {
    var body: some View {
        Text("TODO: Meeting history list and detail")
    }
}

struct ProfileView: View {
    var body: some View {
        Text("TODO: User profile and settings")
    }
}

struct ManagerDashboardView: View {
    var body: some View {
        List {
            Text("Executive List")
            Text("Live Executive Status")
            Text("Meeting List")
            Text("Transcript Viewer")
            Text("Analytics")
            Text("Reports")
            Text("Customer Insights")
            Text("AI Dashboard")
        }
        .navigationTitle("Manager Dashboard")
    }
}

struct SuperAdminDashboardView: View {
    var body: some View {
        Text("TODO: Super Admin Controls")
            .navigationTitle("Super Admin")
    }
}

struct TranscriptViewerView: View {
    var body: some View {
        Text("TODO: Manager/Super Admin only transcript viewer")
    }
}

struct AnalyticsView: View {
    var body: some View {
        Text("TODO: Performance and utilization analytics")
    }
}

struct ReportsView: View {
    var body: some View {
        Text("TODO: Exportable reports")
    }
}

struct CustomerInsightsView: View {
    var body: some View {
        Text("TODO: AI customer insights")
    }
}

struct AIDashboardView: View {
    var body: some View {
        Text("TODO: AI pipeline health and quality metrics")
    }
}
