import AVFoundation
import CoreLocation
import SwiftUI
import UIKit

// MARK: - Card catalog (add new cards here)

struct ExecutiveDashboardCard: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let route: AppRoute
    let tint: Color
    let moduleStatus: ModuleStatus

    enum ModuleStatus: String, Hashable {
        case available = "Ready"
        case partial = "Beta"
        case comingSoon = "Coming Soon"
    }

    /// Executive home modules — keep in sync with `docs/EXECUTIVE_DASHBOARD_REQUIREMENTS.md`.
    static let catalog: [ExecutiveDashboardCard] = [
        ExecutiveDashboardCard(
            id: "start-work",
            title: "Start Work",
            subtitle: "Begin and end your workday with a quick selfie",
            systemImage: "briefcase.fill",
            route: .executiveStartWork,
            tint: AppTheme.primary,
            moduleStatus: .available
        ),
        ExecutiveDashboardCard(
            id: "my-attendance",
            title: "My Attendance",
            subtitle: "View your attendance history and working hours",
            systemImage: "calendar",
            route: .executiveMyAttendance,
            tint: .green,
            moduleStatus: .available
        ),
        ExecutiveDashboardCard(
            id: "meetings",
            title: "Meeting Assistant",
            subtitle: "Record customer meetings and keep your notes",
            systemImage: "person.2.wave.2.fill",
            route: .executiveMeetings,
            tint: .purple,
            moduleStatus: .available
        ),
        ExecutiveDashboardCard(
            id: "daily-tasks",
            title: "Daily Task List",
            subtitle: "See today's tasks and mark them complete",
            systemImage: "checklist",
            route: .executiveDailyTasks,
            tint: .orange,
            moduleStatus: .comingSoon
        ),
        ExecutiveDashboardCard(
            id: "daily-summary",
            title: "Daily Work Summary",
            subtitle: "Review your day at a glance",
            systemImage: "doc.text.fill",
            route: .executiveDailySummary,
            tint: .teal,
            moduleStatus: .partial
        ),
        ExecutiveDashboardCard(
            id: "notifications",
            title: "Notifications",
            subtitle: "Reminders and important updates",
            systemImage: "bell.badge.fill",
            route: .executiveNotifications,
            tint: .pink,
            moduleStatus: .comingSoon
        ),
        ExecutiveDashboardCard(
            id: "profile",
            title: "Employee Profile",
            subtitle: "Your details, role, and account settings",
            systemImage: "person.crop.circle.fill",
            route: .profile,
            tint: .indigo,
            moduleStatus: .available
        ),
        ExecutiveDashboardCard(
            id: "help",
            title: "Help & Support",
            subtitle: "Guides, FAQs, and contact support",
            systemImage: "questionmark.circle.fill",
            route: .executiveHelpSupport,
            tint: .cyan,
            moduleStatus: .comingSoon
        ),
    ]
}

// MARK: - Dashboard navigation card

struct DashboardNavigationCard: View {
    let card: ExecutiveDashboardCard
    var statusLabel: String?
    var statusColor: Color = .secondary

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(card.tint.opacity(0.14))
                    .frame(width: 48, height: 48)
                Image(systemName: card.systemImage)
                    .font(.title3)
                    .foregroundStyle(card.tint)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(card.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    if let statusLabel {
                        Text(statusLabel)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(statusColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(statusColor.opacity(0.14))
                            .clipShape(Capsule())
                    }
                }
                Text(card.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)
                .stroke(AppTheme.accent.opacity(0.25), lineWidth: 1)
        )
    }
}

// MARK: - Start Work

struct ExecutiveStartWorkView: View {
    @EnvironmentObject private var container: AppContainer
    @State private var selfieImage: UIImage?
    @State private var showSelfieCamera = false
    @State private var selfiePurpose: SelfiePurpose = .startWork
    @State private var cameraAlertMessage: String?
    @StateObject private var viewModel: ExecutiveAttendanceViewModel

    private enum SelfiePurpose {
        case startWork
        case endWork
    }

    init(attendanceService: AttendanceServiceProtocol) {
        _viewModel = StateObject(wrappedValue: ExecutiveAttendanceViewModel(attendanceService: attendanceService))
    }

    var body: some View {
        ScrollView {
            startWorkContent
                .padding()
        }
        .navigationTitle("Start Work")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadToday()
            await viewModel.syncPendingLocationsIfNeeded()
        }
        .fullScreenCover(isPresented: $showSelfieCamera) {
            SelfieCameraView(image: $selfieImage)
        }
        .onChange(of: selfieImage) { _, image in
            guard let image else { return }
            Task {
                switch selfiePurpose {
                case .startWork:
                    await viewModel.startWork(with: image)
                case .endWork:
                    await viewModel.endWork(with: image)
                }
            }
            selfieImage = nil
        }
        .alert("Attendance", isPresented: Binding(get: {
            viewModel.errorMessage != nil
        }, set: { _ in
            viewModel.errorMessage = nil
        })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .alert("Camera", isPresented: Binding(get: {
            cameraAlertMessage != nil
        }, set: { _ in
            cameraAlertMessage = nil
        })) {
            Button("OK", role: .cancel) {}
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        } message: {
            Text(cameraAlertMessage ?? "")
        }
    }

    private var startWorkContent: some View {
        let record = viewModel.record
        let status = record.status
        let (label, color): (String, Color) = {
            switch status {
            case .notCheckedIn: return ("Not checked in", .orange)
            case .checkedIn: return ("Checked in", .green)
            case .completed: return ("Work completed", AppTheme.primary)
            }
        }()

        return RoundedCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Today's Attendance", systemImage: "briefcase.fill")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                    Spacer()
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(color)
                        .background(color.opacity(0.14))
                        .clipShape(Capsule())
                }

                VStack(spacing: 8) {
                    attendanceRow(title: "Check-in", value: AttendanceFormatting.time(record.loginTime))
                    attendanceRow(title: "Check-in location", value: record.loginPlace ?? "—")
                    attendanceRow(title: "Check-out", value: AttendanceFormatting.time(record.logoutTime))
                    attendanceRow(title: "Check-out location", value: record.logoutPlace ?? "—")
                    attendanceRow(title: "Working hours", value: AttendanceFormatting.duration(record.totalWorkingSeconds))
                }

                actionButton(for: status)
            }
        }
    }

    @ViewBuilder
    private func actionButton(for status: AttendanceRecord.Status) -> some View {
        switch status {
        case .notCheckedIn:
            PrimaryButton(title: viewModel.isLoading ? "Starting…" : "Start Work") {
                Task { await openSelfieCamera(for: .startWork) }
            }
            .disabled(viewModel.isLoading)
        case .checkedIn:
            PrimaryButton(title: viewModel.isLoading ? "Ending…" : "End Work") {
                Task { await openSelfieCamera(for: .endWork) }
            }
            .disabled(viewModel.isLoading)
        case .completed:
            Text("You have completed today's attendance.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 8)
        }
    }

    private func openSelfieCamera(for purpose: SelfiePurpose) async {
        selfiePurpose = purpose

        #if targetEnvironment(simulator)
        cameraAlertMessage = "Camera needs a physical iPhone. Connect your iPhone and run the app on the device."
        return
        #endif

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            showSelfieCamera = true
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted {
                showSelfieCamera = true
            } else {
                cameraAlertMessage = "Camera permission is required for attendance."
            }
        case .denied, .restricted:
            cameraAlertMessage = "Camera permission is off. Open Settings → Geonexis → enable Camera."
        @unknown default:
            cameraAlertMessage = "Unable to access camera."
        }
    }

    private func attendanceRow(title: String, value: String) -> some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
            Text(value).font(.subheadline).foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - My Attendance

struct ExecutiveMyAttendanceView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject private var viewModel = MyAttendanceViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                todayAttendanceCard

                Picker("Records", selection: $viewModel.recordLimit) {
                    ForEach(MyAttendanceViewModel.RecordLimit.allCases) { limit in
                        Text(limit.label).tag(limit)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: viewModel.recordLimit) { _, _ in
                    Task { await viewModel.load(using: container.attendanceService) }
                }

                Picker("Date range", selection: $viewModel.datePreset) {
                    ForEach(MyAttendanceViewModel.DateRangePreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: viewModel.datePreset) { _, _ in
                    Task { await viewModel.load(using: container.attendanceService) }
                }

                if viewModel.datePreset == .custom {
                    DatePicker("From", selection: $viewModel.customFromDate, displayedComponents: .date)
                    DatePicker("To", selection: $viewModel.customToDate, displayedComponents: .date)
                    Button("Apply custom range") {
                        Task { await viewModel.load(using: container.attendanceService) }
                    }
                    .font(.subheadline.weight(.semibold))
                }

                if viewModel.isLoading {
                    ProgressView("Loading attendance...")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 8)
                } else if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                } else if viewModel.records.isEmpty {
                    Text("No earlier attendance records for this period.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 10) {
                        ForEach(viewModel.records) { item in
                            attendanceHistoryRow(item)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("My Attendance")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { Task { await viewModel.load(using: container.attendanceService) } }
        .refreshable { await viewModel.load(using: container.attendanceService) }
    }

    private var todayAttendanceCard: some View {
        let record = viewModel.todayRecord ?? AttendanceRecord(
            status: .notCheckedIn,
            selfieURL: nil,
            loginTime: nil,
            loginPlace: nil,
            logoutTime: nil,
            logoutPlace: nil,
            totalWorkingSeconds: nil
        )
        let (statusLabel, statusColor): (String, Color) = {
            switch record.status {
            case .notCheckedIn: return ("Not checked in", .orange)
            case .checkedIn: return ("In Progress", .blue)
            case .completed: return ("Completed", .green)
            }
        }()

        return RoundedCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Today")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.primary)
                        Text(AttendanceFormatting.day(Date()))
                            .font(.headline)
                    }
                    Spacer()
                    Text(statusLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(statusColor.opacity(0.12))
                        .clipShape(Capsule())
                }

                attendanceRow(title: "Check-in time", value: AttendanceFormatting.time(record.loginTime))
                attendanceRow(title: "Check-in location", value: record.loginPlace ?? "—")
                attendanceRow(title: "Check-out time", value: AttendanceFormatting.time(record.logoutTime))
                attendanceRow(title: "Check-out location", value: record.logoutPlace ?? "—")
                attendanceRow(title: "Working hours", value: AttendanceFormatting.duration(record.totalWorkingSeconds))
            }
        }
    }

    private func attendanceHistoryRow(_ item: AttendanceHistoryItem) -> some View {
        let statusColor: Color = {
            switch item.status {
            case .present: return .green
            case .halfDay: return .orange
            case .checkedIn: return .blue
            case .absent: return .red
            case .leave, .holiday: return .purple
            }
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(AttendanceFormatting.day(item.date))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(item.status.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(statusColor.opacity(0.12))
                    .clipShape(Capsule())
            }
            attendanceRow(title: "Check-in time", value: AttendanceFormatting.time(item.checkinTime))
            attendanceRow(title: "Check-in location", value: item.checkinPlace ?? "—")
            attendanceRow(title: "Check-out time", value: AttendanceFormatting.time(item.checkoutTime))
            attendanceRow(title: "Check-out location", value: item.checkoutPlace ?? "—")
            attendanceRow(title: "Working hours", value: AttendanceFormatting.duration(item.totalWorkingSeconds))
        }
        .padding(12)
        .background(Color(.tertiarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func attendanceRow(title: String, value: String) -> some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
            Text(value).font(.subheadline).foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Meetings placeholder

struct ExecutiveMeetingsView: View {
    @EnvironmentObject private var container: AppContainer

    var body: some View {
        ExecutiveMeetingsContent(meetingService: container.meetingService)
    }
}

private struct ExecutiveMeetingsContent: View {
    @StateObject private var viewModel: ExecutiveMeetingsViewModel

    init(meetingService: MeetingServiceProtocol) {
        _viewModel = StateObject(wrappedValue: ExecutiveMeetingsViewModel(meetingService: meetingService))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                RoundedCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Meeting Assistant", systemImage: "person.2.wave.2.fill")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)
                        Text("Record meetings, capture live notes, and send them to your manager.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    CustomerListView()
                } label: {
                    HStack {
                        Label("Start Meeting", systemImage: "mic.circle.fill")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius))
                }
                .buttonStyle(.plain)

                Text("Add a new customer with + then start the meeting to record and send notes to your manager.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if viewModel.isLoading {
                    ProgressView("Loading meetings...")
                } else if let error = viewModel.errorMessage {
                    Text(error).foregroundStyle(.red).font(.footnote)
                } else if viewModel.meetings.isEmpty {
                    Text("No meeting history yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Recent Meetings")
                            .font(.headline)
                        ForEach(viewModel.meetings) { meeting in
                            meetingRow(meeting)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Meeting Assistant")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
    }

    private func meetingRow(_ meeting: MeetingDTO) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(meeting.customerName ?? "Customer")
                .font(.subheadline.weight(.semibold))
            Text(meeting.meetingDate)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let notes = meeting.transcript?.transcriptText {
                Text(notes)
                    .font(.caption)
                    .lineLimit(3)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Daily Work Summary

struct ExecutiveDailySummaryView: View {
    @EnvironmentObject private var container: AppContainer
    @State private var record: AttendanceRecord?
    @State private var isLoading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if isLoading {
                    ProgressView("Loading today's summary...")
                } else if let record {
                    RoundedCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Today's Work Summary")
                                .font(.headline)
                            summaryRow("Check-in", AttendanceFormatting.time(record.loginTime))
                            summaryRow("Check-in location", record.loginPlace ?? "—")
                            summaryRow("Check-out", AttendanceFormatting.time(record.logoutTime))
                            summaryRow("Check-out location", record.logoutPlace ?? "—")
                            summaryRow("Working hours", AttendanceFormatting.duration(record.totalWorkingSeconds))
                            summaryRow("Status", statusLabel(record.status))
                        }
                    }
                    Text("Full report export will be available in a future update.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No attendance data for today.")
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle("Daily Work Summary")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            isLoading = true
            defer { isLoading = false }
            record = try? await container.attendanceService.getToday()
        }
    }

    private func summaryRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
            Text(value).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
        }
    }

    private func statusLabel(_ status: AttendanceRecord.Status) -> String {
        switch status {
        case .notCheckedIn: return "Not started"
        case .checkedIn: return "In progress"
        case .completed: return "Completed"
        }
    }
}

// MARK: - Planned modules

struct ExecutiveDailyTasksView: View {
    var body: some View {
        ExecutiveModulePlaceholder(
            title: "Daily Task List",
            icon: "checklist",
            description: "View your assigned tasks and mark them complete.",
            plannedFeatures: [
                "Today's task list",
                "Priority and due-time labels",
                "Mark complete with optional notes",
                "Works when you are back online",
            ]
        )
        .navigationTitle("Daily Tasks")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ExecutiveNotificationsView: View {
    var body: some View {
        ExecutiveModulePlaceholder(
            title: "Notifications",
            icon: "bell.badge.fill",
            description: "Stay on schedule with helpful reminders and updates.",
            plannedFeatures: [
                "Start-of-day reminder",
                "End-of-day reminder",
                "Confirmation after check-in and check-out",
                "Important workday alerts",
            ]
        )
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ExecutiveHelpSupportView: View {
    var body: some View {
        ExecutiveModulePlaceholder(
            title: "Help & Support",
            icon: "questionmark.circle.fill",
            description: "Get help using Geonexis in the field.",
            plannedFeatures: [
                "Getting started guide",
                "Check-in and check-out help",
                "Meeting tips",
                "Contact support",
            ]
        )
        .navigationTitle("Help & Support")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ExecutiveModulePlaceholder: View {
    let title: String
    let icon: String
    let description: String
    let plannedFeatures: [String]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                RoundedCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Coming Soon", systemImage: icon)
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)
                        Text(description)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                RoundedCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Planned features")
                            .font(.subheadline.weight(.semibold))
                        ForEach(plannedFeatures, id: \.self) { feature in
                            Label(feature, systemImage: "circle")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding()
        }
    }
}

// MARK: - Formatting helpers

private enum AttendanceFormatting {
    static func time(_ date: Date?) -> String {
        guard let date else { return "--" }
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter.string(from: date)
    }

    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    static func duration(_ seconds: Int?) -> String {
        guard let seconds else { return "--" }
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}
