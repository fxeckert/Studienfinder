import MessageUI
import SwiftUI

/// Systemdialog zum Verfassen einer Mail (`MFMailComposeViewController`), vorbefüllt mit der Kontakt-Vorlage.
/// Gesendet wird ausschließlich durch den Nutzer im Systemdialog; die App erfährt nur, dass er geschlossen wurde.
struct TrialMailComposeView: UIViewControllerRepresentable {
    let recipient: String?
    let subject: String
    let body: String
    let onFinish: () -> Void

    /// `false`, wenn auf dem Gerät kein Mail-Konto eingerichtet ist; dann öffnet die App einen `mailto:`-Link.
    static var canSendMail: Bool { MFMailComposeViewController.canSendMail() }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        if let recipient {
            controller.setToRecipients([recipient])
        }
        controller.setSubject(subject)
        controller.setMessageBody(body, isHTML: false)
        return controller
    }

    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency MFMailComposeViewControllerDelegate {
        private let onFinish: () -> Void

        init(onFinish: @escaping () -> Void) {
            self.onFinish = onFinish
        }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult,
            error: (any Error)?
        ) {
            onFinish()
        }
    }
}
