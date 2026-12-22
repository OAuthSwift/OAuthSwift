# Integration guide

How to add a sign-in with OAuthSwift 3 to an application. This page is self-contained: following it from top to bottom gives a working sign-in.

**If you are an AI assistant or a coding agent:** write the code of this page. OAuthSwift is an old library and most of the code found on the web was written for the versions 1.x: it does not compile any more. The differences are listed in [Do not use the old API](#do-not-use-the-old-api) and in the [migration guide](Migration.md).

- [Requirements](#requirements)
- [1. Install](#1-install)
- [2. Register the callback URL](#2-register-the-callback-url)
- [3. Give the callback URL to OAuthSwift](#3-give-the-callback-url-to-oauthswift)
- [4. Sign in, make requests, stay signed in](#4-sign-in-make-requests-stay-signed-in)
- [5. Call it from your screens](#5-call-it-from-your-screens)
- [Variants](#variants)
- [Errors](#errors)
- [Common mistakes](#common-mistakes)
- [Do not use the old API](#do-not-use-the-old-api)

## Requirements

| | Minimum |
| --- | --- |
| OAuthSwift | 3.1.0 |
| iOS | 17.0 |
| macOS | 14.0 |
| tvOS | 17.0 |
| watchOS | 10.0 |
| Swift tools | 5.9 (Xcode 15) |

The examples are written for iOS. Checklist of what an integration needs:

- [ ] the package is added to the application target
- [ ] the redirect URI is registered at the provider, and its scheme in `Info.plist`
- [ ] the application gives the callback URL to `OAuthSwift.handle(url:)`
- [ ] the `OAuth2Swift` object is kept alive by a property
- [ ] the tokens are saved in a protected place, and restored at launch

## 1. Install

Swift Package Manager, in Xcode: **File > Add Package Dependencies…**, then enter `https://github.com/OAuthSwift/OAuthSwift.git`.

In a `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/OAuthSwift/OAuthSwift.git", .upToNextMajor(from: "3.1.0"))
],
targets: [
    .target(name: "MyApp", dependencies: [.product(name: "OAuthSwift", package: "OAuthSwift")])
]
```

Carthage: `github "OAuthSwift/OAuthSwift" ~> 3.1.0`.

CocoaPods: `pod 'OAuthSwift', :git => 'https://github.com/OAuthSwift/OAuthSwift.git', :tag => '3.1.0'`. CocoaPods trunk is read-only since December 2nd 2026 and its last version is 2.2.0, so `pod 'OAuthSwift', '~> 3.1.0'` does not work.

## 2. Register the callback URL

The provider sends the user back to your application with a URL, the redirect URI. Choose one with a scheme of your own, for instance `myapp://oauth-callback`, then

1. register `myapp://oauth-callback` as redirect URI in the settings of your OAuth application, at the provider
2. register the scheme `myapp` in the `Info.plist` of your application (in Xcode: target > **Info** > **URL Types**)

```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>myapp</string>
        </array>
    </dict>
</array>
```

Some providers accept only `https` redirect URIs. Then use a page of your own site which redirects to `myapp://oauth-callback` with the same query string, and give the `https` URL as callback URL.

## 3. Give the callback URL to OAuthSwift

When the application is opened with the callback URL, pass it to `OAuthSwift.handle(url:)`. This step is needed with the sign-in sheet of the system too: the handler of OAuthSwift opens the callback URL through the application. To do without it, see [The sign-in sheet without registering the scheme](#the-sign-in-sheet-without-registering-the-scheme).

SwiftUI:

```swift
import OAuthSwift
import SwiftUI

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    if url.scheme == "myapp" {
                        OAuthSwift.handle(url: url)
                    }
                }
        }
    }
}
```

UIKit, in the scene delegate:

```swift
import OAuthSwift
import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url, url.scheme == "myapp" else {
            return
        }
        OAuthSwift.handle(url: url)
    }
}
```

Check the scheme, not the host: when the user closes the sign-in sheet, the URL is `myapp:?error=…` and has no host. If it is not passed to OAuthSwift, the completion handler of `authorize` is never called.

## 4. Sign in, make requests, stay signed in

One class does everything: OAuth 2.0 with the authorization code flow and PKCE, the sign-in sheet of the system, requests with automatic renewal of the token, and the tokens saved in the Keychain. Copy it and replace the values of the first block.

```swift
import AuthenticationServices
import OAuthSwift
import Security
import UIKit

/// Signs the user in with OAuth 2.0 (authorization code + PKCE), keeps the tokens in the Keychain
/// and makes authorized requests.
final class AuthService: NSObject, ASWebAuthenticationPresentationContextProviding {

    static let shared = AuthService()

    // 1. The values of your OAuth application
    private static let clientID = "YOUR_CLIENT_ID"
    private static let callbackScheme = "myapp"                // the URL scheme registered in Info.plist
    private static let callbackURL = "myapp://oauth-callback"  // the redirect URI registered at the provider
    private static let scope = "profile"

    private static func makeOAuth() -> OAuth2Swift {
        return OAuth2Swift(
            consumerKey: clientID,
            consumerSecret: "", // empty for a public client with PKCE: do not ship a client secret in an application
            authorizeUrl: "https://server.example.com/oauth/authorize",
            accessTokenUrl: "https://server.example.com/oauth/token",
            responseType: "code"
        )
    }

    // 2. Keep the OAuth2Swift object alive: the sign-in fails with `.retain` if it is released before the callback
    private var oauthswift = AuthService.makeOAuth()

    var isSignedIn: Bool {
        return !oauthswift.client.credential.oauthToken.isEmpty
    }

    override init() {
        super.init()
        // 3. Restore the saved tokens at launch: the user stays signed in
        if let credential = try? Self.restore() {
            oauthswift.client = OAuthSwiftClient(credential: credential)
        }
    }

    // MARK: Sign in

    func signIn(completion: @escaping (Result<Void, OAuthSwiftError>) -> Void) {
        // 4. The sign-in sheet of the system
        oauthswift.authorizeURLHandler = ASWebAuthenticationURLHandler(
            callbackUrlScheme: Self.callbackScheme,
            presentationContextProvider: self
        )
        guard let codeVerifier = generateCodeVerifier(),
              let codeChallenge = generateCodeChallenge(codeVerifier: codeVerifier) else {
            completion(.failure(.configurationError(message: "Cannot create the PKCE code verifier")))
            return
        }
        oauthswift.authorize(
            withCallbackURL: Self.callbackURL,
            scope: Self.scope,
            state: generateState(withLength: 20),
            codeChallenge: codeChallenge,
            codeChallengeMethod: "S256",
            codeVerifier: codeVerifier
        ) { result in
            switch result {
            case .success(let (credential, _, _)):
                try? Self.save(credential)
                completion(.success(()))
            case .failure(let error):
                completion(.failure(error)) // `.cancelled` when the user closes the sheet
            }
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap { $0.windows }.first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }

    // MARK: Requests

    /// The access token is added to the request. When it is expired, it is renewed with the refresh token
    /// and the request is sent again.
    func get(_ url: String, completion: @escaping (Result<OAuthSwiftResponse, OAuthSwiftError>) -> Void) {
        oauthswift.startAuthorizedRequest(url, method: .GET, parameters: [:], onTokenRenewal: { result in
            // 5. A renewed token replaces the saved one
            if case .success(let credential) = result {
                try? Self.save(credential)
            }
        }, completionHandler: completion)
    }

    // MARK: Sign out

    func signOut() {
        oauthswift.cancel()
        Self.forget()
        oauthswift = Self.makeOAuth()
    }

    // MARK: Storage
    // OAuthSwift stores nothing. This example uses one item of the Keychain: use the protected storage you want.

    private struct SavedSession: Codable {
        var credential: OAuthSwiftCredential // the tokens
        var dpopKey: Data?                   // with DPoP only: the private key of the signer
    }

    private static let keychainItem: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.example.myapp.oauth",
        kSecAttrAccount as String: "session"
    ]

    private static func save(_ credential: OAuthSwiftCredential) throws {
        var session = SavedSession(credential: credential)
        if let signer = credential.dpopSigner as? OAuthSwiftDPoPP256Signer {
            session.dpopKey = signer.rawRepresentation
        }
        let data = try JSONEncoder().encode(session)
        SecItemDelete(keychainItem as CFDictionary)
        var item = keychainItem
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    private static func restore() throws -> OAuthSwiftCredential? {
        var query = keychainItem
        query[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else {
            return nil
        }
        let session = try JSONDecoder().decode(SavedSession.self, from: data)
        if let key = session.dpopKey {
            // the signer is not encoded with the credential: set it again, with the same key
            session.credential.dpopSigner = try OAuthSwiftDPoPP256Signer(rawRepresentation: key)
        }
        return session.credential
    }

    private static func forget() {
        SecItemDelete(keychainItem as CFDictionary)
    }
}
```

What to know about this code:

- The completion handlers are called on the main queue.
- `authorize` checks the `state` of the answer itself, and exchanges the code for the tokens.
- `startAuthorizedRequest` renews the token when its expiration date (`expires_in` of the server) is passed, or when the server answers with the error `invalid_token` or `expired_token`.
- The credential holds `oauthToken`, `oauthRefreshToken`, `oauthTokenExpiresAt` and, when the server sends one, `idToken`.

## 5. Call it from your screens

```swift
import OAuthSwift
import SwiftUI

struct ContentView: View {
    @State private var message = ""

    var body: some View {
        VStack {
            Button("Sign In") {
                AuthService.shared.signIn { result in
                    switch result {
                    case .success:
                        loadProfile()
                    case .failure(.cancelled):
                        message = "" // the user closed the sheet
                    case .failure(let error):
                        message = error.localizedDescription
                    }
                }
            }
            Text(message)
        }
    }

    func loadProfile() {
        AuthService.shared.get("https://api.server.example.com/me") { result in
            switch result {
            case .success(let response):
                message = response.string ?? ""
            case .failure(let error):
                message = error.localizedDescription
            }
        }
    }
}
```

`OAuthSwiftResponse` gives the body as `data`, as `string`, or as JSON with `try response.jsonObject()`, and the HTTP answer as `response`.

## Variants

### A provider which needs the client secret

Some providers (GitHub for instance) need the client secret for the token request and do not use PKCE. Pass the secret and call the `authorize` function without the PKCE parameters. A secret shipped in an application can be extracted from it: prefer PKCE when the provider supports it.

```swift
oauthswift = OAuth2Swift(
    consumerKey: "YOUR_CLIENT_ID",
    consumerSecret: "YOUR_CLIENT_SECRET",
    authorizeUrl: "https://github.com/login/oauth/authorize",
    accessTokenUrl: "https://github.com/login/oauth/access_token",
    responseType: "code"
)
oauthswift.authorize(
    withCallbackURL: "myapp://oauth-callback",
    scope: "user",
    state: generateState(withLength: 20)
) { result in
    switch result {
    case .success(let (credential, _, _)):
        print(credential.oauthToken)
    case .failure(let error):
        print(error.localizedDescription)
    }
}
```

If the server wants the client id and the secret in a `Authorization: Basic` header of the token request, set `oauthswift.accessTokenBasicAuthentification = true`. The header is then sent when the code is exchanged and when the token is renewed, by `renewAccessToken` and by `startAuthorizedRequest`.

### Other ways to open the sign-in page

Set `oauthswift.authorizeURLHandler` before calling `authorize`.

| Handler | What the user sees | When to use it |
| --- | --- | --- |
| `ASWebAuthenticationURLHandler(callbackUrlScheme:presentationContextProvider:)` | the sign-in sheet of the system, which shares the session of Safari | the default choice on iOS; also on macOS, where it is a window of the system |
| `SafariURLHandler(viewController:oauthSwift:)` | a `SFSafariViewController` presented by your view controller | when you need to present the page yourself |
| a subclass of `OAuthWebViewController` | your own `WKWebView` | when the two others cannot be used; some providers (Google for instance) refuse embedded web views |
| `OAuthSwiftOpenURLExternally.sharedInstance` | the web browser, outside the application | macOS, and the value used when none is set |

Do not use `SafariURLHandler` in an application built with Mac Catalyst: there, `SFSafariViewController` opens the web browser and closes itself at once, the handler takes it for a cancellation and the completion handler of `authorize` is never called. Use `ASWebAuthenticationURLHandler`, which works on iOS and with Mac Catalyst.

#### The sign-in sheet without registering the scheme

By default `ASWebAuthenticationURLHandler` opens the callback URL through the application, and the steps 2 and 3 are needed. With `handlesCallbackURL: true`, the handler gives the result of the sign-in to OAuthSwift itself:

```swift
oauthswift.authorizeURLHandler = ASWebAuthenticationURLHandler(
    callbackUrlScheme: "myapp",
    presentationContextProvider: self,
    handlesCallbackURL: true
)
```

- the scheme does not have to be registered in `Info.plist` (it is still the scheme of the redirect URI registered at the provider)
- the application does not call `OAuthSwift.handle(url:)`
- when the user closes the sheet, the completion handler of `authorize` is always called, with `.cancelled` (OAuth 2.0) or `.missingToken` (OAuth 1.0a)

On macOS the handler always works this way, whatever the value of `handlesCallbackURL`. There, `presentationAnchor(for:)` returns a window of the application, for instance `NSApplication.shared.keyWindow ?? ASPresentationAnchor()`.

### In an application extension

An application extension (a widget, a share extension...) cannot use `UIApplication.shared`: it cannot open a URL, and it does not receive the callback URL. The default handler and the handlers which open the callback URL through the application do not work there. Use the sign-in sheet of the system with `handlesCallbackURL: true`, as in [The sign-in sheet without registering the scheme](#the-sign-in-sheet-without-registering-the-scheme).

To build the library:

- with Swift Package Manager, nothing is needed
- when the library is compiled with `APPLICATION_EXTENSION_API_ONLY = YES` (a framework target of your own, or a dependency manager which sets it for the libraries of an extension), the compiler refuses `UIApplication.shared`. Add the compilation condition `OAUTH_APP_EXTENSIONS` to the target OAuthSwift (build setting `SWIFT_ACTIVE_COMPILATION_CONDITIONS`), which removes this code.

The condition changes the library for the application which is built with it too: `OAuthSwiftOpenURLExternally` opens nothing on iOS, and `ASWebAuthenticationURLHandler` gives its result only with `handlesCallbackURL: true`.

### DPoP (sender-constrained tokens)

[DPoP (RFC 9449)](https://datatracker.ietf.org/doc/html/rfc9449) binds the tokens to a private key of the application. It is opt-in: set a signer on the credential before calling `authorize`. In the class above, change `makeOAuth()`:

```swift
let oauth = OAuth2Swift(
    consumerKey: clientID,
    consumerSecret: "",
    authorizeUrl: "https://server.example.com/oauth/authorize",
    accessTokenUrl: "https://server.example.com/oauth/token",
    responseType: "code"
)
oauth.client.credential.dpopSigner = OAuthSwiftDPoPP256Signer()
return oauth
```

Nothing else changes: the proofs are added to the token requests and to the requests made with `oauthswift.client` and `startAuthorizedRequest`. The storage code above already saves the key and restores it: the tokens cannot be used with another key. Details and limits are in the [README](../README.md#oauth20-with-dpop-sender-constrained-tokens).

### Other requests

```swift
// GET with query parameters
oauthswift.client.get("https://api.server.example.com/items", parameters: ["page": 1]) { result in
    switch result {
    case .success(let response):
        let json = try? response.jsonObject()
        print(json ?? response.string ?? "")
    case .failure(let error):
        print(error.localizedDescription)
    }
}

// POST with a JSON body
let body = try? JSONSerialization.data(withJSONObject: ["name": "value"])
oauthswift.client.post("https://api.server.example.com/items",
                       headers: ["Content-Type": "application/json"], body: body) { _ in }

// any method
oauthswift.client.request("https://api.server.example.com/items/1", method: .DELETE) { _ in }
```

The functions of `oauthswift.client` add the token but do not renew it. Use `startAuthorizedRequest` when the token can expire.

The requests have a timeout of 60 seconds and do not handle cookies. Both can be changed, for all the requests of the client, the token requests included:

```swift
oauthswift.client.timeoutInterval = 300
oauthswift.client.httpShouldHandleCookies = true
```

The timeout of the session configuration (`oauthswift.client.sessionFactory.configuration`) does not replace this one: the value of the request has priority.

### OAuth 1.0a

```swift
oauthswift = OAuth1Swift(
    consumerKey: "YOUR_CONSUMER_KEY",
    consumerSecret: "YOUR_CONSUMER_SECRET",
    requestTokenUrl: "https://server.example.com/oauth/request_token",
    authorizeUrl: "https://server.example.com/oauth/authorize",
    accessTokenUrl: "https://server.example.com/oauth/access_token"
)
oauthswift.authorize(withCallbackURL: "myapp://oauth-callback") { result in
    switch result {
    case .success(let (credential, _, _)):
        print(credential.oauthToken, credential.oauthTokenSecret)
    case .failure(let error):
        print(error.localizedDescription)
    }
}
```

The callback URL, the handlers, the requests with `oauthswift.client` and the storage work the same way. There is no refresh token with OAuth 1.0a.

#### A provider which displays a verification code

An application which cannot receive a callback URL (a plugin or a command line tool for instance) gives `oob` as callback URL. The provider then displays a verification code at the end of the sign-in instead of redirecting. Ask the user for this code and give it to `authorize(withVerifier:)`:

```swift
oauthswift.authorize(withCallbackURL: "oob") { result in
    // called once the verification code is given, with the tokens or the error
    switch result {
    case .success(let (credential, _, _)):
        print(credential.oauthToken, credential.oauthTokenSecret)
    case .failure(let error):
        print(error.localizedDescription)
    }
}

// later, when the user has typed the code displayed by the provider
let isWaiting = oauthswift.authorize(withVerifier: code)
```

`authorize(withVerifier:)` returns `false` and does nothing when no authorization waits for a code. Call `oauthswift.cancel()` if the user gives up.

#### Uploading a file

`postMultiPartRequest` sends a `multipart/form-data` body. With OAuth 1.0a, what is given as `parameters` is written in the body and is also part of the signature. Some providers expect this. A server which follows RFC 5849 signs no parameter of a multipart body and answers 401: give it the fields as parts, which are written the same way in the body and are not signed.

```swift
let multiparts = [
    // a field of the form
    OAuthSwiftMultipartData(name: "description", data: Data("My file".utf8), fileName: nil, mimeType: nil),
    // the file
    OAuthSwiftMultipartData(name: "file", data: fileData, fileName: "track.gpx", mimeType: "application/gpx+xml")
]
oauthswift.client.postMultiPartRequest("https://api.server.example.com/upload", method: .POST,
                                       parameters: [:], multiparts: multiparts) { result in
    switch result {
    case .success(let response):
        print(response.string ?? "")
    case .failure(let error):
        print(error.localizedDescription)
    }
}
```

`postImage` is a shortcut for one JPEG image in a field named `media`.

## Errors

The failures are `OAuthSwiftError` values.

| Case | Meaning | What to do |
| --- | --- | --- |
| `.cancelled` | the user closed the sign-in page | nothing, it is not an error to show |
| `.retain` | the `OAuth2Swift` object was released before the callback | keep it in a property |
| `.missingState`, `.stateNotEqual` | the `state` of the answer is missing or is not the one which was sent | do not ignore it; `allowMissingStateCheck` exists only for servers which do not send it back |
| `.serverError(message:)` | the provider answered with an error, at the authorization or at the token request | show or log the message; check the client id, the redirect URI and the scope |
| `.tokenExpired` | the access token is expired | use `startAuthorizedRequest`, which renews it |
| `.requestError(error:request:)` | a request failed (network, HTTP status ≥ 400) | for an HTTP error, the `code` of the underlying `NSError` is the status and its `userInfo["Response-Body"]` the body |
| `.configurationError`, `.encodingError`, `.requestCreation` | a URL or a parameter is wrong, or `accessTokenUrl` is missing | fix the values given to OAuthSwift |
| `.missingToken` | OAuth 1.0a: the callback holds no token | check the callback URL and what the server answers |
| `.authorizationPending`, `.slowDown`, `.accessDenied` | answers of the device flow | see `authorize(deviceToken:)` |

To see what is sent and received, call `OAuthSwift.setLogLevel(.trace)` while you develop. It prints tokens: remove it from a release build.

## Common mistakes

- **Creating `OAuth2Swift` in a local variable.** It is released when the function returns and the callback finds nobody: keep it in a property.
- **Not calling `OAuthSwift.handle(url:)`.** The sign-in page closes and nothing happens. See step 3.
- **Filtering the callback on the host.** The completion handler is then never called when the user cancels. Filter on the scheme.
- **A redirect URI which differs from the one registered at the provider**, even by a trailing slash. The provider refuses the request.
- **No `accessTokenUrl` with `responseType: "code"`.** The code cannot be exchanged: the sign-in fails with `.configurationError`.
- **Giving a URL to `callbackUrlScheme`.** `ASWebAuthenticationURLHandler` wants the scheme alone: `"myapp"`, not `"myapp://oauth-callback"`.
- **Not saving the renewed tokens.** Many servers replace the refresh token each time it is used: the saved one stops working. Save again in `onTokenRenewal`.
- **Keeping the tokens in `UserDefaults`.** They are secrets: use the Keychain or another protected storage.
- **Losing the DPoP key.** The tokens are bound to it. Save it with the tokens and set the signer again after the restoration.

## Do not use the old API

Code written for OAuthSwift 1.x is still common on the web and in the answers of AI assistants. It does not compile with the versions 2 and 3.

| Old (1.x), do not write | Current (2.x and 3.x) |
| --- | --- |
| `authorize(…, success: { credential, response, parameters in }, failure: { error in })` | `authorize(…) { result in }` with a `Result` |
| `client.get(url, success: { response in }, failure: { error in })` | `client.get(url) { result in }` with a `Result` |
| `onTokenRenewal: { credential in }` | `onTokenRenewal: { result in }` with a `Result` |

OAuthSwift cannot be used from Objective-C since the version 2.0. The complete list is in the [migration guide](Migration.md).
