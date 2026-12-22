import UIKit
import SwiftUI
import Combine

final class KeyboardViewController: UIInputViewController {
    private var viewModel: KeyboardViewModel!
    private var heightConstraint: NSLayoutConstraint?
    private var cancellables = Set<AnyCancellable>()
    private var isPanelOpen = false

    override func viewDidLoad() {
        super.viewDidLoad()
        AppGroup.registerDefaults()

        view.backgroundColor = .clear
        view.clipsToBounds = true

        let model = KeyboardViewModel(modelContext: Persistence.makeContext())
        model.textActions = KeyboardTextActions(
            insertText: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
            },
            deleteBackward: { [weak self] in
                self?.textDocumentProxy.deleteBackward()
            },
            adjustCursor: { [weak self] offset in
                self?.textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
            },
            contextBeforeInput: { [weak self] in
                self?.textDocumentProxy.documentContextBeforeInput
            },
            advanceInputMode: { [weak self] in
                self?.advanceToNextInputMode()
            },
            openDictation: { [weak self] in
                self?.openDictationInApp()
            }
        )
        viewModel = model

        let host = UIHostingController(rootView: KeyboardRootView(viewModel: model))
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)

        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
        host.didMove(toParent: self)

        let constraint = view.heightAnchor.constraint(equalToConstant: KeyboardMetrics.keyboardHeight)
        constraint.priority = UILayoutPriority(999)
        constraint.isActive = true
        heightConstraint = constraint

        model.$activePanel
            .receive(on: RunLoop.main)
            .sink { [weak self] panel in
                guard let self else { return }
                self.isPanelOpen = panel != nil
                self.updateHeight()
            }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(hostDidBecomeActive),
            name: Notification.Name("UIApplicationDidBecomeActiveNotification"),
            object: nil
        )

        updateHeight()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel?.refreshSharedData(captureClipboard: true)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        viewModel?.refreshSharedData(captureClipboard: false)
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        updateHeight()
    }

    @objc private func hostDidBecomeActive() {
        viewModel?.refreshSharedData(captureClipboard: false)
    }

    private func updateHeight() {
        let contentHeight = isPanelOpen ? KeyboardMetrics.panelKeyboardHeight : KeyboardMetrics.keyboardHeight
        heightConstraint?.constant = contentHeight + view.safeAreaInsets.bottom
    }

    // MARK: - Opening FlowKey from the keyboard

    private func openDictationInApp() {
        guard let url = URL(string: "flowkey://dictate") else { return }

        if let context = extensionContext {
            context.open(url) { [weak self] success in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if success {
                        self.viewModel?.flashStatus("Opening FlowKey…")
                    } else {
                        self.openWithSwiftUIEnvironment(url)
                    }
                }
            }
        } else {
            openWithSwiftUIEnvironment(url)
        }
    }

    /// Some iOS versions deny NSExtensionContext.open from a keyboard. SwiftUI's
    /// openURL action is a second public route to the same custom URL scheme.
    private func openWithSwiftUIEnvironment(_ url: URL) {
        let action = EnvironmentValues().openURL
        _ = action(url)
        viewModel?.flashStatus("Opening FlowKey… If nothing happens, enable Allow Full Access")
    }
}
