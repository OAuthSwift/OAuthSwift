//
//  AlertViewController.swift
//  OAuthSwift
//
//  A sheet to display a token, the response of a request or an error.
//

#if os(iOS)
import UIKit

class AlertViewController: UIViewController {

    private let alert: Alert
    /// Called once, when the sheet is closed. The parameter is true if it was closed with the action of the alert.
    private let onClose: (Alert.Choice) -> Void
    private var isClosed = false

    init(alert: Alert, onClose: @escaping (Alert.Choice) -> Void) {
        self.alert = alert
        self.onClose = onClose
        super.init(nibName: nil, bundle: nil)

        self.modalPresentationStyle = .pageSheet
        if let sheet = self.sheetPresentationController {
            // a short alert takes half of the screen, a long one can be pulled up
            sheet.detents = alert.blocks.isEmpty ? [.medium()] : [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 24
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: view

    override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = .systemBackground
        self.presentationController?.delegate = self

        let buttons = self.makeButtons()
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        let content = self.makeContent()

        for subview in [scrollView, buttons] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            self.view.addSubview(subview)
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        let margins = self.view.layoutMarginsGuide
        let safeArea = self.view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: self.view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -12),

            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 36),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -8),
            content.leadingAnchor.constraint(equalTo: margins.leadingAnchor, constant: 4),
            content.trailingAnchor.constraint(equalTo: margins.trailingAnchor, constant: -4),

            buttons.leadingAnchor.constraint(equalTo: margins.leadingAnchor, constant: 4),
            buttons.trailingAnchor.constraint(equalTo: margins.trailingAnchor, constant: -4),
            buttons.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -12)
        ])
    }

    private func makeContent() -> UIView {
        let icon = UIImageView(image: UIImage(systemName: self.alert.style.symbolName,
                                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 44, weight: .regular)))
        icon.tintColor = self.alert.style.color
        icon.contentMode = .center

        let title = UILabel()
        title.text = self.alert.title
        title.font = UIFont.preferredFont(forTextStyle: .title2).bold
        title.adjustsFontForContentSizeCategory = true
        title.textAlignment = .center
        title.numberOfLines = 0

        let header = UIStackView(arrangedSubviews: [icon, title])
        header.axis = .vertical
        header.spacing = 12

        if let text = self.alert.message, !text.isEmpty {
            let message = UILabel()
            message.text = text
            message.font = UIFont.preferredFont(forTextStyle: .body)
            message.adjustsFontForContentSizeCategory = true
            message.textColor = .secondaryLabel
            message.textAlignment = .center
            message.numberOfLines = 0
            header.addArrangedSubview(message)
            header.setCustomSpacing(6, after: title)
        }

        let content = UIStackView(arrangedSubviews: [header])
        content.axis = .vertical
        content.spacing = 20
        for block in self.alert.blocks {
            content.addArrangedSubview(self.makeBlock(block))
        }
        return content
    }

    /// A caption and a text which can be selected, to copy a token or a response.
    private func makeBlock(_ block: Alert.Block) -> UIView {
        let caption = UILabel()
        caption.text = block.title.uppercased()
        caption.font = UIFont.preferredFont(forTextStyle: .footnote)
        caption.adjustsFontForContentSizeCategory = true
        caption.textColor = .secondaryLabel

        let text = UITextView()
        text.text = block.text
        text.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: UIFont.monospacedSystemFont(ofSize: 13, weight: .regular))
        text.adjustsFontForContentSizeCategory = true
        text.textColor = .label
        text.isEditable = false
        text.isScrollEnabled = false // as high as its text: the sheet scrolls
        text.backgroundColor = .secondarySystemBackground
        text.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        text.layer.cornerRadius = 12
        text.layer.cornerCurve = .continuous

        let stack = UIStackView(arrangedSubviews: [caption, text])
        stack.axis = .vertical
        stack.spacing = 6
        stack.isLayoutMarginsRelativeArrangement = true
        return stack
    }

    private func makeButtons() -> UIView {
        var configuration = UIButton.Configuration.filled()
        configuration.title = self.alert.button
        configuration.buttonSize = .large
        configuration.cornerStyle = .large
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFont.preferredFont(forTextStyle: .headline)
            return attributes
        }
        let hasAction = self.alert.action != nil
        let primary = UIButton(configuration: configuration, primaryAction: UIAction { [unowned self] _ in
            self.close(hasAction ? .action : .close)
        })

        let stack = UIStackView(arrangedSubviews: [primary])
        stack.axis = .vertical
        stack.spacing = 4
        if hasAction {
            // the action is a choice: the sheet can also be closed without it
            var configuration = UIButton.Configuration.plain()
            configuration.title = "Close"
            configuration.buttonSize = .large
            stack.addArrangedSubview(UIButton(configuration: configuration, primaryAction: UIAction { [unowned self] _ in
                self.close(.close)
            }))
        }
        if let secondaryButton = self.alert.secondaryButton {
            var configuration = UIButton.Configuration.plain()
            configuration.title = secondaryButton
            configuration.buttonSize = .large
            stack.addArrangedSubview(UIButton(configuration: configuration, primaryAction: UIAction { [unowned self] _ in
                self.close(.secondaryAction)
            }))
        }
        return stack
    }

    // MARK: close

    private func close(_ choice: Alert.Choice) {
        self.dismiss(animated: true) {
            self.didClose(choice)
        }
    }

    private func didClose(_ choice: Alert.Choice) {
        guard !self.isClosed else {
            return
        }
        self.isClosed = true
        self.onClose(choice)
    }
}

extension AlertViewController: UIAdaptivePresentationControllerDelegate {

    /// The sheet was pulled down.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        self.didClose(.close)
    }
}

extension Alert.Style {

    var symbolName: String {
        switch self {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .failure: return "exclamationmark.triangle.fill"
        }
    }

    var color: UIColor {
        switch self {
        case .info: return Theme.accent
        case .success: return Theme.signedIn
        case .failure: return .systemRed
        }
    }
}

extension UIFont {

    var bold: UIFont {
        guard let descriptor = self.fontDescriptor.withSymbolicTraits(.traitBold) else {
            return self
        }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
#endif
