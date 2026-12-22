//
//  ASWebAuthenticationURLHandler.swift
//  OAuthSwift
//
//  Created by phimage on 01/11/2019.
//  Copyright © 2019 Dongri Jin, Marchand Eric. All rights reserved.
//

#if os(iOS) || os(macOS)

import AuthenticationServices
import Foundation

@available(iOS 13.0, macCatalyst 13.0, macOS 10.15, *)
open class ASWebAuthenticationURLHandler: OAuthSwiftURLHandlerType {
    var webAuthSession: ASWebAuthenticationSession!
    let prefersEphemeralWebBrowserSession: Bool
    let callbackUrlScheme: String
    let handlesCallbackURL: Bool

    weak var presentationContextProvider: ASWebAuthenticationPresentationContextProviding?

    /// - Parameters:
    ///   - callbackUrlScheme: the scheme of the callback URL, alone: `"myapp"`, not `"myapp://oauth-callback"`.
    ///   - presentationContextProvider: gives the window which presents the sign-in sheet.
    ///   - prefersEphemeralWebBrowserSession: if true, the sheet does not share the cookies of the browser.
    ///   - handlesCallbackURL: if true, the handler gives the result of the sign-in (the callback URL, or the cancellation)
    ///     to `OAuthSwift.handle(url:)` itself. The scheme does not have to be registered in `Info.plist`,
    ///     and the application does not have to call `OAuthSwift.handle(url:)`.
    ///     If false (default), the result is opened as a URL through the application, which must give it to `OAuthSwift.handle(url:)`.
    ///     On macOS the handler always gives the result itself, whatever this value.
    public init(callbackUrlScheme: String, presentationContextProvider: ASWebAuthenticationPresentationContextProviding?, prefersEphemeralWebBrowserSession: Bool = false, handlesCallbackURL: Bool = false) {
        self.callbackUrlScheme = callbackUrlScheme
        self.presentationContextProvider = presentationContextProvider
        self.prefersEphemeralWebBrowserSession = prefersEphemeralWebBrowserSession
        self.handlesCallbackURL = handlesCallbackURL
    }

    public func handle(_ url: URL) {
        webAuthSession = ASWebAuthenticationSession(
            url: url,
            callbackURLScheme: callbackUrlScheme,
            completionHandler: { callback, error in
                self.sessionDidComplete(callbackURL: callback, error: error)
        })
        webAuthSession.presentationContextProvider = presentationContextProvider
        webAuthSession.prefersEphemeralWebBrowserSession = prefersEphemeralWebBrowserSession

        _ = webAuthSession.start()
        OAuthSwift.log?.trace("ASWebAuthenticationSession is started")

    }

    /// Gives the result of the session to OAuthSwift: the callback URL, or a URL which describes the error
    func sessionDidComplete(callbackURL: URL?, error: Error?) {
        if let error = error {
            let msg = error.localizedDescription.addingPercentEncoding(withAllowedCharacters: .urlHostAllowed)
            let errorDomain = (error as NSError).domain
            let errorCode = (error as NSError).code
            let urlString = "\(self.callbackUrlScheme):?error=\(msg ?? "UNKNOWN")&error_domain=\(errorDomain)&error_code=\(errorCode)"
            let url = URL(string: urlString)!
            self.open(url)
        } else if let successURL = callbackURL {
            self.open(successURL)
        }
    }

    private func open(_ url: URL) {
        #if os(macOS)
        OAuthSwift.handle(url: url)
        #else
        if self.handlesCallbackURL {
            OAuthSwift.handle(url: url)
            return
        }
        #if !OAUTH_APP_EXTENSIONS
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
        #endif
        #endif
    }
}

@available(iOS 13.0, macCatalyst 13.0, macOS 10.15, *)
extension ASWebAuthenticationURLHandler {
    static func isCancelledError(domain: String, code: Int) -> Bool {
        return domain == ASWebAuthenticationSessionErrorDomain &&
            code == ASWebAuthenticationSessionError.canceledLogin.rawValue
    }
}
#endif
