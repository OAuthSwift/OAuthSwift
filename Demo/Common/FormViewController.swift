//
//  FormViewController.swift
//  OAuthSwift
//
//  Created by phimage on 23/07/16.
//  Copyright © 2016 Dongri Jin. All rights reserved.
//

#if os(iOS)
    import UIKit
#elseif os(OSX)
    import AppKit
    typealias Button = NSButton
    typealias TextField = NSTextField
    
    extension NSTextField {
        var text: String? {
            get { return  self.stringValue }
            set { self.stringValue = newValue ?? "" }
        }
    }
    extension NSButton {
        var isOn: Bool {
            get { return  self.state == .on }
            set { self.state = newValue ? .on : .off}
        }
        func setOn(_ value: Bool, animated: Bool) {
            isOn = value
        }
    }
#endif

enum URLHandlerType {
    case `internal`
    case external
    case safari
    case asWeb
}


protocol FormViewControllerProvider {
    var key: String? {get}
    var secret: String? {get}
    
}
protocol FormViewControllerDelegate: FormViewControllerProvider {
    func didValidate(key: String?, secret: String?, handlerType: URLHandlerType)
    func didCancel()
}

#if os(iOS)
/// The screen of a service.
/// It asks for the key and the secret of the application and how to open the sign-in page, then signs in.
/// Once signed in, it displays the session and does the test request and the sign-out.
class FormViewController: UITableViewController {

    var delegate: FormViewControllerDelegate?
    /// The name of the service, displayed as title
    let serviceName: String
    /// The sessions and the requests are managed by the list of services
    private unowned let viewController: ViewController

    private enum Section {
        case session, testRequest, signOut, application, urlHandlers
    }
    private struct SessionRow {
        let title: String
        let value: String
        var color: UIColor = .secondaryLabel
        var showsTokens = false
    }

    private var urlHandlerType: URLHandlerType = .`internal`
    private let urlHandlers: [(type: URLHandlerType, title: String, detail: String)] = [
        (.`internal`, "Web view", "WKWebView, inside the application"),
        (.safari, "Safari view controller", "SFSafariViewController"),
        (.asWeb, "Authentication session", "ASWebAuthenticationSession"),
        (.external, "Safari", "The web browser, outside the application")
    ]

    private lazy var keyTextField = self.makeTextField(placeholder: "Consumer key", returnKey: .next)
    private lazy var secretTextField = self.makeTextField(placeholder: "Consumer secret", returnKey: .done)

    /// A sign-in was started, and did not end
    private var isSigningIn = false
    /// A test request was sent, and its response is waited for
    private var isTesting = false

    init(service: String, viewController: ViewController) {
        self.serviceName = service
        self.viewController = viewController
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used: the screen is made in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = self.serviceName
        self.navigationItem.largeTitleDisplayMode = .never
        self.navigationItem.backButtonDisplayMode = .minimal
        self.tableView.keyboardDismissMode = .onDrag
        self.updateSignInButton()

        self.keyTextField.text = self.delegate?.key
        self.secretTextField.text = self.delegate?.secret

        NotificationCenter.default.addObserver(self, selector: #selector(applicationDidBecomeActive(_:)),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    private func makeTextField(placeholder: String, returnKey: UIReturnKeyType) -> UITextField {
        let textField = UITextField()
        textField.placeholder = placeholder
        textField.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: UIFont.monospacedSystemFont(ofSize: 15, weight: .regular))
        textField.adjustsFontForContentSizeCategory = true
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.spellCheckingType = .no
        textField.smartDashesType = .no
        textField.smartQuotesType = .no
        textField.clearButtonMode = .whileEditing
        textField.returnKeyType = returnKey
        textField.delegate = self
        return textField
    }

    // MARK: state

    private var session: Session? {
        return self.viewController.sessions[self.serviceName]
    }

    private var sections: [Section] {
        guard self.session != nil else {
            return [.application, .urlHandlers]
        }
        // the test request, for the services which have one in the demo
        let hasTest = self.viewController.testRequest(service: self.serviceName) != nil
        return (hasTest ? [.session, .testRequest] : [.session]) + [.signOut, .application, .urlHandlers]
    }

    private var sessionRows: [SessionRow] {
        guard let credential = self.session?.credential else {
            return []
        }
        var rows = [
            SessionRow(title: "Status", value: "Signed in", color: Theme.signedIn),
            SessionRow(title: "Token", value: FormViewController.shorten(credential.oauthToken), showsTokens: true)
        ]
        if let tokenType = credential.oauthTokenType {
            rows.append(SessionRow(title: "Token type", value: tokenType))
        }
        if let date = credential.oauthTokenExpiresAt {
            rows.append(SessionRow(title: "Expires", value: DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)))
        }
        if !credential.oauthRefreshToken.isEmpty {
            rows.append(SessionRow(title: "Refresh token", value: "Yes"))
        }
        if credential.dpopSigner != nil {
            rows.append(SessionRow(title: "DPoP key", value: "P-256"))
        }
        return rows
    }

    /// The beginning and the end of a token: enough to recognize it, the screen can be shown to someone.
    private static func shorten(_ token: String) -> String {
        guard token.count > 16 else {
            return String(repeating: "•", count: 8)
        }
        return "\(token.prefix(6))…\(token.suffix(4))"
    }

    private func updateSignInButton() {
        if self.isSigningIn {
            let activity = UIActivityIndicatorView(style: .medium)
            activity.startAnimating()
            self.navigationItem.rightBarButtonItem = UIBarButtonItem(customView: activity)
        } else {
            self.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Sign In", style: .done, target: self, action: #selector(ok(_:)))
        }
    }

    /// The sign-in ended, was given up, or the session changed: display the current state.
    func endSignIn() {
        self.isSigningIn = false
        self.isTesting = false
        guard self.isViewLoaded else {
            return
        }
        self.updateSignInButton()
        self.tableView.reloadData()
    }

    /// The response of the test request was received.
    func endTest() {
        guard self.isTesting else {
            return
        }
        self.isTesting = false
        if self.isViewLoaded {
            self.tableView.reloadData()
        }
    }

    // MARK: actions

    @objc func ok(_ sender: AnyObject?) {
        // The sign-in page comes next, and leads back to this screen
        self.view.endEditing(true)
        self.isSigningIn = true
        self.updateSignInButton()

        self.delegate?.didValidate(key: self.keyTextField.text, secret: self.secretTextField.text, handlerType: self.urlHandlerType)
    }

    @objc func applicationDidBecomeActive(_ notification: Notification) {
        // Back from the web browser. Nothing tells that it was left without signing in,
        // so the sign-in can be started again; if a callback was received, the session comes next.
        if self.isSigningIn && self.urlHandlerType == .external {
            self.isSigningIn = false
            self.updateSignInButton()
        }
    }

    private func testRequest() {
        self.view.endEditing(true)
        self.isTesting = true
        self.tableView.reloadData()
        self.viewController.runTest(self.serviceName)
    }

    private func signOut() {
        self.view.endEditing(true)
        self.viewController.signOut(self.serviceName) // the saved tokens are deleted
    }

    // MARK: table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return self.sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch self.sections[section] {
        case .session: return self.sessionRows.count
        case .testRequest, .signOut: return 1
        case .application: return 2
        case .urlHandlers: return self.urlHandlers.count
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch self.sections[section] {
        case .session: return "Session"
        case .testRequest, .signOut: return nil
        case .application: return "Application"
        case .urlHandlers: return "Open the sign-in page with"
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch self.sections[section] {
        case .session:
            guard let session = self.session else {
                return nil
            }
            if !session.isSaved {
                return "The tokens could not be saved in the Keychain: they are kept until the application is closed."
            }
            let key = session.credential.dpopSigner == nil ? "" : " and the DPoP key"
            return session.isRestored
                ? "The tokens\(key) were read from the Keychain when the application was launched: there was no need to sign in again."
                : "The tokens\(key) are saved in the Keychain: the application stays signed in when it is launched again."
        case .testRequest:
            return "A request to the service with the token, to check that it works."
        case .signOut:
            return "The saved tokens are deleted."
        case .application:
            return "The key and the secret given by the provider when the application was registered. They are named client id and client secret with OAuth 2."
        case .urlHandlers:
            return self.session == nil ? nil : "Sign In starts a new sign-in, which replaces the saved tokens."
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch self.sections[indexPath.section] {
        case .session:
            let row = self.sessionRows[indexPath.row]
            let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
            var content = UIListContentConfiguration.valueCell()
            content.text = row.title
            content.secondaryText = row.value
            content.secondaryTextProperties.color = row.color
            if row.showsTokens {
                content.secondaryTextProperties.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: UIFont.monospacedSystemFont(ofSize: 15, weight: .regular))
            }
            cell.contentConfiguration = content
            cell.accessoryType = row.showsTokens ? .disclosureIndicator : .none
            cell.selectionStyle = row.showsTokens ? .default : .none
            return cell

        case .testRequest:
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            var content = UIListContentConfiguration.cell()
            content.text = "Test Request"
            content.textProperties.color = Theme.accent
            cell.contentConfiguration = content
            if self.isTesting {
                let activity = UIActivityIndicatorView(style: .medium)
                activity.startAnimating()
                cell.accessoryView = activity
            }
            return cell

        case .signOut:
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            var content = UIListContentConfiguration.cell()
            content.text = "Sign Out"
            content.textProperties.color = .systemRed
            cell.contentConfiguration = content
            return cell

        case .application:
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.selectionStyle = .none

            let label = UILabel()
            label.text = indexPath.row == 0 ? "Key" : "Secret"
            label.font = UIFont.preferredFont(forTextStyle: .body)
            label.adjustsFontForContentSizeCategory = true
            let textField = indexPath.row == 0 ? self.keyTextField : self.secretTextField

            let stack = UIStackView(arrangedSubviews: [label, textField])
            stack.spacing = 12
            stack.alignment = .firstBaseline
            stack.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(stack)
            let margins = cell.contentView.layoutMarginsGuide
            NSLayoutConstraint.activate([
                label.widthAnchor.constraint(equalToConstant: 64),
                stack.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
                stack.topAnchor.constraint(equalTo: margins.topAnchor, constant: 4),
                stack.bottomAnchor.constraint(equalTo: margins.bottomAnchor, constant: -4)
            ])
            return cell

        case .urlHandlers:
            let handler = self.urlHandlers[indexPath.row]
            let cell = tableView.dequeueReusableCell(withIdentifier: "URLHandler") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "URLHandler")
            var content = UIListContentConfiguration.subtitleCell()
            content.text = handler.title
            content.secondaryText = handler.detail
            content.secondaryTextProperties.color = .secondaryLabel
            cell.contentConfiguration = content
            cell.accessoryType = handler.type == self.urlHandlerType ? .checkmark : .none
            return cell
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch self.sections[indexPath.section] {
        case .session:
            if self.sessionRows[indexPath.row].showsTokens {
                self.view.endEditing(true)
                self.viewController.showSession(self.serviceName) // the whole tokens
            }
        case .testRequest:
            self.testRequest()
        case .signOut:
            self.signOut()
        case .application:
            break
        case .urlHandlers:
            self.view.endEditing(true)
            self.urlHandlerType = self.urlHandlers[indexPath.row].type
            tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)
        }
    }
}

extension FormViewController: UITextFieldDelegate {

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == self.keyTextField {
            self.secretTextField.becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
        }
        return true
    }
}

#elseif os(OSX)
class FormViewController: NSViewController {
    
    var delegate: FormViewControllerDelegate?

    var safariURLHandlerAvailable: Bool {
        if #available(iOS 9.0, *) {
            return true
        }
        return false
    }
    
    override func viewDidLoad() {
        self.keyTextField.text = self.delegate?.key
        self.secretTextField.text = self.delegate?.secret
        
        #if os(iOS)
            safariURLHandlerView.isHidden = !self.safariURLHandlerAvailable
        #endif
        self.urlHandlerType = .`internal`
    }
    

    
    @IBOutlet weak var externalURLHandler: Button!
    @IBOutlet weak var internalURLHandler: Button!
    @IBOutlet var keyTextField: TextField!
    @IBOutlet var secretTextField: TextField!
    #if os(iOS)
    @IBOutlet weak var safariURLHandler: UISwitch!
    @IBOutlet weak var safariURLHandlerView: UITableViewCell!
    @IBOutlet weak var asWebURLHandler: UISwitch!
    #endif

    @IBAction func ok(_ sender: AnyObject?) {
        self.dismiss(sender: sender)

        let key = keyTextField.text
        let secret = secretTextField.text
        let handlerType = urlHandlerType
        delegate?.didValidate(key: key, secret: secret, handlerType: handlerType)
    }

    @IBAction func cancel(_ sender: AnyObject?) {
        self.dismiss(sender: sender)
        delegate?.didCancel()
    }
    
    func dismiss(sender: AnyObject?) {
        #if os(iOS)
            // let parent
        #else
            self.dismiss(sender)
        #endif
    }
    
    @IBAction func urlHandlerChange(_ sender: Button) {
        if sender.isOn {
            if externalURLHandler == sender {
                urlHandlerType = .external
            }
            else if internalURLHandler == sender {
                urlHandlerType = .`internal`
            }
            #if os(iOS)
            if safariURLHandler == sender  {
                urlHandlerType = .safari
            }
            if asWebURLHandler == sender  {
                urlHandlerType = .asWeb
            }
            #endif
        } else {
            // set another...
            if externalURLHandler == sender {
                urlHandlerType = .`internal`
            }
            else if internalURLHandler == sender {
                urlHandlerType = .external
            }
            #if os(iOS)
            if safariURLHandler == sender  {
                urlHandlerType = .`internal`
            }
            if asWebURLHandler == sender  {
                urlHandlerType = .`internal`
            }
            #endif
        }
    }

    var urlHandlerType: URLHandlerType {
        get {
            if externalURLHandler.isOn {
                return .external
            }
            if internalURLHandler.isOn {
                return .`internal`
            }
            #if os(iOS)
            if safariURLHandler.isOn {
                return .safari
            }
            if asWebURLHandler.isOn {
                return .asWeb
            }
            #endif
            return .`internal`
        }
        set {
            switch newValue {
            case .external:
                externalURLHandler.setOn(true, animated: true)
                internalURLHandler.setOn(false, animated: true)
                #if os(iOS)
                safariURLHandler.setOn(false, animated: true)
                asWebURLHandler.setOn(false, animated: true)
                #endif
                break
            case .`internal`:
                internalURLHandler.setOn(true, animated: true)
                externalURLHandler.setOn(false, animated: true)
                #if os(iOS)
                safariURLHandler.setOn(false, animated: true)
                asWebURLHandler.setOn(false, animated: true)
                #endif
                break
            case .safari:
                #if os(iOS)
                safariURLHandler.setOn(true, animated: true)
                asWebURLHandler.setOn(false, animated: true)
                #endif
                externalURLHandler.setOn(false, animated: true)
                internalURLHandler.setOn(false, animated: true)
                break
            case .asWeb:
                #if os(iOS)
                safariURLHandler.setOn(false, animated: true)
                asWebURLHandler.setOn(true, animated: true)
                #endif
                externalURLHandler.setOn(false, animated: true)
                internalURLHandler.setOn(false, animated: true)
                break
            }
        }
    }
    
}

#endif
