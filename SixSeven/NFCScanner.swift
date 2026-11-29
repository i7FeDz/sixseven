import Foundation
import CoreNFC

/// يقرأ المعرّف الفريد (UID) لقطعة NFC.
final class NFCScanner: NSObject, NFCTagReaderSessionDelegate {
    enum ScanError: LocalizedError {
        case unavailable
        case cancelled
        case unreadable

        var errorDescription: String? {
            switch self {
            case .unavailable: return "هذا الجهاز ما يدعم قراءة NFC."
            case .cancelled: return nil
            case .unreadable: return "ما قدرت أقرأ القطعة، جرّب مرة ثانية."
            }
        }
    }

    private var session: NFCTagReaderSession?
    private var completion: ((Result<String, Error>) -> Void)?

    func scan(prompt: String, completion: @escaping (Result<String, Error>) -> Void) {
        guard NFCTagReaderSession.readingAvailable else {
            completion(.failure(ScanError.unavailable))
            return
        }
        self.completion = completion
        session = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693], delegate: self, queue: .main)
        session?.alertMessage = prompt
        session?.begin()
    }

    private func finish(_ result: Result<String, Error>) {
        let callback = completion
        completion = nil
        callback?(result)
    }

    // MARK: - NFCTagReaderSessionDelegate

    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        if let nfcError = error as? NFCReaderError,
           nfcError.code == .readerSessionInvalidationErrorUserCanceled
            || nfcError.code == .readerSessionInvalidationErrorFirstNDEFTagRead {
            finish(.failure(ScanError.cancelled))
        } else {
            finish(.failure(error))
        }
        self.session = nil
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard let tag = tags.first else { return }
        session.connect(to: tag) { [weak self] error in
            guard let self else { return }
            if error != nil {
                session.invalidate(errorMessage: "انقطع الاتصال بالقطعة، جرّب مرة ثانية.")
                return
            }
            let identifier: Data?
            switch tag {
            case .miFare(let t): identifier = t.identifier
            case .iso7816(let t): identifier = t.identifier
            case .iso15693(let t): identifier = t.identifier
            case .feliCa(let t): identifier = t.currentIDm
            @unknown default: identifier = nil
            }
            guard let identifier, !identifier.isEmpty else {
                session.invalidate(errorMessage: "ما قدرت أقرأ معرّف القطعة.")
                return
            }
            let hex = identifier.map { String(format: "%02X", $0) }.joined()
            session.alertMessage = "تم ✓"
            session.invalidate()
            self.finish(.success(hex))
        }
    }
}
