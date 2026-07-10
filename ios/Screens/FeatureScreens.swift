import SwiftUI
import AVFoundation
import CoreLocation
import UIKit

enum TimeOfDayGreeting {
    static func phrase(for date: Date = Date()) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 0..<12:
            return "Good morning"
        case 12..<17:
            return "Good afternoon"
        default:
            return "Good evening"
        }
    }
}

// MARK: - LoginView
/// Full-screen login screen for Geonexis.
/// Layout is non-scrollable and responsive across iPhone sizes.
/// To tweak design, edit `Layout` (sizes/spacing) and `Style` (colors/opacity) below.
struct LoginView: View {
    @StateObject var viewModel: LoginViewModel
    @State private var showPassword = false
    @State private var rememberMe = true

    // MARK: - Layout Tokens
    /// Responsive sizing derived from screen dimensions.
    /// Change values here instead of scattering magic numbers in the view body.
    private struct Layout {
        let width: CGFloat
        let height: CGFloat

        /// `true` on shorter devices (e.g. iPhone SE) — uses tighter spacing/fonts.
        let compact: Bool

        /// Left/right screen padding.
        let horizontalPadding: CGFloat

        /// Max width for form elements (Welcome Back → Sign Up).
        let contentWidth: CGFloat

        /// Extra space below Dynamic Island / status bar (added to safe-area inset).
        let logoTopPadding: CGFloat

        /// Size of `geonexisLogo` (square).
        let logoSize: CGFloat

        /// Width of `textLogo` below the main logo.
        let textLogoWidth: CGFloat

        /// Corner radius for inputs, buttons, and cards.
        let cardRadius: CGFloat

        /// Vertical gap between major sections.
        let sectionSpacing: CGFloat

        /// Inner vertical padding for text fields.
        let fieldVerticalPadding: CGFloat

        /// Inner vertical padding for the Sign In button.
        let buttonVerticalPadding: CGFloat

        /// Scales content down on short screens so everything fits without scrolling.
        let contentScale: CGFloat

        init(width: CGFloat, height: CGFloat) {
            self.width = width
            self.height = height
            self.compact = height < 760
            self.horizontalPadding = max(16, width * 0.05)
            self.contentWidth = width - 24
            self.logoTopPadding = compact ? 8 : 12
            self.logoSize = compact ? 150 : 180
            self.textLogoWidth = compact ? 260 : 320
            self.cardRadius = compact ? 14 : 16
            self.sectionSpacing = compact ? 8 : 10
            self.fieldVerticalPadding = compact ? 11 : 13
            self.buttonVerticalPadding = compact ? 12 : 14
            self.contentScale = min(1.0, height / (compact ? 760.0 : 860.0))
        }
    }

    // MARK: - Style Tokens
    /// Reusable visual constants (opacities, overlays).
    private enum Style {
        /// Dark overlay at top of background image.
        static let overlayTopOpacity: CGFloat = 0.22
        /// Dark overlay at bottom of background image.
        static let overlayBottomOpacity: CGFloat = 0.8
        /// Input field fill opacity.
        static let fieldBackgroundOpacity: CGFloat = 0.08
        /// Input field border opacity.
        static let fieldBorderOpacity: CGFloat = 0.16
    }

    // MARK: - Body
    var body: some View {
        GeometryReader { proxy in
            let layout = Layout(width: proxy.size.width, height: proxy.size.height)
            let safeTop = proxy.safeAreaInsets.top
            let safeBottom = proxy.safeAreaInsets.bottom

            ZStack {
                // MARK: Background Layer
                Image("bgImage")
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .ignoresSafeArea()

                LinearGradient(
                    colors: [Color.black.opacity(Style.overlayTopOpacity), Color.black.opacity(Style.overlayBottomOpacity)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                // MARK: Main Content (non-scrollable) — two containers
                ZStack {
                    // Container 1 — top center, directly below Dynamic Island
                    VStack(spacing: 0) {
                        logoContainer(layout: layout)
                            .frame(maxWidth: .infinity)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, safeTop - 40)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                    // Container 2 — form pinned to bottom (above home indicator)
                    contentContainer(layout: layout)
                        .frame(maxWidth: .infinity,
                               maxHeight: .infinity,
                               alignment: .bottom)
                        .padding(.bottom, safeBottom + (layout.compact ? 2 : 4))
                        .offset(y: 40)      // Move form downward
                    
                }
                .scaleEffect(layout.contentScale, anchor: .top)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, layout.horizontalPadding)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Container 1: Logos
    /// Top branding block — `geonexisLogo` + `textLogo`, centered horizontally.
    private func logoContainer(layout: Layout) -> some View {
        VStack(spacing: layout.compact ? -8 : -10) {
            Image("geonexisLogo")
                .resizable()
                .scaledToFit()
                .frame(width: layout.logoSize, height: layout.logoSize)

            Image("textLogo")
                .resizable()
                .scaledToFit()
                .frame(width: layout.textLogoWidth)
        }
        .frame(maxWidth: layout.contentWidth)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Container 2: Content
    /// Login form block — welcome text, inputs, actions.
    private func contentContainer(layout: Layout) -> some View {
        VStack(spacing: layout.compact ? 10 : 12) {
            // Welcome text
            VStack(alignment: .leading, spacing: 6) {
                Text("Welcome Back")
                    .font(.system(size: layout.compact ? 22 : 26, weight: .bold))
                    .foregroundColor(.white)

                Text("Sign in to continue to Geonexis")
                    .font(.system(size: layout.compact ? 15 : 17))
                    .foregroundColor(.white.opacity(0.8))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Email
            inputField(
                placeholder: "Email or Phone",
                text: $viewModel.email,
                icon: "envelope",
                corner: layout.cardRadius,
                verticalPadding: layout.fieldVerticalPadding
            )

            // Password
            passwordField(layout: layout)

            // Remember / Forgot
            HStack {
                Button {
                    rememberMe.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: rememberMe ? "checkmark.circle.fill" : "circle")
                        Text("Remember me")
                    }
                    .foregroundStyle(.white.opacity(0.9))
                }

                Spacer()
                Button("Forgot Password?") {
                    // TODO: Trigger forgot password flow.
                }
                .foregroundStyle(AppTheme.accent)
            }
            .font(.system(size: layout.compact ? 14 : 16))

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.system(size: layout.compact ? 13 : 14, weight: .semibold))
                    .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.72))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.red.opacity(0.18))
                    .clipShape(RoundedRectangle(cornerRadius: layout.cardRadius))
            }

            // Sign In — role is detected from backend after login (no role picker on this screen).
            Button {
                Task { await viewModel.submitLogin() }
            } label: {
                Text("Sign In")
                    .font(.system(size: layout.compact ? 19 : 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, layout.buttonVerticalPadding)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.16, green: 0.58, blue: 1.0), AppTheme.primary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: layout.cardRadius))
                    .shadow(color: Color.blue.opacity(0.32), radius: 10, x: 0, y: 4)
            }

            // OR divider
            HStack {
                Rectangle().fill(Color.white.opacity(0.28)).frame(height: 1)
                Text("OR")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 8)
                Rectangle().fill(Color.white.opacity(0.28)).frame(height: 1)
            }

            // Social login
            HStack(spacing: 10) {
                socialButton(
                    icon: "applelogo",
                    title: "Sign in with Apple",
                    corner: layout.cardRadius,
                    verticalPadding: layout.compact ? 10 : 12
                )
                socialButton(
                    imageName: "g.circle.fill",
                    title: "Sign in with Google",
                    corner: layout.cardRadius,
                    verticalPadding: layout.compact ? 10 : 12,
                    googleStyle: true
                )
            }

            // Sign up
            HStack(spacing: 5) {
                Text("Don't have an account?")
                    .foregroundStyle(.white.opacity(0.76))
                Button("Sign Up") {
                    // TODO: Trigger signup flow.
                }
                .foregroundStyle(AppTheme.accent)
            }
            .font(.system(size: layout.compact ? 13 : 15))
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: layout.contentWidth)
    }

    /// Password field with lock icon and visibility toggle.
    private func passwordField(layout: Layout) -> some View {
        ZStack(alignment: .trailing) {
            Group {
                if showPassword {
                    TextField("Password", text: $viewModel.password)
                } else {
                    SecureField("Password", text: $viewModel.password)
                }
            }
            .textInputAutocapitalization(.never)
            .multilineTextAlignment(.leading)
            .foregroundStyle(.white)
            .padding(.vertical, layout.fieldVerticalPadding)
            .padding(.leading, 46)
            .padding(.trailing, 46)
            .background(Color.white.opacity(Style.fieldBackgroundOpacity))
            .clipShape(RoundedRectangle(cornerRadius: layout.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: layout.cardRadius)
                    .stroke(Color.white.opacity(Style.fieldBorderOpacity), lineWidth: 1)
            )

            HStack {
                Image(systemName: "lock")
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.leading, 14)
                Spacer()
                Button {
                    showPassword.toggle()
                } label: {
                    Image(systemName: showPassword ? "eye.slash" : "eye")
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.trailing, 14)
                }
            }
        }
    }

    // MARK: - Reusable Components

    /// Text field with a leading SF Symbol icon.
    /// - Parameters:
    ///   - placeholder: Placeholder label shown when empty.
    ///   - text: Two-way binding to the field value.
    ///   - icon: SF Symbol name displayed on the left (e.g. `"envelope"`).
    ///   - corner: Corner radius (pass `layout.cardRadius`).
    ///   - verticalPadding: Inner top/bottom padding (pass `layout.fieldVerticalPadding`).
    private func inputField(
        placeholder: String,
        text: Binding<String>,
        icon: String,
        corner: CGFloat,
        verticalPadding: CGFloat
    ) -> some View {
        ZStack(alignment: .leading) {
            TextField(placeholder, text: text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .multilineTextAlignment(.leading)
                .foregroundStyle(.white)
                .padding(.vertical, verticalPadding)
                .padding(.leading, 46)
                .padding(.trailing, 46)
                .background(Color.white.opacity(Style.fieldBackgroundOpacity))
                .clipShape(RoundedRectangle(cornerRadius: corner))
                .overlay(
                    RoundedRectangle(cornerRadius: corner)
                        .stroke(Color.white.opacity(Style.fieldBorderOpacity), lineWidth: 1)
                )

            Image(systemName: icon)
                .foregroundStyle(.white.opacity(0.75))
                .padding(.leading, 14)
        }
    }

    /// Outlined social-login button.
    /// Set `googleStyle: true` to show the official Google logo image asset.
    private func socialButton(
        icon: String? = nil,
        imageName: String? = nil,
        title: String,
        corner: CGFloat,
        verticalPadding: CGFloat = 14,
        googleStyle: Bool = false
    ) -> some View {
        Button {
            // TODO: Integrate social sign in provider.
        } label: {
            HStack(spacing: 8) {
                if googleStyle {
                    Image("googleLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.headline)
                } else if let imageName {
                    Image(systemName: imageName)
                        .font(.headline)
                }
                Text(title)
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, verticalPadding)
            .background(Color.white.opacity(0.09))
            .clipShape(RoundedRectangle(cornerRadius: corner))
            .overlay(
                RoundedRectangle(cornerRadius: corner)
                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
            )
        }
    }
}

@MainActor
final class MyAttendanceViewModel: ObservableObject {
    enum RecordLimit: Int, CaseIterable, Identifiable {
        case ten = 10
        case twenty = 20
        case thirty = 30

        var id: Int { rawValue }
        var label: String { "Last \(rawValue)" }
    }

    enum DateRangePreset: String, CaseIterable, Identifiable {
        case currentMonth = "Current Month"
        case previousMonth = "Previous Month"
        case custom = "Custom Range"

        var id: String { rawValue }
    }

    @Published var records: [AttendanceHistoryItem] = []
    @Published var todayRecord: AttendanceRecord?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var recordLimit: RecordLimit = .ten
    @Published var datePreset: DateRangePreset = .currentMonth
    @Published var customFromDate = Calendar.current.date(
        from: Calendar.current.dateComponents([.year, .month], from: Date())
    ) ?? Date()
    @Published var customToDate = Date()

    private let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    func load(using attendanceService: AttendanceServiceProtocol) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let range = dateRange()
        do {
            async let todayTask = attendanceService.getToday()
            async let historyTask = attendanceService.getHistory(
                limit: recordLimit.rawValue,
                fromDate: range.from,
                toDate: range.to
            )
            let (today, history) = try await (todayTask, historyTask)
            todayRecord = today
            records = history.filter { !Calendar.current.isDate($0.date, inSameDayAs: Date()) }
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to load attendance history."
        } catch {
            errorMessage = "Unable to load attendance history."
        }
    }

    private func dateRange() -> (from: String?, to: String?) {
        let calendar = Calendar.current
        let today = Date()

        switch datePreset {
        case .currentMonth:
            let start = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
            return (dayFormatter.string(from: start), dayFormatter.string(from: today))
        case .previousMonth:
            let thisMonthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
            let previousMonthEnd = calendar.date(byAdding: .day, value: -1, to: thisMonthStart) ?? today
            let previousMonthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: previousMonthEnd)) ?? previousMonthEnd
            return (dayFormatter.string(from: previousMonthStart), dayFormatter.string(from: previousMonthEnd))
        case .custom:
            let from = min(customFromDate, customToDate)
            let to = max(customFromDate, customToDate)
            return (dayFormatter.string(from: from), dayFormatter.string(from: to))
        }
    }
}

@MainActor
final class ExecutiveAttendanceViewModel: ObservableObject {
    @Published var record: AttendanceRecord = AttendanceRecord(
        status: .notCheckedIn,
        selfieURL: nil,
        loginTime: nil,
        loginPlace: nil,
        logoutTime: nil,
        logoutPlace: nil,
        totalWorkingSeconds: nil
    )
    @Published var isLoading = false
    @Published var isCapturingSelfie = false
    @Published var errorMessage: String?

    private let attendanceService: AttendanceServiceProtocol
    private var timer: Timer?
    private var locationTrackTimer: Timer?
    private var lastAutoTrackedCheckinTime: Date?
    private let geocoder = CLGeocoder()
    private let locationResolver = LocationResolver()
    private var isTrackingLocation = false

    init(attendanceService: AttendanceServiceProtocol) {
        self.attendanceService = attendanceService
    }

    deinit {
        timer?.invalidate()
        locationTrackTimer?.invalidate()
    }

    func loadToday() async {
        isLoading = true
        defer { isLoading = false }
        do {
            record = try await attendanceService.getToday()
            configureTimer()
            configureLocationTracking()
        } catch {
            errorMessage = "Unable to load attendance."
        }
    }

    func startWork(with selfie: UIImage) async {
        guard let selfieJPEG = selfie.jpegData(compressionQuality: 0.85) else {
            errorMessage = "Unable to process selfie image."
            return
        }

        isLoading = true
        defer { isLoading = false }
        do {
            let location = try await locationResolver.resolveCurrentLocation()
            let address = try await reverseGeocode(location: location)
            record = try await attendanceService.checkIn(
                selfieJPEG: selfieJPEG,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                address: address
            )
            configureTimer()
            configureLocationTracking()
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Check-in failed. Please try again."
        } catch {
            errorMessage = "Check-in failed. Please allow camera/location permissions and try again."
        }
    }

    func endWork(with selfie: UIImage) async {
        guard let selfieJPEG = selfie.jpegData(compressionQuality: 0.85) else {
            errorMessage = "Unable to process selfie image."
            return
        }

        isLoading = true
        defer { isLoading = false }
        do {
            let location = try await locationResolver.resolveCurrentLocation()
            let address = try await reverseGeocode(location: location)
            record = try await attendanceService.checkOut(
                selfieJPEG: selfieJPEG,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                address: address
            )
            configureTimer()
            configureLocationTracking()
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Checkout failed. Please try again."
        } catch {
            errorMessage = "Checkout failed. Please allow camera/location permissions and try again."
        }
    }

    private func reverseGeocode(location: CLLocation) async throws -> String {
        let placemarks = try await geocoder.reverseGeocodeLocation(location)
        guard let place = placemarks.first else { return "Unknown Place" }
        let parts = [place.name, place.locality, place.administrativeArea].compactMap { $0 }
        if parts.isEmpty { return "Unknown Place" }
        return parts.joined(separator: ", ")
    }

    private func configureTimer() {
        timer?.invalidate()
        guard record.status == .checkedIn, let loginTime = record.loginTime else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            let seconds = max(Int(Date().timeIntervalSince(loginTime)), 0)
            Task { @MainActor in
                self.record = AttendanceRecord(
                    status: self.record.status,
                    selfieURL: self.record.selfieURL,
                    loginTime: self.record.loginTime,
                    loginPlace: self.record.loginPlace,
                    logoutTime: self.record.logoutTime,
                    logoutPlace: self.record.logoutPlace,
                    totalWorkingSeconds: seconds
                )
            }
        }
    }

    private func configureLocationTracking() {
        locationTrackTimer?.invalidate()
        locationTrackTimer = nil
        guard record.status == .checkedIn else {
            lastAutoTrackedCheckinTime = nil
            return
        }

        // Capture an initial route point once at the start of each check-in session.
        if let checkinTime = record.loginTime, lastAutoTrackedCheckinTime != checkinTime {
            lastAutoTrackedCheckinTime = checkinTime
            Task { @MainActor [weak self] in
                await self?.captureRoutePlace()
            }
        }

        // Silent hourly GPS for managers — not shown to the executive.
        locationTrackTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                await self.captureRoutePlace()
            }
        }
    }

    private func captureRoutePlace() async {
        guard record.status == .checkedIn, !isTrackingLocation else { return }
        isTrackingLocation = true
        defer { isTrackingLocation = false }
        do {
            let location = try await locationResolver.resolveCurrentLocation()
            let address = try await reverseGeocode(location: location)
            _ = try await attendanceService.trackLocation(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                address: address
            )
        } catch {
            // Silent — route places are manager-only.
        }
    }
}

struct ExecutiveHomeView: View {
    @EnvironmentObject private var authSession: AuthSession
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter
    @State private var todayRecord: AttendanceRecord?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                executiveHeader

                VStack(spacing: 12) {
                    ForEach(ExecutiveDashboardCard.catalog) { card in
                        Button {
                            router.push(card.route)
                        } label: {
                            DashboardNavigationCard(
                                card: card,
                                statusLabel: statusLabel(for: card),
                                statusColor: statusColor(for: card)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Executive Home")
        .withLogoutToolbar()
        .task { await refreshTodayStatus() }
        .onAppear { Task { await refreshTodayStatus() } }
    }

    private var executiveHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(TimeOfDayGreeting.phrase()), \(authSession.currentUser?.fullName.components(separatedBy: " ").first ?? "there")")
                .font(.title2.bold())
            HStack(spacing: 8) {
                Image(systemName: "person.text.rectangle")
                    .foregroundStyle(.secondary)
                Text("ID: \(authSession.currentUser?.employeeId ?? "--")")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func refreshTodayStatus() async {
        todayRecord = try? await container.attendanceService.getToday()
    }

    private func statusLabel(for card: ExecutiveDashboardCard) -> String? {
        guard card.id == "start-work" else { return nil }
        switch todayRecord?.status ?? .notCheckedIn {
        case .notCheckedIn: return "Not checked in"
        case .checkedIn: return "Checked in"
        case .completed: return "Done"
        }
    }

    private func statusColor(for card: ExecutiveDashboardCard) -> Color {
        guard card.id == "start-work" else { return .secondary }
        switch todayRecord?.status ?? .notCheckedIn {
        case .notCheckedIn: return .orange
        case .checkedIn: return .green
        case .completed: return AppTheme.primary
        }
    }
}

final class LocationResolver: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?
    private var authorizationContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func resolveCurrentLocation() async throws -> CLLocation {
        var status = manager.authorizationStatus
        if status == .notDetermined {
            status = await requestAuthorization()
        }
        if status == .denied || status == .restricted {
            throw NSError(domain: "LocationResolver", code: 1, userInfo: [NSLocalizedDescriptionKey: "Location permission denied"])
        }
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            self.manager.requestLocation()
        }
    }

    private func requestAuthorization() async -> CLAuthorizationStatus {
        await withCheckedContinuation { continuation in
            self.authorizationContinuation = continuation
            self.manager.requestWhenInUseAuthorization()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus != .notDetermined else { return }
        authorizationContinuation?.resume(returning: manager.authorizationStatus)
        authorizationContinuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.first else {
            continuation?.resume(throwing: NSError(domain: "LocationResolver", code: 2, userInfo: [NSLocalizedDescriptionKey: "Location unavailable"]))
            continuation = nil
            return
        }
        continuation?.resume(returning: location)
        continuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}

struct SelfieCameraView: View {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                SystemSelfieCameraPicker(image: $image, onCancel: { dismiss() })
                    .ignoresSafeArea()
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("Camera is not available on this device.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    Button("Close") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
            }
        }
        .onChange(of: image) { _, newImage in
            if newImage != nil {
                dismiss()
            }
        }
    }
}

private struct SystemSelfieCameraPicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraDevice = .front
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = true
        picker.delegate = context.coordinator
        picker.modalPresentationStyle = .fullScreen
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let parent: SystemSelfieCameraPicker

        init(parent: SystemSelfieCameraPicker) {
            self.parent = parent
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onCancel()
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let edited = info[.editedImage] as? UIImage {
                parent.image = edited
            } else if let original = info[.originalImage] as? UIImage {
                parent.image = original
            } else {
                parent.onCancel()
            }
        }
    }
}

struct FaceEnrollmentView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var authSession: AuthSession
    @State private var selfieImage: UIImage?
    @State private var showSelfieCamera = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 12)

                ZStack {
                    Circle()
                        .fill(AppTheme.primary.opacity(0.12))
                        .frame(width: 120, height: 120)
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 56))
                        .foregroundStyle(AppTheme.primary)
                }

                VStack(spacing: 8) {
                    Text("Register Your Face")
                        .font(.title2.bold())
                    Text("One-time setup for attendance verification")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                RoundedCard {
                    VStack(alignment: .leading, spacing: 14) {
                        enrollmentStep(number: 1, text: "Find good lighting and face the camera directly.")
                        enrollmentStep(number: 2, text: "Remove sunglasses or anything covering your face.")
                        enrollmentStep(number: 3, text: "Take a clear selfie — used for Start Work and End Work.")
                    }
                }

                PrimaryButton(title: isSubmitting ? "Saving…" : "Take Registration Selfie") {
                    showSelfieCamera = true
                }
                .disabled(isSubmitting)

                if let errorMessage {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Spacer(minLength: 24)
            }
            .padding()
        }
        .navigationTitle("Face Registration")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showSelfieCamera) {
            SelfieCameraView(image: $selfieImage)
        }
        .onChange(of: selfieImage) { _, image in
            guard let image else { return }
            Task { await submitEnrollment(image) }
            selfieImage = nil
        }
    }

    private func submitEnrollment(_ image: UIImage) async {
        guard let selfieJPEG = image.jpegData(compressionQuality: 0.85) else {
            errorMessage = "Unable to process selfie image."
            return
        }

        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            _ = try await container.authService.enrollFace(selfieJPEG: selfieJPEG)
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Face registration failed."
        } catch {
            errorMessage = "Face registration failed. Please try again."
        }
    }

    private func enrollmentStep(number: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(AppTheme.primary)
                .clipShape(Circle())
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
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
    @EnvironmentObject private var authSession: AuthSession
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter
    @State private var isLoggingOut = false

    var body: some View {
        VStack(spacing: 24) {
            if let user = authSession.currentUser {
                VStack(spacing: 8) {
                    Text(user.fullName)
                        .font(.title2.bold())
                    Text(user.email)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(user.role.displayName)
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(AppTheme.primary.opacity(0.12))
                        .clipShape(Capsule())
                }
            }

            PrimaryButton(title: isLoggingOut ? "Logging out..." : "Logout") {
                Task { await performLogout() }
            }
            .disabled(isLoggingOut)

            Spacer()
        }
        .padding()
        .navigationTitle("Profile")
    }

    private func performLogout() async {
        isLoggingOut = true
        defer { isLoggingOut = false }
        await container.authService.logout()
        router.reset()
    }
}

struct ManagerDashboardView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter
    @StateObject private var viewModel = ManagerDashboardViewModel()

    var body: some View {
        List {
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }

            Section("Executives") {
                if viewModel.isLoading && viewModel.executives.isEmpty {
                    ProgressView("Loading executives…")
                } else if viewModel.executives.isEmpty {
                    Text("No executives found.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.executives) { executive in
                        Button {
                            router.push(.managerExecutiveTrack(executive.id))
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(executive.fullName)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("\(executive.employeeId) · \(executive.isCheckedIn ? "Checked in" : "Checked out")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section {
                NavigationLink("Profile") {
                    ProfileView()
                }
            }
        }
        .navigationTitle("Manager Dashboard")
        .withLogoutToolbar()
        .task {
            await viewModel.load(using: container.managerService)
        }
        .refreshable {
            await viewModel.load(using: container.managerService)
        }
    }
}

@MainActor
final class ManagerDashboardViewModel: ObservableObject {
    @Published var executives: [ManagerExecutiveDTO] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func load(using managerService: ManagerServiceProtocol) async {
        isLoading = true
        defer { isLoading = false }
        do {
            executives = try await managerService.listExecutives()
            errorMessage = nil
        } catch {
            errorMessage = "Unable to load executives."
        }
    }
}

struct ManagerExecutiveTrackView: View {
    let executiveId: UUID
    @EnvironmentObject private var container: AppContainer
    @StateObject private var viewModel = ManagerExecutiveTrackViewModel()

    var body: some View {
        List {
            Section("Date Filter") {
                DatePicker(
                    "Activity date",
                    selection: $viewModel.selectedDate,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .onChange(of: viewModel.selectedDate) { _, _ in
                    Task { await viewModel.loadTrack(using: container.managerService, executiveId: executiveId) }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }

            if viewModel.isLoading {
                Section {
                    ProgressView("Loading activity…")
                }
            }

            if let track = viewModel.track {
                Section("Login / Logout") {
                    LabeledContent("Login time", value: formatDateTime(track.checkins.first?.checkinTime))
                    LabeledContent("Login place", value: track.checkins.first?.checkinPlace ?? "—")
                    LabeledContent("Logout time", value: formatDateTime(track.checkins.first?.checkoutTime))
                    LabeledContent("Logout place", value: track.checkins.first?.checkoutPlace ?? "—")
                }

                Section("Activity Timeline") {
                    if track.activities.isEmpty {
                        Text("No activity for this date.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(track.activities) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.activityType.replacingOccurrences(of: "_", with: " ").capitalized)
                                    .font(.subheadline.weight(.semibold))
                                Text(formatDateTime(item.occurredAt))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(item.placeName ?? "No place recorded")
                                    .font(.caption)
                            }
                        }
                    }
                }

                Section("Half-Hour Places on Route") {
                    let places = track.halfHourPlaces ?? []
                    if places.isEmpty {
                        Text("No half-hour places for this date.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(index + 1). \(place.placeName ?? "Unknown place")")
                                    .font(.subheadline.weight(.semibold))
                                Text("\(routeSourceLabel(place.source)) · \(formatDateTime(place.recordedAt))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(viewModel.track?.user.fullName ?? "Executive Track")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadTrack(using: container.managerService, executiveId: executiveId)
        }
    }

    private func formatDateTime(_ value: String?) -> String {
        guard let value, let date = AttendanceRecord.parseDate(value) else { return "—" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func routeSourceLabel(_ source: String) -> String {
        switch source {
        case "check_in": return "Login"
        case "check_out": return "Logout"
        case "track": return "Travel"
        default: return source.capitalized
        }
    }
}

@MainActor
final class ManagerExecutiveTrackViewModel: ObservableObject {
    @Published var selectedDate = Date()
    @Published var track: ManagerTrackDTO?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    func loadTrack(using managerService: ManagerServiceProtocol, executiveId: UUID) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let onDate = dayFormatter.string(from: selectedDate)
            track = try await managerService.getUserTrack(userId: executiveId, onDate: onDate)
            errorMessage = nil
        } catch {
            errorMessage = "Unable to load executive activity."
        }
    }
}

struct SuperAdminDashboardView: View {
    var body: some View {
        ManagerDashboardView()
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
