import Foundation

/// Dev login defaults — keep in sync with `config/dev-credentials.json` and backend seed.
enum DevCredentials {
    static let adminEmail = "admin@geonexis.local"
    static let adminPassword = "Admin@123"

    static let managerEmail = adminEmail
    static let managerPassword = adminPassword

    static let executiveEmail = "executive@vlccgroup.com"
    static let executivePassword = "Executive@123"
}
