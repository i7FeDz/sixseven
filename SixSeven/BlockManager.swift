import Foundation
import FamilyControls
import ManagedSettings

/// يدير صلاحية Screen Time، واختيار التطبيقات، وحالة القفل، والقطعة المسجّلة.
@MainActor
final class BlockManager: ObservableObject {
    private enum Keys {
        static let selection = "selection"
        static let locked = "isLocked"
        static let tag = "registeredTagID"
    }

    enum ScanOutcome {
        case registered
        case locked
        case unlocked
        case wrongTag
        case nothingSelected
    }

    @Published var selection: FamilyActivitySelection {
        didSet { saveSelection() }
    }
    @Published private(set) var isLocked: Bool
    @Published private(set) var isAuthorized = false
    @Published private(set) var registeredTagID: String?

    private let store = ManagedSettingsStore()
    private let defaults = UserDefaults.standard

    init() {
        if let data = defaults.data(forKey: Keys.selection),
           let saved = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
            selection = saved
        } else {
            selection = FamilyActivitySelection()
        }
        isLocked = defaults.bool(forKey: Keys.locked)
        registeredTagID = defaults.string(forKey: Keys.tag)
    }

    var hasSelection: Bool {
        !selection.applicationTokens.isEmpty
            || !selection.categoryTokens.isEmpty
            || !selection.webDomainTokens.isEmpty
    }

    var selectionCount: Int {
        selection.applicationTokens.count
            + selection.categoryTokens.count
            + selection.webDomainTokens.count
    }

    // MARK: - الصلاحية

    func refreshAuthorization() async {
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    func requestAuthorization() async throws {
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        await refreshAuthorization()
    }

    // MARK: - القطعة

    /// يتعامل مع قراءة القطعة: أول مرة يسجّلها، وبعدها يبدّل بين القفل والفتح.
    func handleScan(tagID: String) -> ScanOutcome {
        guard let registered = registeredTagID else {
            registeredTagID = tagID
            defaults.set(tagID, forKey: Keys.tag)
            return .registered
        }
        guard registered == tagID else { return .wrongTag }

        if isLocked {
            unlock()
            return .unlocked
        }
        guard hasSelection else { return .nothingSelected }
        lock()
        return .locked
    }

    func forgetTag() {
        registeredTagID = nil
        defaults.removeObject(forKey: Keys.tag)
    }

    // MARK: - القفل

    private func lock() {
        let apps = selection.applicationTokens
        let categories = selection.categoryTokens
        let domains = selection.webDomainTokens

        store.shield.applications = apps.isEmpty ? nil : apps
        store.shield.applicationCategories = categories.isEmpty ? nil : .specific(categories)
        store.shield.webDomains = domains.isEmpty ? nil : domains
        store.shield.webDomainCategories = categories.isEmpty ? nil : .specific(categories)
        setLocked(true)
    }

    private func unlock() {
        store.clearAllSettings()
        setLocked(false)
    }

    private func setLocked(_ value: Bool) {
        isLocked = value
        defaults.set(value, forKey: Keys.locked)
    }

    private func saveSelection() {
        if let data = try? JSONEncoder().encode(selection) {
            defaults.set(data, forKey: Keys.selection)
        }
        // إذا تغيّر الاختيار والقفل شغّال، نطبّق الاختيار الجديد مباشرة.
        if isLocked { lock() }
    }
}
