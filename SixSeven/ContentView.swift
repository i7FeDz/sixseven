import SwiftUI
import FamilyControls

struct ContentView: View {
    @EnvironmentObject private var manager: BlockManager
    @State private var showPicker = false
    @State private var message: String?
    @State private var showForgetConfirm = false
    private let scanner = NFCScanner()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    statusCard
                    if !manager.isAuthorized {
                        authorizationCard
                    } else {
                        selectionCard
                        scanButton
                        tagCard
                    }
                    if let message {
                        Text(message)
                            .font(.callout)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .navigationTitle("بلكه")
            .familyActivityPicker(isPresented: $showPicker, selection: $manager.selection)
            .confirmationDialog("تبي تلغي تسجيل القطعة؟", isPresented: $showForgetConfirm, titleVisibility: .visible) {
                Button("إلغاء التسجيل", role: .destructive) {
                    manager.forgetTag()
                    message = "انلغى تسجيل القطعة. المس قطعة جديدة عشان تسجّلها."
                }
            } message: {
                Text("ما تقدر تلغي التسجيل والقفل شغّال.")
            }
        }
    }

    // MARK: - المكوّنات

    private var statusCard: some View {
        VStack(spacing: 12) {
            Image(systemName: manager.isLocked ? "lock.fill" : "lock.open.fill")
                .font(.system(size: 64))
                .foregroundStyle(.white)
                .animation(.spring(), value: manager.isLocked)
            Text(manager.isLocked ? "التطبيقات مقفولة" : "التطبيقات مفتوحة")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text(manager.isLocked ? "ركّز، القطعة معاك" : "المس القطعة متى ما بغيت تركّز")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .background(
            LinearGradient(
                colors: manager.isLocked
                    ? [Brand.night, Brand.ember]
                    : [Brand.night, Brand.night.opacity(0.75)],
                startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Brand.ember.opacity(manager.isLocked ? 0.4 : 0), radius: 20, y: 8)
    }

    private var authorizationCard: some View {
        VStack(spacing: 12) {
            Text("التطبيق يحتاج صلاحية مدة استخدام الجهاز (Screen Time) عشان يقدر يقفل التطبيقات.")
                .multilineTextAlignment(.center)
            Button("أعطِ الصلاحية") {
                Task {
                    do {
                        try await manager.requestAuthorization()
                    } catch {
                        message = "ما انعطت الصلاحية: \(error.localizedDescription)"
                    }
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private var selectionCard: some View {
        Button {
            showPicker = true
        } label: {
            HStack {
                Image(systemName: "square.grid.2x2")
                Text(manager.hasSelection
                     ? "التطبيقات المختارة: \(manager.selectionCount)"
                     : "اختر التطبيقات اللي تبي تقفلها")
                Spacer()
                Image(systemName: "chevron.left")
            }
            .padding()
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var scanButton: some View {
        Button(action: scan) {
            Label(scanTitle, systemImage: "wave.3.right")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
        }
        .buttonStyle(.borderedProminent)
        .tint(manager.isLocked ? Brand.night : Brand.ember)
    }

    private var tagCard: some View {
        HStack {
            Image(systemName: manager.registeredTagID == nil ? "tag" : "tag.fill")
            Text(manager.registeredTagID == nil ? "ما فيه قطعة مسجّلة" : "القطعة مسجّلة")
            Spacer()
            if manager.registeredTagID != nil && !manager.isLocked {
                Button("إلغاء") { showForgetConfirm = true }
                    .font(.callout)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal)
    }

    private var scanTitle: String {
        if manager.registeredTagID == nil { return "سجّل القطعة" }
        return manager.isLocked ? "المس القطعة للفتح" : "المس القطعة للقفل"
    }

    // MARK: - المسح

    private func scan() {
        let prompt = manager.registeredTagID == nil
            ? "قرّب القطعة من أعلى الجوال عشان تسجّلها"
            : "قرّب القطعة من أعلى الجوال"
        scanner.scan(prompt: prompt) { result in
            Task { @MainActor in
                switch result {
                case .success(let tagID):
                    switch manager.handleScan(tagID: tagID) {
                    case .registered: message = "تسجّلت القطعة. المسها مرة ثانية عشان تقفل."
                    case .locked: message = "انقفلت التطبيقات 🔒"
                    case .unlocked: message = "انفتحت التطبيقات 🔓"
                    case .wrongTag: message = "هذي مو القطعة المسجّلة."
                    case .nothingSelected: message = "اختر التطبيقات أول قبل القفل."
                    }
                case .failure(let error):
                    if let text = (error as? LocalizedError)?.errorDescription {
                        message = text
                    } else if !(error is NFCScanner.ScanError) {
                        message = error.localizedDescription
                    }
                }
            }
        }
    }
}

enum Brand {
    static let night = Color(red: 0.08, green: 0.07, blue: 0.19)
    static let ember = Color(red: 1.0, green: 0.37, blue: 0.23)
}
