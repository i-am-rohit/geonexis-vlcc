import SwiftUI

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
