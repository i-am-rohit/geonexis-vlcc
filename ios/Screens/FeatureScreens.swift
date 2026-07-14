import SwiftUI
import AVFoundation
import CoreLocation
import PhotosUI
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
            let safeWidth = max(width.isFinite ? width : 1, 1)
            let safeHeight = max(height.isFinite ? height : 1, 1)
            self.width = safeWidth
            self.height = safeHeight
            self.compact = safeHeight < 760
            let rawHorizontalPadding = max(16, safeWidth * 0.05)
            self.horizontalPadding = min(rawHorizontalPadding, max(0, (safeWidth - 1) / 2))
            self.contentWidth = max(1, safeWidth - (self.horizontalPadding * 2))
            self.logoTopPadding = compact ? 8 : 12
            self.logoSize = compact ? 150 : 180
            self.textLogoWidth = min(compact ? 260 : 320, self.contentWidth)
            self.cardRadius = compact ? 14 : 16
            self.sectionSpacing = compact ? 8 : 10
            self.fieldVerticalPadding = compact ? 11 : 13
            self.buttonVerticalPadding = compact ? 12 : 14
            let rawScale = min(1.0, safeHeight / (compact ? 760.0 : 860.0))
            self.contentScale = rawScale.isFinite && rawScale > 0 ? rawScale : 1.0
        }

        var isValid: Bool {
            width > 32 && height > 32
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
            if layout.isValid {
                loginContent(layout: layout, safeTop: proxy.safeAreaInsets.top, safeBottom: proxy.safeAreaInsets.bottom)
            } else {
                Color.clear
            }
        }
    }

    @ViewBuilder
    private func loginContent(layout: Layout, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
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
                    .padding(.top, max(0, safeTop - 40))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                    // Container 2 — form pinned to bottom (above home indicator)
                    contentContainer(layout: layout)
                        .frame(maxWidth: .infinity,
                               maxHeight: .infinity,
                               alignment: .bottom)
                        .padding(.bottom, max(0, safeBottom) + (layout.compact ? 2 : 4))
                        .offset(y: 40)      // Move form downward

                }
                .scaleEffect(layout.contentScale, anchor: .top)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, layout.horizontalPadding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Container 1: Logos
    /// Top branding block — `geonexisLogo` + `textLogo`, centered horizontally.
    private func logoContainer(layout: Layout) -> some View {
        VStack(spacing: layout.compact ? -8 : -10) {
            Image("geonexisLogo")
                .resizable()
                .scaledToFit()
                .frame(width: max(1, layout.logoSize), height: max(1, layout.logoSize))

            Image("textLogo")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: max(1, layout.textLogoWidth))
        }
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

            inputField(
                placeholder: "Email",
                text: $viewModel.email,
                icon: "envelope",
                corner: layout.cardRadius,
                verticalPadding: layout.fieldVerticalPadding
            )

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

            // Sign In — role comes from the backend after email/password auth.
            Button {
                viewModel.submitLogin()
            } label: {
                Text(viewModel.isLoading ? "Signing In..." : "Sign In")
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
            .disabled(viewModel.isLoading)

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
        .frame(maxWidth: .infinity)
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
    struct AttendanceMonthRow: Identifiable {
        let id: String
        let date: Date
        let startTime: Date?
        let endTime: Date?
        let totalSeconds: Int?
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
    @Published var datePreset: DateRangePreset = .currentMonth
    @Published var customFromDate = Calendar.current.date(
        from: Calendar.current.dateComponents([.year, .month], from: Date())
    ) ?? Date()
    @Published var customToDate = Date()

    private let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// One row per day in the selected range — missing attendance shows "-" for times/total.
    var monthDisplayRows: [AttendanceMonthRow] {
        let bounds = displayDateBounds()
        return Self.dates(from: bounds.start, through: bounds.end).map { date in
            let entry = recordForDay(date)
            return AttendanceMonthRow(
                id: dayFormatter.string(from: date),
                date: date,
                startTime: entry?.start,
                endTime: entry?.end,
                totalSeconds: entry?.total
            )
        }
    }

    var sectionTitle: String {
        switch datePreset {
        case .currentMonth:
            let formatter = DateFormatter()
            formatter.dateFormat = "MMMM yyyy"
            return formatter.string(from: Date())
        case .previousMonth:
            let calendar = Calendar.current
            let thisMonthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: Date())) ?? Date()
            let previousMonthEnd = calendar.date(byAdding: .day, value: -1, to: thisMonthStart) ?? Date()
            let formatter = DateFormatter()
            formatter.dateFormat = "MMMM yyyy"
            return formatter.string(from: previousMonthEnd)
        case .custom:
            return "Custom Range"
        }
    }

    func load(using attendanceService: AttendanceServiceProtocol) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let range = dateRange()
        let dayCount = max(1, Self.dates(from: displayDateBounds().start, through: displayDateBounds().end).count)
        let fetchLimit = min(max(dayCount, 31), 100)

        do {
            async let todayTask = attendanceService.getToday()
            async let historyTask = attendanceService.getHistory(
                limit: fetchLimit,
                fromDate: range.from,
                toDate: range.to
            )
            let (today, history) = try await (todayTask, historyTask)
            todayRecord = today
            records = history
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to load attendance history."
        } catch {
            errorMessage = "Unable to load attendance history."
        }
    }

    private func displayDateBounds() -> (start: Date, end: Date) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        switch datePreset {
        case .currentMonth:
            let start = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
            return (start, today)
        case .previousMonth:
            let thisMonthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
            let end = calendar.date(byAdding: .day, value: -1, to: thisMonthStart) ?? today
            let start = calendar.date(from: calendar.dateComponents([.year, .month], from: end)) ?? end
            return (start, end)
        case .custom:
            let from = calendar.startOfDay(for: min(customFromDate, customToDate))
            let to = calendar.startOfDay(for: max(customFromDate, customToDate))
            return (from, min(to, today))
        }
    }

    private func dateRange() -> (from: String?, to: String?) {
        let bounds = displayDateBounds()
        return (dayFormatter.string(from: bounds.start), dayFormatter.string(from: bounds.end))
    }

    private func recordForDay(_ date: Date) -> (start: Date?, end: Date?, total: Int?)? {
        let calendar = Calendar.current
        if let today = todayRecord, today.status != .notCheckedIn,
           calendar.isDate(date, inSameDayAs: Date()) {
            return (today.loginTime, today.logoutTime, today.totalWorkingSeconds)
        }
        if let item = records.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            return (item.checkinTime, item.checkoutTime, item.totalWorkingSeconds)
        }
        return nil
    }

    private static func dates(from start: Date, through end: Date) -> [Date] {
        let calendar = Calendar.current
        var dates: [Date] = []
        var cursor = calendar.startOfDay(for: start)
        let endDay = calendar.startOfDay(for: end)
        while cursor <= endDay {
            dates.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return dates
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
    @Published var processingMessage = "Processing..."
    @Published var errorMessage: String?

    private let attendanceService: AttendanceServiceProtocol
    private var timer: Timer?
    private var locationTrackTimer: Timer?
    private var lastAutoTrackedCheckinTime: Date?
    private let geocoder = CLGeocoder()
    private let locationResolver = LocationResolver()
    private let workSessionTracker = WorkSessionLocationTracker()
    private var isTrackingLocation = false
    private var prefetchedLocation: CLLocation?
    private var locationPrefetchTask: Task<Void, Never>?

    init(attendanceService: AttendanceServiceProtocol) {
        self.attendanceService = attendanceService
    }

    deinit {
        timer?.invalidate()
        locationTrackTimer?.invalidate()
    }

    func syncPendingLocationsIfNeeded() async {
        await flushPendingLocationQueue()
    }

    func prefetchLocation() {
        locationPrefetchTask?.cancel()
        locationPrefetchTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let location = try? await self.locationResolver.resolveCurrentLocation(timeout: 10)
            self.prefetchedLocation = location
        }
    }

    func beginProcessingCheckout(_ isCheckout: Bool) {
        isLoading = true
        processingMessage = isCheckout ? "Processing check-out..." : "Processing check-in..."
    }

    func loadToday() async {
        isLoading = true
        defer { isLoading = false }
        do {
            record = try await attendanceService.getToday()
            await flushPendingLocationQueue()
            configureTimer()
            configureLocationTracking()
        } catch {
            errorMessage = "Unable to load attendance."
        }
    }

    func startWork(with selfie: UIImage) async {
        guard let selfieJPEG = SelfieImageEncoder.jpegData(from: selfie) else {
            isLoading = false
            errorMessage = "Unable to process selfie image."
            return
        }

        try? await Task.sleep(nanoseconds: 400_000_000)

        isLoading = true
        processingMessage = "Verifying photo and location..."
        defer {
            isLoading = false
            processingMessage = "Processing..."
        }
        do {
            let location = try await resolveLocationForAttendance()
            processingMessage = "Submitting check-in..."
            let address = await reverseGeocode(location: location)
            record = try await attendanceService.checkIn(
                selfieJPEG: selfieJPEG,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                address: address
            )
            configureTimer()
            configureLocationTracking()
        } catch let error as LocationResolverError {
            errorMessage = error.errorDescription
        } catch let error as APIClientError {
            errorMessage = FaceAuthErrorMapper.message(for: error) ?? error.userMessage ?? "Check-in failed. Please try again."
        } catch {
            errorMessage = "Check-in failed. Please allow camera/location permissions and try again."
        }
    }

    func endWork(with selfie: UIImage) async {
        workSessionTracker.stop()

        guard let selfieJPEG = SelfieImageEncoder.jpegData(from: selfie) else {
            isLoading = false
            errorMessage = "Unable to process selfie image."
            return
        }

        try? await Task.sleep(nanoseconds: 400_000_000)

        isLoading = true
        processingMessage = "Verifying photo and location..."
        defer {
            isLoading = false
            processingMessage = "Processing..."
        }
        do {
            let location = try await resolveLocationForAttendance(preferCached: true)
            processingMessage = "Submitting check-out..."
            let address = await reverseGeocode(location: location)
            record = try await attendanceService.checkOut(
                selfieJPEG: selfieJPEG,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                address: address
            )
            configureTimer()
            configureLocationTracking()
        } catch let error as LocationResolverError {
            errorMessage = error.errorDescription
        } catch let error as APIClientError {
            errorMessage = FaceAuthErrorMapper.message(for: error) ?? error.userMessage ?? "Checkout failed. Please try again."
        } catch {
            errorMessage = "Checkout failed. Please allow camera/location permissions and try again."
        }
    }

    private func resolveLocationForAttendance(preferCached: Bool = false) async throws -> CLLocation {
        if let prefetchedLocation {
            self.prefetchedLocation = nil
            return prefetchedLocation
        }
        if preferCached, let cached = workSessionTracker.consumeLastKnownLocation() {
            return cached
        }
        if preferCached {
            workSessionTracker.stop()
        }
        return try await locationResolver.resolveCurrentLocation(timeout: preferCached ? 8 : 12)
    }

    private func reverseGeocode(location: CLLocation) async -> String {
        let fallback = String(
            format: "Location %.4f, %.4f",
            location.coordinate.latitude,
            location.coordinate.longitude
        )

        return await withTaskGroup(of: String?.self) { group in
            group.addTask { [geocoder] in
                do {
                    let placemarks = try await geocoder.reverseGeocodeLocation(location)
                    guard let place = placemarks.first else { return nil }
                    let parts = [place.name, place.locality, place.administrativeArea].compactMap { $0 }
                    return parts.isEmpty ? nil : parts.joined(separator: ", ")
                } catch {
                    return nil
                }
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                return nil
            }

            for await result in group {
                if let address = result {
                    group.cancelAll()
                    return address
                }
            }
            return fallback
        }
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
            workSessionTracker.stop()
            return
        }

        if let checkinTime = record.loginTime, lastAutoTrackedCheckinTime != checkinTime {
            lastAutoTrackedCheckinTime = checkinTime
            Task { @MainActor [weak self] in
                await self?.captureRoutePlace()
            }
        }

        workSessionTracker.start { [weak self] location in
            guard let self else { return }
            Task { @MainActor in
                await self.uploadRoutePlace(location: location)
            }
        }
    }

    private func uploadRoutePlace(location: CLLocation) async {
        guard record.status == .checkedIn, !isTrackingLocation else { return }
        isTrackingLocation = true
        defer { isTrackingLocation = false }
        do {
            let address = await reverseGeocode(location: location)
            _ = try await attendanceService.trackLocation(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                address: address
            )
        } catch {
            let address = await reverseGeocode(location: location)
            LocationTrackQueue.enqueue(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                address: address
            )
        }
    }

    private func captureRoutePlace() async {
        guard record.status == .checkedIn, !isTrackingLocation else { return }
        isTrackingLocation = true
        defer { isTrackingLocation = false }
        do {
            let location = try await locationResolver.resolveCurrentLocation()
            await uploadRoutePlace(location: location)
        } catch {
            // Silent — queued on next successful capture.
        }
    }

    private func flushPendingLocationQueue() async {
        let pending = LocationTrackQueue.all()
        guard !pending.isEmpty, record.status == .checkedIn else { return }
        var synced: Set<UUID> = []
        for item in pending {
            do {
                _ = try await attendanceService.trackLocation(
                    latitude: item.latitude,
                    longitude: item.longitude,
                    address: item.address
                )
                synced.insert(item.id)
            } catch {
                break
            }
        }
        if !synced.isEmpty {
            LocationTrackQueue.remove(ids: synced)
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
        HStack(alignment: .center, spacing: 14) {
            if let user = authSession.currentUser {
                ProfileAvatarView(
                    photoURL: user.profilePhotoURL,
                    name: user.fullName,
                    employeeId: user.employeeId,
                    size: 52
                )
            }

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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func refreshTodayStatus() async {
        todayRecord = try? await container.attendanceService.getToday()
    }

    private func statusLabel(for card: ExecutiveDashboardCard) -> String? {
        if card.id == "start-work" {
            switch todayRecord?.status ?? .notCheckedIn {
            case .notCheckedIn: return "Not checked in"
            case .checkedIn: return "Checked in"
            case .completed: return "Done"
            }
        }
        switch card.moduleStatus {
        case .available:
            return nil
        case .partial:
            return card.moduleStatus.rawValue
        case .comingSoon:
            return card.moduleStatus.rawValue
        }
    }

    private func statusColor(for card: ExecutiveDashboardCard) -> Color {
        if card.id == "start-work" {
            switch todayRecord?.status ?? .notCheckedIn {
            case .notCheckedIn: return .orange
            case .checkedIn: return .green
            case .completed: return AppTheme.primary
            }
        }
        switch card.moduleStatus {
        case .available: return .secondary
        case .partial: return .orange
        case .comingSoon: return .secondary
        }
    }
}

final class LocationResolver: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocation, Error>?
    private var authorizationContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
    private var timeoutTask: Task<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    @MainActor
    func resolveCurrentLocation(timeout seconds: TimeInterval = 12) async throws -> CLLocation {
        var status = manager.authorizationStatus
        if status == .notDetermined {
            status = await requestAuthorization()
        }
        if status == .denied || status == .restricted {
            throw LocationResolverError.permissionDenied
        }

        return try await withCheckedThrowingContinuation { continuation in
            locationContinuation = continuation
            manager.requestLocation()

            timeoutTask?.cancel()
            timeoutTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.finishLocation(with: .failure(LocationResolverError.timedOut))
            }
        }
    }

    @MainActor
    private func requestAuthorization() async -> CLAuthorizationStatus {
        await withCheckedContinuation { continuation in
            authorizationContinuation = continuation
            manager.requestWhenInUseAuthorization()
        }
    }

    @MainActor
    private func finishLocation(with result: Result<CLLocation, Error>) {
        timeoutTask?.cancel()
        timeoutTask = nil
        guard let continuation = locationContinuation else { return }
        locationContinuation = nil
        switch result {
        case .success(let location):
            continuation.resume(returning: location)
        case .failure(let error):
            continuation.resume(throwing: error)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard manager.authorizationStatus != .notDetermined else { return }
            authorizationContinuation?.resume(returning: manager.authorizationStatus)
            authorizationContinuation = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard let location = locations.last else {
                finishLocation(with: .failure(LocationResolverError.unavailable))
                return
            }
            finishLocation(with: .success(location))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            finishLocation(with: .failure(error))
        }
    }
}

enum LocationResolverError: LocalizedError {
    case permissionDenied
    case timedOut
    case unavailable

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Location permission is required for attendance. Enable it in Settings."
        case .timedOut:
            return "Unable to get your location in time. Move to an open area and try again."
        case .unavailable:
            return "Current location is unavailable. Try again in a moment."
        }
    }
}

struct SelfieCameraView: View {
    @Binding var image: UIImage?
    var captureHint: String = "Take a clear selfie"
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if FrontCameraCaptureController.isFrontCameraAvailable {
                FrontCameraCaptureController(
                    image: $image,
                    captureHint: captureHint,
                    onCancel: { dismiss() }
                )
                .ignoresSafeArea()
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("Front camera is not available on this device.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    Button("Close") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
            }
        }
        // Parent views dismiss the cover when `image` is set (avoids cancel/submit race).
        .onAppear {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

/// Front-facing selfie capture only — avoids UIImagePickerController probing rear/triple cameras.
private struct FrontCameraCaptureController: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    var captureHint: String = "Take a clear selfie"
    let onCancel: () -> Void

    static var isFrontCameraAvailable: Bool {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil
    }

    func makeUIViewController(context: Context) -> FrontCameraViewController {
        FrontCameraViewController(
            onCapture: { captured in
                image = captured
            },
            onCancel: onCancel,
            captureHint: captureHint
        )
    }

    func updateUIViewController(_ uiViewController: FrontCameraViewController, context: Context) {}
}

private final class FrontCameraViewController: UIViewController, AVCapturePhotoCaptureDelegate {
    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.geonexis.front-camera.session")
    private let photoOutput = AVCapturePhotoOutput()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let onCapture: (UIImage?) -> Void
    private let onCancel: () -> Void
    private let captureHint: String
    private var isConfigured = false
    private var hasStarted = false
    private var didFinishCapture = false
    private var lastRecoveryAttempt = Date.distantPast
    private var interruptionObserver: NSObjectProtocol?
    private var runtimeErrorObserver: NSObjectProtocol?

    init(onCapture: @escaping (UIImage?) -> Void, onCancel: @escaping () -> Void, captureHint: String = "Take a clear selfie") {
        self.onCapture = onCapture
        self.onCancel = onCancel
        self.captureHint = captureHint
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupControls()
        observeSessionNotifications()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasStarted else { return }
        hasStarted = true
        sessionQueue.async { [weak self] in
            self?.prepareAudioForCamera()
            self?.configureSessionIfNeeded()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                self?.sessionQueue.async {
                    self?.startSessionIfNeeded()
                }
            }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        hasStarted = false
        sessionQueue.async { [weak self] in
            self?.stopSessionIfNeeded()
        }
    }

    deinit {
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        if let runtimeErrorObserver {
            NotificationCenter.default.removeObserver(runtimeErrorObserver)
        }
        sessionQueue.async { [session] in
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private func prepareAudioForCamera() {
        let audioSession = AVAudioSession.sharedInstance()
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
        try? audioSession.setCategory(.playAndRecord, mode: .videoRecording, options: [.defaultToSpeaker])
        try? audioSession.setActive(true)
    }

    private func configureSessionIfNeeded() {
        guard !isConfigured else { return }

        session.beginConfiguration()
        session.automaticallyConfiguresApplicationAudioSession = false

        for input in session.inputs {
            session.removeInput(input)
        }
        for output in session.outputs {
            session.removeOutput(output)
        }

        if session.canSetSessionPreset(.medium) {
            session.sessionPreset = .medium
        } else if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        } else {
            session.sessionPreset = .photo
        }

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            session.commitConfiguration()
            DispatchQueue.main.async { [weak self] in self?.onCancel() }
            return
        }

        do {
            try device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            device.unlockForConfiguration()

            let input = try AVCaptureDeviceInput(device: device)
            guard session.canAddInput(input) else {
                session.commitConfiguration()
                DispatchQueue.main.async { [weak self] in self?.onCancel() }
                return
            }
            session.addInput(input)

            guard session.canAddOutput(photoOutput) else {
                session.commitConfiguration()
                DispatchQueue.main.async { [weak self] in self?.onCancel() }
                return
            }
            session.addOutput(photoOutput)
            if let connection = photoOutput.connection(with: .video) {
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = true
                }
            }

            session.commitConfiguration()
            isConfigured = true

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.previewLayer == nil {
                    let layer = AVCaptureVideoPreviewLayer(session: self.session)
                    layer.videoGravity = .resizeAspectFill
                    layer.frame = self.view.bounds
                    self.view.layer.insertSublayer(layer, at: 0)
                    self.previewLayer = layer
                }
            }
        } catch {
            session.commitConfiguration()
            DispatchQueue.main.async { [weak self] in self?.onCancel() }
        }
    }

    private func setupControls() {
        let cancelButton = UIButton(type: .system)
        cancelButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        cancelButton.tintColor = .white
        cancelButton.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        cancelButton.layer.cornerRadius = 18
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        view.addSubview(cancelButton)

        let captureButton = UIButton(type: .custom)
        captureButton.translatesAutoresizingMaskIntoConstraints = false
        captureButton.backgroundColor = .white
        captureButton.layer.cornerRadius = 34
        captureButton.layer.borderWidth = 4
        captureButton.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        captureButton.addTarget(self, action: #selector(captureTapped), for: .touchUpInside)
        view.addSubview(captureButton)

        let hintLabel = UILabel()
        hintLabel.text = captureHint
        hintLabel.textColor = .white
        hintLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hintLabel)

        NSLayoutConstraint.activate([
            cancelButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            cancelButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            cancelButton.widthAnchor.constraint(equalToConstant: 36),
            cancelButton.heightAnchor.constraint(equalToConstant: 36),

            captureButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            captureButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -28),
            captureButton.widthAnchor.constraint(equalToConstant: 68),
            captureButton.heightAnchor.constraint(equalToConstant: 68),

            hintLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hintLabel.bottomAnchor.constraint(equalTo: captureButton.topAnchor, constant: -14),
        ])
    }

    private func observeSessionNotifications() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: .AVCaptureSessionWasInterrupted,
            object: session,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            self.sessionQueue.async {
                self.stopSessionIfNeeded()
            }
            _ = notification
        }

        runtimeErrorObserver = NotificationCenter.default.addObserver(
            forName: .AVCaptureSessionRuntimeError,
            object: session,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            let now = Date()
            guard now.timeIntervalSince(self.lastRecoveryAttempt) > 2 else { return }
            self.lastRecoveryAttempt = now

            let shouldReset = (notification.userInfo?[AVCaptureSessionErrorKey] as? AVError)?.code == .mediaServicesWereReset
            self.sessionQueue.async {
                self.stopSessionIfNeeded()
                if shouldReset {
                    self.isConfigured = false
                }
                self.prepareAudioForCamera()
                self.configureSessionIfNeeded()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    self.sessionQueue.async {
                        self.startSessionIfNeeded()
                    }
                }
            }
        }
    }

    private func startSessionIfNeeded() {
        guard isConfigured, !session.isRunning else { return }
        session.startRunning()
    }

    private func stopSessionIfNeeded() {
        guard session.isRunning else { return }
        session.stopRunning()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    @objc private func cancelTapped() {
        sessionQueue.async { [weak self] in
            self?.stopSessionIfNeeded()
        }
        onCancel()
    }

    @objc private func captureTapped() {
        guard !didFinishCapture else { return }
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning, !self.didFinishCapture else { return }
            let settings: AVCapturePhotoSettings
            if self.photoOutput.availablePhotoCodecTypes.contains(.jpeg) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            } else {
                settings = AVCapturePhotoSettings()
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        // Keep camera open on transient capture failures so login face step is not cancelled.
        if error != nil {
            return
        }

        guard let data = photo.fileDataRepresentation(), var image = UIImage(data: data) else {
            return
        }

        image = SelfieImageEncoder.mirroredForFrontCamera(image)
        didFinishCapture = true

        // Turn camera off immediately after capture (don't wait for sheet dismiss).
        sessionQueue.async { [weak self] in
            self?.stopSessionIfNeeded()
        }

        DispatchQueue.main.async { [weak self] in
            self?.onCapture(image)
        }
    }
}

struct FaceEnrollmentView: View {
    var body: some View {
        ExecutiveOnboardingView()
    }
}

struct ExecutiveOnboardingView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var authSession: AuthSession

    @State private var fullName = ""
    @State private var phone = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                onboardingHeader
                detailsStep

                if let errorMessage {
                    errorBanner(errorMessage)
                }

                Spacer(minLength: 24)
            }
            .padding()
        }
        .navigationTitle("Account Setup")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            fullName = authSession.currentUser?.fullName ?? ""
            phone = authSession.currentUser?.phone ?? ""
        }
    }

    private var onboardingHeader: some View {
        VStack(spacing: 10) {
            if let user = authSession.currentUser {
                ProfileAvatarView(
                    photoURL: user.profilePhotoURL,
                    name: user.fullName,
                    employeeId: user.employeeId,
                    size: 96
                )
            }

            Text("Complete Your Profile")
                .font(.title2.bold())

            Text("Confirm your name and phone number. Your login photo is captured once at sign-in.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var detailsStep: some View {
        VStack(spacing: 16) {
            RoundedCard {
                VStack(alignment: .leading, spacing: 14) {
                    if let employeeId = authSession.currentUser?.employeeId {
                        readOnlyField(title: "Employee ID", value: employeeId)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Full Name")
                            .font(.subheadline.weight(.semibold))
                        TextField("Your name", text: $fullName)
                            .textInputAutocapitalization(.words)
                            .padding(12)
                            .background(Color(.tertiarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Phone Number")
                            .font(.subheadline.weight(.semibold))
                        TextField("10-digit mobile number", text: $phone)
                            .keyboardType(.phonePad)
                            .padding(12)
                            .background(Color(.tertiarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }

            PrimaryButton(title: isSubmitting ? "Saving…" : "Save and Continue") {
                Task { await saveDetails() }
            }
            .disabled(isSubmitting || fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func saveDetails() async {
        let trimmedName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedPhone.isEmpty else {
            errorMessage = "Enter your name and phone number."
            return
        }

        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            _ = try await container.authService.updateProfile(fullName: trimmedName, phone: trimmedPhone)
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to save your details."
        } catch {
            errorMessage = "Unable to save your details. Please try again."
        }
    }

    private func readOnlyField(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(value)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(.tertiarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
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

struct ProfileAvatarView: View {
    let photoURL: String?
    let name: String
    var employeeId: String? = nil
    var size: CGFloat = 72

    @State private var faceImage: UIImage?

    var body: some View {
        Group {
            if let faceImage {
                Image(uiImage: faceImage)
                    .resizable()
                    .scaledToFill()
            } else {
                initialsView
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(AppTheme.primary.opacity(0.2), lineWidth: 1))
        .onAppear { loadCachedFace() }
        .task(id: taskKey) { await loadRemoteFace() }
    }

    private var taskKey: String {
        "\(employeeId ?? "")|\(photoURL ?? "")"
    }

    private func loadCachedFace() {
        guard faceImage == nil, let employeeId else { return }
        faceImage = ProfilePhotoStore.load(employeeId: employeeId)
    }

    private func loadRemoteFace() async {
        if faceImage == nil, let employeeId {
            faceImage = ProfilePhotoStore.load(employeeId: employeeId)
        }
        guard let url = APIClient.mediaURL(for: photoURL) else { return }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200 ... 299).contains(http.statusCode) else {
                return
            }
            guard let image = UIImage(data: data) else { return }
            await MainActor.run { faceImage = image }
            if let employeeId {
                ProfilePhotoStore.save(employeeId: employeeId, jpegData: data)
            }
        } catch {
            // Keep cached face or initials fallback.
        }
    }

    private var initialsView: some View {
        ZStack {
            Circle()
                .fill(AppTheme.primary.opacity(0.12))
            Text(initials)
                .font(.system(size: size * 0.34, weight: .bold))
                .foregroundStyle(AppTheme.primary)
        }
    }

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }
        return letters.isEmpty ? "?" : letters.joined().uppercased()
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
    @EnvironmentObject private var container: AppContainer

    var body: some View {
        CustomerListContent(meetingService: container.meetingService)
    }
}

struct CreateCustomerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: ExecutiveMeetingsViewModel
    var onCreated: (CustomerDTO) -> Void

    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var address = ""
    @State private var city = ""
    @State private var state = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Customer Details") {
                    TextField("Company / Customer Name", text: $name)
                        .textInputAutocapitalization(.words)
                    TextField("Phone", text: $phone)
                        .keyboardType(.phonePad)
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                }

                Section("Location") {
                    TextField("Address", text: $address)
                    TextField("City", text: $city)
                    TextField("State", text: $state)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red).font(.footnote)
                    }
                }
            }
            .navigationTitle("New Customer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSaving ? "Saving..." : "Save") {
                        Task { await saveCustomer() }
                    }
                    .disabled(isSaving || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func saveCustomer() async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = "Customer name is required."
            return
        }

        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            let customer = try await viewModel.createCustomer(
                name: trimmedName,
                phone: phone.trimmingCharacters(in: .whitespacesAndNewlines),
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                address: address.trimmingCharacters(in: .whitespacesAndNewlines),
                city: city.trimmingCharacters(in: .whitespacesAndNewlines),
                state: state.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            onCreated(customer)
            dismiss()
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to create customer."
        } catch {
            errorMessage = "Unable to create customer. Please try again."
        }
    }
}

private struct CustomerListContent: View {
    @StateObject private var viewModel: ExecutiveMeetingsViewModel
    private let meetingService: MeetingServiceProtocol
    @State private var showCreateCustomer = false
    @State private var createdCustomer: CustomerDTO?

    init(meetingService: MeetingServiceProtocol) {
        self.meetingService = meetingService
        _viewModel = StateObject(wrappedValue: ExecutiveMeetingsViewModel(meetingService: meetingService))
    }

    var body: some View {
        List {
            if let error = viewModel.errorMessage {
                Text(error).foregroundStyle(.red)
            }
            if viewModel.isLoading && viewModel.customers.isEmpty {
                ProgressView("Loading customers...")
            }
            ForEach(viewModel.customers) { customer in
                NavigationLink {
                    MeetingSessionView(customer: customer, meetingService: meetingService)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(customer.name).font(.headline)
                        Text(customer.customerCode).font(.caption).foregroundStyle(.secondary)
                        if let phone = customer.phone, !phone.isEmpty {
                            Text(phone).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Customers")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showCreateCustomer = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add customer")
            }
        }
        .sheet(isPresented: $showCreateCustomer) {
            CreateCustomerView(viewModel: viewModel) { customer in
                createdCustomer = customer
            }
        }
        .navigationDestination(item: $createdCustomer) { customer in
            MeetingSessionView(customer: customer, meetingService: meetingService)
        }
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
    }
}

struct MeetingSessionView: View {
    @StateObject private var holder: MeetingSessionHolder

    init(customer: CustomerDTO? = nil, meetingService: MeetingServiceProtocol) {
        _holder = StateObject(wrappedValue: MeetingSessionHolder(customer: customer, meetingService: meetingService))
    }

    var body: some View {
        MeetingSessionContent(
            viewModel: holder.viewModel,
            speechService: holder.speechService
        )
        .navigationTitle(holder.viewModel.sessionTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            // Stop mic/chunk timers if user navigates away mid-session.
            holder.speechService.stopStreaming()
        }
    }
}

/// Observes view model + speech service so Start/End/transcript UI update live.
private struct MeetingSessionContent: View {
    @ObservedObject var viewModel: MeetingViewModel
    @ObservedObject var speechService: SpeechRecognitionService
    @State private var manualNotes = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if viewModel.activeMeeting == nil, viewModel.completedMeeting == nil {
                    RoundedCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Customer Name")
                                .font(.subheadline.weight(.semibold))
                            TextField("Enter customer / company name", text: $viewModel.customerName)
                                .textInputAutocapitalization(.words)
                                .autocorrectionDisabled()
                                .padding(12)
                                .background(Color(.secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            Text("Required before starting the meeting.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let meeting = viewModel.activeMeeting {
                    RoundedCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Meeting in progress", systemImage: "clock.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.primary)
                            if let startTime = meeting.startTime {
                                Text("Started: \(meeting.meetingDate) \(startTime) UTC")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if speechService.isRecording {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 10, height: 10)
                        Text(
                            speechService.isTranscribing
                                ? "Recording — transcribing..."
                                : "Recording — speak clearly near the phone"
                        )
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                    }
                }

                RoundedCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Live Transcript")
                            .font(.subheadline.weight(.semibold))
                        Text(speechService.liveTranscript.isEmpty ? "Your words will appear here as you speak." : speechService.liveTranscript)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                }

                RoundedCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Additional Notes (optional)")
                            .font(.subheadline.weight(.semibold))
                        TextEditor(text: $manualNotes)
                            .frame(minHeight: 90)
                            .onChange(of: manualNotes) { _, value in
                                viewModel.updateManualNotes(value)
                            }
                    }
                }

                if let speechError = speechService.lastErrorMessage {
                    Text(speechError)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }

                if let completed = viewModel.completedMeeting {
                    RoundedCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Meeting saved and sent to your manager", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            if let startTime = completed.startTime {
                                Text("Start: \(completed.meetingDate) \(startTime) UTC")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if let endTime = completed.endTime {
                                Text("End: \(completed.meetingDate) \(endTime) UTC")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if let duration = completed.durationSeconds {
                                Text("Duration: \(formatDuration(duration))")
                                    .font(.subheadline)
                            }
                            if let notes = completed.transcript?.transcriptText {
                                Text(notes)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(6)
                            }
                        }
                    }

                    PrimaryButton(title: "Start Another Meeting") {
                        manualNotes = ""
                        viewModel.resetSession()
                    }
                }

                if let error = viewModel.errorMessage {
                    Text(error).foregroundStyle(.red).font(.footnote)
                }

                if viewModel.completedMeeting == nil {
                    if viewModel.activeMeeting == nil {
                        PrimaryButton(title: viewModel.isLoading ? "Starting..." : "Start Meeting") {
                            Task { await viewModel.startMeeting() }
                        }
                        .disabled(viewModel.isLoading || !viewModel.canStartMeeting)
                    } else {
                        PrimaryButton(title: viewModel.isLoading ? "Sending..." : "End Meeting & Send") {
                            viewModel.updateManualNotes(manualNotes)
                            Task { await viewModel.endMeeting() }
                        }
                        .disabled(viewModel.isLoading)
                    }
                }
            }
            .padding()
        }
    }

    private func formatDuration(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}

struct MeetingView: View {
    var body: some View {
        Text("Open Meetings from the executive dashboard.")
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
        ScrollView {
            VStack(spacing: 24) {
                if let user = authSession.currentUser {
                    VStack(spacing: 12) {
                        ProfileAvatarView(
                            photoURL: user.profilePhotoURL,
                            name: user.fullName,
                            employeeId: user.employeeId,
                            size: 112
                        )

                        Text(user.fullName)
                            .font(.title2.bold())
                        Text(user.email)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let phone = user.phone, !phone.isEmpty {
                            Text(phone)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Text("Employee ID: \(user.employeeId)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(user.role.displayName)
                            .font(.caption)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(AppTheme.primary.opacity(0.12))
                            .clipShape(Capsule())

                        if user.role == .executive {
                            Text("Your login photo is set once at sign-in and cannot be changed.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.top, 4)
                        }
                    }
                }

                PrimaryButton(title: isLoggingOut ? "Logging out..." : "Logout") {
                    Task { await performLogout() }
                }
                .disabled(isLoggingOut)
            }
            .padding()
        }
        .navigationTitle("Employee Profile")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func performLogout() async {
        isLoggingOut = true
        defer { isLoggingOut = false }
        await container.authService.logout()
        router.reset()
    }
}

struct ManagerDashboardView: View {
    @EnvironmentObject private var authSession: AuthSession
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter
    @StateObject private var viewModel = ManagerDashboardViewModel()

    private var isSuperAdmin: Bool { authSession.currentUser?.role == .superAdmin }
    private var isManager: Bool { authSession.currentUser?.role == .manager }

    var body: some View {
        List {
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }

            Section {
                HStack {
                    statCard(title: isManager ? "Assigned" : "Executives", value: "\(viewModel.executiveCount)")
                    statCard(title: "Active", value: "\(viewModel.activeExecutiveCount)")
                    if isSuperAdmin {
                        statCard(title: "Managers", value: "\(viewModel.managerCount)")
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if isSuperAdmin {
                Section {
                    Picker("Directory", selection: $viewModel.directoryTab) {
                        Text("Executives (\(viewModel.executiveCount))").tag(ManagerDirectoryTab.executives)
                        Text("Managers (\(viewModel.managerCount))").tag(ManagerDirectoryTab.managers)
                    }
                    .pickerStyle(.segmented)
                }
            }

            if isSuperAdmin {
                Section {
                    TextField("Search by name, email, place...", text: $viewModel.searchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }

            Section(isManager ? "Assigned Executives" : viewModel.directoryTab == .executives ? "Executives" : "Managers") {
                if viewModel.isLoading && viewModel.visibleUsers.isEmpty {
                    ProgressView(isManager ? "Loading your team…" : "Loading directory…")
                } else if viewModel.visibleUsers.isEmpty {
                    Text(isManager
                         ? "No executives assigned to you yet."
                         : viewModel.directoryTab == .executives
                            ? "No executives found."
                            : "No managers found.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.visibleUsers) { user in
                        if user.isExecutive {
                            Button {
                                router.push(.managerExecutiveTrack(user.id))
                            } label: {
                                executiveRow(user)
                            }
                        } else {
                            managerRow(user)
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
        .navigationTitle(isManager ? "My Team" : isSuperAdmin ? "User Directory" : "Manager Dashboard")
        .withLogoutToolbar()
        .task {
            await viewModel.load(using: container.managerService, role: authSession.currentUser?.role)
        }
        .refreshable {
            await viewModel.load(using: container.managerService, role: authSession.currentUser?.role)
        }
        .onChange(of: viewModel.directoryTab) { _, _ in
            viewModel.applyFilters()
        }
        .onChange(of: viewModel.searchText) { _, _ in
            viewModel.applyFilters()
        }
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.primary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func executiveRow(_ executive: ManagerExecutiveDTO) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(executive.fullName)
                .font(.headline)
                .foregroundStyle(.primary)
            Text("\(executive.employeeId) · \(executive.isCheckedIn ? "Checked in" : "Checked out")")
                .font(.caption)
                .foregroundStyle(.secondary)
            if isSuperAdmin, !executive.assignedManagerNames.isEmpty {
                Text("Managers: \(executive.assignedManagerNames.joined(separator: ", "))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let location = executive.workLocation, !location.isEmpty {
                Text(location)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func managerRow(_ manager: ManagerExecutiveDTO) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(manager.fullName)
                .font(.headline)
            Text("\(manager.employeeId) · \(manager.email)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(.primary)
    }
}

enum ManagerDirectoryTab: String, CaseIterable {
    case executives
    case managers
}

@MainActor
final class ManagerDashboardViewModel: ObservableObject {
    @Published var portalUsers: [ManagerExecutiveDTO] = []
    @Published var visibleUsers: [ManagerExecutiveDTO] = []
    @Published var directoryTab: ManagerDirectoryTab = .executives
    @Published var searchText = ""
    @Published var isLoading = false
    @Published var errorMessage: String?

    var executiveCount: Int {
        portalUsers.filter(\.isExecutive).count
    }

    var managerCount: Int {
        portalUsers.filter(\.isManagerAccount).count
    }

    var activeExecutiveCount: Int {
        portalUsers.filter { $0.isExecutive && $0.isActive }.count
    }

    func load(using managerService: ManagerServiceProtocol, role: UserRole?) async {
        isLoading = true
        defer { isLoading = false }
        do {
            portalUsers = try await managerService.listExecutives().filter { $0.role != "super_admin" }
            if role == .manager {
                directoryTab = .executives
            }
            applyFilters()
            errorMessage = nil
        } catch {
            errorMessage = role == .manager
                ? "Unable to load assigned executives."
                : "Unable to load user directory."
        }
    }

    func applyFilters() {
        let roleFiltered: [ManagerExecutiveDTO]
        if directoryTab == .managers {
            roleFiltered = portalUsers.filter(\.isManagerAccount)
        } else {
            roleFiltered = portalUsers.filter(\.isExecutive)
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else {
            visibleUsers = roleFiltered
            return
        }

        visibleUsers = roleFiltered.filter { user in
            [
                user.fullName,
                user.email,
                user.employeeId,
                user.department,
                user.designation,
                user.state,
                user.workLocation,
                user.managerName
            ]
                .compactMap { $0 }
                .joined(separator: " ")
                .lowercased()
                .contains(query)
        }
    }
}

struct ManagerExecutiveTrackView: View {
    let executiveId: UUID
    @EnvironmentObject private var authSession: AuthSession
    @EnvironmentObject private var container: AppContainer
    @StateObject private var viewModel = ManagerExecutiveTrackViewModel()

    private var isSuperAdmin: Bool { authSession.currentUser?.role == .superAdmin }

    var body: some View {
        List {
            if let user = viewModel.track?.user {
                Section("Executive Profile") {
                    LabeledContent("Name", value: user.fullName)
                    LabeledContent("Employee ID", value: user.employeeId)
                    LabeledContent("Email", value: user.email)
                    if let phone = user.phone, !phone.isEmpty {
                        LabeledContent("Phone", value: phone)
                    }
                    if let location = user.workLocation, !location.isEmpty {
                        LabeledContent("Work location", value: location)
                    }
                    LabeledContent("Status", value: user.isCheckedIn ? "Checked in" : "Checked out")
                }

                if isSuperAdmin {
                    Section("Assigned Managers") {
                        ExecutiveManagerAssignSection(
                            executive: user,
                            managers: viewModel.availableManagers,
                            managerService: container.managerService,
                            onChanged: {
                                await viewModel.reload(
                                    using: container.managerService,
                                    executiveId: executiveId,
                                    refreshManagers: true
                                )
                            }
                        )
                    }
                } else if !user.assignedManagerNames.isEmpty {
                    Section("Assigned Managers") {
                        Text(user.assignedManagerNames.joined(separator: ", "))
                            .foregroundStyle(.secondary)
                    }
                }

                if isSuperAdmin && user.isCheckedIn {
                    Section {
                        Button("Close check-in") {
                            Task {
                                await viewModel.closeCheckIn(
                                    using: container.managerService,
                                    executiveId: executiveId
                                )
                            }
                        }
                        .disabled(viewModel.isClosingCheckIn)
                    }
                }
            }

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
            await viewModel.reload(
                using: container.managerService,
                executiveId: executiveId,
                refreshManagers: isSuperAdmin
            )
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
    @Published var availableManagers: [ManagerExecutiveDTO] = []
    @Published var isLoading = false
    @Published var isClosingCheckIn = false
    @Published var errorMessage: String?

    private let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    func reload(
        using managerService: ManagerServiceProtocol,
        executiveId: UUID,
        refreshManagers: Bool
    ) async {
        if refreshManagers {
            do {
                let users = try await managerService.listExecutives()
                availableManagers = users.filter(\.isManagerAccount)
            } catch {
                // Assignment UI can still show current managers from track payload.
            }
        }
        await loadTrack(using: managerService, executiveId: executiveId)
    }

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

    func closeCheckIn(using managerService: ManagerServiceProtocol, executiveId: UUID) async {
        isClosingCheckIn = true
        defer { isClosingCheckIn = false }
        do {
            _ = try await managerService.closeCheckIn(userId: executiveId)
            await loadTrack(using: managerService, executiveId: executiveId)
            errorMessage = nil
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Unable to close check-in."
        } catch {
            errorMessage = "Unable to close check-in."
        }
    }
}

struct ExecutiveManagerAssignSection: View {
    let executive: ManagerExecutiveDTO
    let managers: [ManagerExecutiveDTO]
    let managerService: ManagerServiceProtocol
    let onChanged: () async -> Void

    @State private var selectedManagerId: UUID?
    @State private var pendingManagerId: UUID?
    @State private var errorMessage: String?

    private var assignedManagers: [ManagerExecutiveDTO] {
        let assignedIds = Set(executive.assignedManagerIds)
        return managers.filter { assignedIds.contains($0.id) }
    }

    private var availableManagers: [ManagerExecutiveDTO] {
        let assignedIds = Set(executive.assignedManagerIds)
        return managers.filter { !assignedIds.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if assignedManagers.isEmpty {
                Text("No managers assigned")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(assignedManagers) { manager in
                    HStack {
                        Text(manager.fullName)
                        Spacer()
                        Button("Remove") {
                            Task { await removeManager(manager.id) }
                        }
                        .font(.caption.weight(.semibold))
                        .disabled(pendingManagerId != nil)
                    }
                }
            }

            if !availableManagers.isEmpty {
                Picker("Add manager", selection: $selectedManagerId) {
                    Text("Select manager").tag(Optional<UUID>.none)
                    ForEach(availableManagers) { manager in
                        Text(manager.fullName).tag(Optional(manager.id))
                    }
                }

                Button("Assign manager") {
                    Task { await addManager() }
                }
                .disabled(selectedManagerId == nil || pendingManagerId != nil)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private func addManager() async {
        guard let managerId = selectedManagerId else { return }
        pendingManagerId = managerId
        errorMessage = nil
        defer { pendingManagerId = nil }
        do {
            try await managerService.assignExecutiveToManager(managerId: managerId, executiveId: executive.id)
            selectedManagerId = nil
            await onChanged()
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Could not assign manager."
        } catch {
            errorMessage = "Could not assign manager."
        }
    }

    private func removeManager(_ managerId: UUID) async {
        pendingManagerId = managerId
        errorMessage = nil
        defer { pendingManagerId = nil }
        do {
            try await managerService.unassignExecutiveFromManager(managerId: managerId, executiveId: executive.id)
            await onChanged()
        } catch let error as APIClientError {
            errorMessage = error.userMessage ?? "Could not remove manager."
        } catch {
            errorMessage = "Could not remove manager."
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
