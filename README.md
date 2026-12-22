<p align="center">
  <img src="Assets/OAuthSwift-icon.png?raw=true" alt="OAuthSwift" width="180" height="180"/>
</p>

# OAuthSwift

Swift based OAuth library for iOS, macOS, tvOS, watchOS and visionOS.

Requires iOS 17.0, macOS 14.0, tvOS 17.0 or watchOS 10.0.

- New to OAuthSwift? Follow the [integration guide](Docs/Integration.md): a complete sign-in, step by step.
- Updating from an older version? Read the [migration guide](Docs/Migration.md).

## Support OAuth1.0, OAuth2.0

Twitter, Flickr, Github, Instagram, Foursquare, Fitbit, Withings, Linkedin, Dropbox, Dribbble, Salesforce, BitBucket, GoogleDrive, Smugmug, Intuit, Zaim, Tumblr, Slack, Uber, Facebook, Spotify, SoundCloud, Twitch, Reddit, etc

## Installation

OAuthSwift is packaged as a Swift framework. Currently this is the simplest way to add it to your app:

* Drag OAuthSwift.xcodeproj to your project in the Project Navigator.
* Select your project and then your app target. Open the Build Phases panel.
* Expand the Target Dependencies group, and add OAuthSwift framework.
* import OAuthSwift whenever you want to use OAuthSwift.

### Support Carthage

* Install Carthage (https://github.com/Carthage/Carthage)
* Create `Cartfile` file

```text
github "OAuthSwift/OAuthSwift" ~> 3.1.0
```

* Run `carthage update`.
* On your application targets’ “General” settings tab, in the “Frameworks, Libraries, and Embedded Content”
section, drag and drop OAuthSwift.framework from the Carthage/Build/iOS folder on disk.

### Support CocoaPods

CocoaPods trunk is read-only since December 2nd 2026, and the last version on trunk is 2.2.0. For the versions 3, give the Git tag in the `Podfile`:

```ruby
platform :ios, '17.0'
use_frameworks!

pod 'OAuthSwift', :git => 'https://github.com/OAuthSwift/OAuthSwift.git', :tag => '3.1.0'
```

### Swift Package Manager Support

```swift
import PackageDescription

let package = Package(
    name: "MyApp",
    dependencies: [
        .package(name: "OAuthSwift",
            url: "https://github.com/OAuthSwift/OAuthSwift.git",
            .upToNextMajor(from: "3.1.0"))
    ]
)
```

### Old versions

#### Swift 3

Use the `swift3` branch, or the tag `1.1.2` on main branch

#### Swift 4

Use the tag `1.2.0` on main branch

#### Objective-C

Use the tag `1.4.1` on main branch

## How to

### Setting URL Schemes

In info tab of your target
![Image](Assets/URLSchemes.png "Image")
Replace oauth-swift by your application name

### Handle URL in AppDelegate

- On iOS implement `UIApplicationDelegate` method

```swift
func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey  : Any] = [:]) -> Bool {
  if url.scheme == "oauth-swift" {
    OAuthSwift.handle(url: url)
  }
  return true
}
```

- On iOS 13, UIKit will notify `UISceneDelegate` instead of `UIApplicationDelegate`.
- Implement `UISceneDelegate` method

```swift
func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else {
            return
        }
        if url.scheme == "oauth-swift" {
            OAuthSwift.handle(url: url)
        }
}
```

Check the scheme of the URL, not its host: when the user closes the sign-in sheet of `ASWebAuthenticationURLHandler`, the URL has no host. If it is not given to `OAuthSwift.handle(url:)`, the completion handler of `authorize` is never called.

:warning: Any other application may try to open a URL with your url scheme. So you can check the source application, for instance for safari controller :

```swift
if options[.sourceApplication] as? String == "com.apple.SafariViewService" {
```

- On macOS you must register a handler on `NSAppleEventManager` for event type `kAEGetURL` (see demo code)

```swift
func applicationDidFinishLaunching(_ aNotification: NSNotification) {
    NSAppleEventManager.shared().setEventHandler(self, andSelector:#selector(AppDelegate.handleGetURL(event:withReplyEvent:)), forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
}
func handleGetURL(event: NSAppleEventDescriptor!, withReplyEvent: NSAppleEventDescriptor!) {
    if let urlString = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue, let url = URL(string: urlString) {
        OAuthSwift.handle(url: url)
    }
}
```

### Authorize with OAuth1.0

```swift
// create an instance and retain it
oauthswift = OAuth1Swift(
    consumerKey:    "********",
    consumerSecret: "********",
    requestTokenUrl: "https://api.twitter.com/oauth/request_token",
    authorizeUrl:    "https://api.twitter.com/oauth/authorize",
    accessTokenUrl:  "https://api.twitter.com/oauth/access_token"
)
// authorize
let handle = oauthswift.authorize(
    withCallbackURL: "oauth-swift://oauth-callback/twitter") { result in
    switch result {
    case .success(let (credential, response, parameters)):
      print(credential.oauthToken)
      print(credential.oauthTokenSecret)
      print(parameters["user_id"])
      // Do your request
    case .failure(let error):
      print(error.localizedDescription)
    }             
}
```

### OAuth1 with a verification code (out-of-band)

When the application cannot receive a callback URL, give `oob` as callback URL. The provider displays a verification code at the end of the sign-in: ask the user for it and give it to `authorize(withVerifier:)`.

```swift
// authorize: the completion handler is called once the verification code is given
oauthswift.authorize(withCallbackURL: "oob") { result in
    switch result {
    case .success(let (credential, response, parameters)):
      print(credential.oauthToken)
      print(credential.oauthTokenSecret)
    case .failure(let error):
      print(error.localizedDescription)
    }
}

// later, when the user has typed the code displayed by the provider
oauthswift.authorize(withVerifier: code)
```

### OAuth1 without authorization

No urls to specify here

```swift
// create an instance and retain it
oauthswift = OAuth1Swift(
    consumerKey:    "********",
    consumerSecret: "********"
)
// do your HTTP request without authorize
oauthswift.client.get("https://api.example.com/foo/bar") { result in
    switch result {
    case .success(let response):
        //....
    case .failure(let error):
        //...
    }
}
```

### Authorize with OAuth2.0

```swift
// create an instance and retain it
oauthswift = OAuth2Swift(
    consumerKey:    "********",
    consumerSecret: "********",
    authorizeUrl:   "https://github.com/login/oauth/authorize",
    accessTokenUrl: "https://github.com/login/oauth/access_token",
    responseType:   "code"
)
let handle = oauthswift.authorize(
    withCallbackURL: "oauth-swift://oauth-callback/github",
    scope: "user", state: generateState(withLength: 20)) { result in
    switch result {
    case .success(let (credential, response, parameters)):
      print(credential.oauthToken)
      // Do your request
    case .failure(let error):
      print(error.localizedDescription)
    }
}
```

### Authorize with OAuth2.0 and proof key flow (PKCE)

```swift
// create an instance and retain it
oauthswift = OAuth2Swift(
    consumerKey:    "********",
    consumerSecret: "********",
    authorizeUrl:   "https://server.com/oauth/authorize",
    accessTokenUrl: "https://server.com/oauth/token", // needed to exchange the code for the tokens
    responseType:   "code"
)
oauthswift.accessTokenBasicAuthentification = true

guard let codeVerifier = generateCodeVerifier() else {return}
guard let codeChallenge = generateCodeChallenge(codeVerifier: codeVerifier) else {return}

let handle = oauthswift.authorize(
    withCallbackURL: "myApp://callback/",
    scope: "requestedScope", 
    state:"State01",
    codeChallenge: codeChallenge,
    codeChallengeMethod: "S256",
    codeVerifier: codeVerifier) { result in
    switch result {
    case .success(let (credential, response, parameters)):
      print(credential.oauthToken)
      // Do your request
    case .failure(let error):
      print(error.localizedDescription)
    }
}
```

### OAuth2.0 with DPoP (sender-constrained tokens)

[DPoP (RFC 9449)](https://datatracker.ietf.org/doc/html/rfc9449) binds the access and refresh tokens to a private key owned by your application, so a stolen token cannot be used without this key.

DPoP is opt-in: nothing changes unless you set a signer on the credential.

```swift
// create an instance and retain it
oauthswift = OAuth2Swift(
    consumerKey:    "********",
    consumerSecret: "",
    authorizeUrl:   "https://server.com/oauth/authorize",
    accessTokenUrl: "https://server.com/oauth/token",
    responseType:   "code"
)
// enable DPoP before authorizing
let signer = OAuthSwiftDPoPP256Signer()
oauthswift.client.credential.dpopSigner = signer

// then authorize (PKCE recommended) and do your requests as usual
oauthswift.startAuthorizedRequest("https://api.server.com/resource", method: .GET, parameters: [:]) { result in
    // ...
}
```

When a signer is set, OAuthSwift

- adds a `DPoP` proof to the token requests (authorization code, refresh token, ...) and to the requests made with `oauthswift.client`
- sends the access token with the `DPoP` authorization scheme, or as `Bearer` token if the server answers with `token_type` `Bearer` because it does not support DPoP
- sends a request again, once, when the server asks for a nonce (`use_dpop_nonce`), and reuses the last `DPoP-Nonce` of each server for the next requests

The tokens are only usable with the key which requested them, so keep the key as long as you keep the tokens. The signer is not encoded with the credential: store it yourself in a secure place, and set it again when you restore the credential.

```swift
// save signer.rawRepresentation into the Keychain (this is the private key), then later
let credential = // ... your restored OAuthSwiftCredential
credential.dpopSigner = try OAuthSwiftDPoPP256Signer(rawRepresentation: keyFromKeychain)
```

A complete example is in [Save the tokens to stay signed in](#save-the-tokens-to-stay-signed-in).

To use another kind of key (Secure Enclave, older OS versions, another algorithm) implement `OAuthSwiftDPoPSigner`: it provides the public key as JWK and signs the proofs.

Limits

- If you set your own `credential.headersFactory`, it replaces the headers creation and DPoP is not applied.
- The `dpop_jkt` authorization parameter is not added automatically, pass it into `parameters` of `authorize` if your server needs it.
- If you sign requests outside of `oauthswift.client` using `credential.makeHeaders`, call `credential.updateDPoPNonce(from: response)` with the responses to keep the server nonces up to date.

See demo for more examples

### Handle authorize URL
The authorize URL allows the user to connect to a provider and give access to your application.

By default this URL is opened into the external web browser (ie. safari), but apple does not allow it for app-store iOS applications.

To change this behavior you must set an `OAuthSwiftURLHandlerType`, simple protocol to handle an `URL`

```swift
oauthswift.authorizeURLHandler = ..
```

#### Use the ASWebAuthenticationSession (iOS, macOS)

A default implementation of `OAuthSwiftURLHandlerType` is provided using the `ASWebAuthenticationSession`, the sign-in sheet of the system.

```swift
oauthswift.authorizeURLHandler = ASWebAuthenticationURLHandler(
    callbackUrlScheme: "oauth-swift", // the scheme of your callback URL
    presentationContextProvider: self // an ASWebAuthenticationPresentationContextProviding, your view controller for instance
)
```

By default the handler opens the callback URL through the application, which gives it to `OAuthSwift.handle(url:)` as described above. With `handlesCallbackURL: true`, the handler gives the result of the sign-in to OAuthSwift itself: the URL scheme does not have to be registered in `Info.plist`, the application does not call `OAuthSwift.handle(url:)`, and a cancellation is always reported.

```swift
oauthswift.authorizeURLHandler = ASWebAuthenticationURLHandler(
    callbackUrlScheme: "oauth-swift",
    presentationContextProvider: self,
    handlesCallbackURL: true
)
```

On macOS the handler always works this way. The sign-in page is displayed in a window of the system, which closes itself, instead of a tab of the web browser.

#### Use the SFSafariViewController

Another one is provided using the `SFSafariViewController`, with automatic view dismiss.

```swift
oauthswift.authorizeURLHandler = SafariURLHandler(viewController: self, oauthSwift: oauthswift)
```

Of course you can create your own class or customize the controller by setting the variable `SafariURLHandler#factory`.

Do not use `SafariURLHandler` in an application built with Mac Catalyst: `SFSafariViewController` opens the web browser and closes itself at once, and the completion handler of `authorize` is never called. Use `ASWebAuthenticationURLHandler` there.

#### Use your own web view

You can embed a web view into your application by providing a controller that displays a `WKWebView`.
Then this controller must implement `OAuthSwiftURLHandlerType` to load the URL into the web view

```swift
func handle(_ url: URL) {
  self.webView.load(URLRequest(url: url))
  ...
```

and present the view (`present(viewController`, `performSegue(withIdentifier: `, ...)
*You can extend `OAuthWebViewController` for a default implementation of view presentation and dismiss, see [WebViewController.swift](/Demo/Common/WebViewController.swift) in the demo*

### Make signed request

Just call HTTP functions of `oauthswift.client`

```swift
oauthswift.client.get("https://api.linkedin.com/v1/people/~") { result in
    switch result {
    case .success(let response):
        let dataString = response.string
        print(dataString)
    case .failure(let error):
        print(error)
    }
}
// same with request method
oauthswift.client.request("https://api.linkedin.com/v1/people/~", method: .GET,
      parameters: [:], headers: [:],
      completionHandler: { ...
```

The requests have a timeout of 60 seconds and do not handle cookies. To change it for all the requests of the client, the token requests included:

```swift
oauthswift.client.timeoutInterval = 300
oauthswift.client.httpShouldHandleCookies = true
```

See more examples in the demo application: [ViewController.swift](/Demo/Common/ViewController.swift)

### Save the tokens to stay signed in

OAuthSwift does not store anything. To keep the user signed in when your application is launched again, save the credential after the sign-in and restore it at launch.

- `OAuthSwiftCredential` holds the tokens. It is `Codable` and supports `NSSecureCoding`.
- With DPoP, save the private key of the signer too (`rawRepresentation`): the tokens cannot be used without it.

**Where you store them is your choice**: the Keychain, a file protected by your application, your own secure storage... The data holds secrets, so choose a protected place. The example uses the Keychain.

```swift
import Security

// What to keep for a signed-in user
struct SavedSession: Codable {
    var credential: OAuthSwiftCredential // the tokens
    var dpopKey: Data?                   // with DPoP only: the private key of the signer
}

// The place of this example: one item of the Keychain. Use the storage you want instead.
let keychainItem: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.example.myapp.oauth",
    kSecAttrAccount as String: "session"
]

// Call it when authorize succeeds, and again each time the tokens are renewed
func save(_ credential: OAuthSwiftCredential) throws {
    var session = SavedSession(credential: credential)
    if let signer = credential.dpopSigner as? OAuthSwiftDPoPP256Signer {
        session.dpopKey = signer.rawRepresentation
    }
    let data = try JSONEncoder().encode(session)

    // Where `data` goes is your choice: replace these lines to store it elsewhere.
    SecItemDelete(keychainItem as CFDictionary)
    var item = keychainItem
    item[kSecValueData as String] = data
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    let status = SecItemAdd(item as CFDictionary, nil)
    guard status == errSecSuccess else {
        throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
}

// Call it when the application is launched: nil means that the user must sign in
func restore() throws -> OAuthSwiftCredential? {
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

// Call it when the user signs out
func forget() {
    SecItemDelete(keychainItem as CFDictionary)
}
```

Then use them with your `oauthswift` object:

```swift
oauthswift = OAuth2Swift(
    consumerKey:    "********",
    consumerSecret: "********",
    authorizeUrl:   "https://server.com/oauth/authorize",
    accessTokenUrl: "https://server.com/oauth/token",
    responseType:   "code"
)
if let credential = try restore() {
    // signed in: no sign-in page, do the requests as usual
    oauthswift.client = OAuthSwiftClient(credential: credential)
} else {
    oauthswift.authorize(withCallbackURL: "oauth-swift://oauth-callback/server", scope: "profile", state: "STATE") { result in
        if case .success(let (credential, _, _)) = result {
            try? save(credential)
        }
    }
}

// a renewed token replaces the saved one
oauthswift.startAuthorizedRequest("https://api.server.com/resource", method: .GET, parameters: [:],
                                  onTokenRenewal: { result in
    if case .success(let credential) = result {
        try? save(credential)
    }
}) { result in
    // ...
}
```

It works the same way with `OAuth1Swift`. The demo application saves the tokens of each service this way: [SessionStore.swift](/Demo/Common/SessionStore.swift)

## OAuth provider pages

* [X (Twitter)](https://docs.x.com/fundamentals/authentication/overview)
* [Flickr](https://www.flickr.com/services/api/auth.oauth.html)
* [Github](https://docs.github.com/en/apps/oauth-apps/building-oauth-apps/authorizing-oauth-apps)
* [Instagram](https://developers.facebook.com/docs/instagram-platform)
* [Foursquare](https://docs.foursquare.com/developer/reference/personalization-apis-authentication)
* [Fitbit](https://developers.google.com/health)
* [Withings](https://developer.withings.com/developer-guide/v3/integration-guide/public-health-data-api/get-access/oauth-web-flow/)
* [LinkedIn](https://learn.microsoft.com/en-us/linkedin/shared/authentication/authentication)
* [Dropbox](https://www.dropbox.com/developers/documentation/http/documentation)
* [Dribbble](https://developer.dribbble.com/v2/#authentication)
* [Salesforce](https://developer.salesforce.com/docs/atlas.en-us.api_rest.meta/api_rest/)
* [BitBucket](https://support.atlassian.com/bitbucket-cloud/docs/use-oauth-on-bitbucket-cloud/)
* [GoogleDrive](https://developers.google.com/workspace/drive/api/reference/rest/v2)
* [Smugmug](https://api.smugmug.com/api/v2/doc/tutorial/authorization.html)
* [Intuit](https://developer.intuit.com/app/developer/qbo/docs/develop/authentication-and-authorization)
* [Zaim](https://dev.zaim.net/)
* [Tumblr](https://www.tumblr.com/docs/en/api/v2#auth)
* [Slack](https://docs.slack.dev/authentication/installing-with-oauth/)
* [Uber](https://developer.uber.com/docs/riders/guides/authentication/introduction)
* [Facebook](https://developers.facebook.com/docs/facebook-login)
* [Spotify](https://developer.spotify.com/documentation/web-api/concepts/authorization)
* [Trello](https://developer.atlassian.com/cloud/trello/guides/rest-api/authorization/)
* [Buffer](https://developers.buffer.com/)
* [SoundCloud](https://developers.soundcloud.com/docs/api/guide#authentication)
* [NounProject](http://api.thenounproject.com/getting_started.html#authentication)
* [Reddit](https://github.com/reddit-archive/reddit/wiki/oauth2)

## Images

The demo application, signing in with GitHub. The keys, the token and the personal data are blurred.

| 1. Services | 2. Key and secret | 3. Sign-in page | 4. Authorization |
| :---: | :---: | :---: | :---: |
| <img src="Assets/screenshot-1.png" alt="List of the services" width="200"/> | <img src="Assets/screenshot-2.png" alt="Key and secret of the application" width="200"/> | <img src="Assets/screenshot-3.png" alt="Sign-in page of GitHub" width="200"/> | <img src="Assets/screenshot-4.png" alt="Authorization page of GitHub" width="200"/> |

| 5. Signed in | 6. Test request | 7. Services, signed in |
| :---: | :---: | :---: |
| <img src="Assets/screenshot-5.png" alt="Session of the service" width="200"/> | <img src="Assets/screenshot-6.png" alt="Response of the test request" width="200"/> | <img src="Assets/screenshot-7.png" alt="List of the services, signed in" width="200"/> |

## Contributing

See [CONTRIBUTING.md](.github/CONTRIBUTING.md)

AI coding agents which work in this repository: see [AGENTS.md](AGENTS.md).

### Demo application

Open `OAuthSwift.xcodeproj` and run the scheme `OAuthSwiftDemo` (iOS) or `OAuthSwiftMacOSDemo` (macOS).

Choose a service, enter the key and the secret of your application, then sign in. To avoid typing them each time, fill them into [Services.plist](/Demo/Common/Services.plist): at the first launch the demo copies this file into `Documents/.oauth/Services.plist`, and reads both files at each launch. A value filled into `Services.plist` of the project wins over the one of the copy. Do not commit your keys.

To add a new service

* add an entry with `consumerKey` and `consumerSecret` into [Services.plist](/Demo/Common/Services.plist)
* in [ViewController.swift](/Demo/Common/ViewController.swift), add a `case` for the service into `doOAuth(service:parameters:)`
* write its `doOAuthServiceName` function, using another service as a model: call `didSignIn(name:credential:)` when the authorization succeeds and `showErrorAlert(name:error:)` when it fails
* optionally write a test request which calls `showTestResult` or `showTestError`, and add it into `testRequest(service:)`

## Integration

OAuthSwift could be used with others frameworks

You can sign [Alamofire](https://github.com/Alamofire/Alamofire) request with [OAuthSwiftAlamofire](https://github.com/OAuthSwift/OAuthSwiftAlamofire)

To achieve great asynchronous code you can use one of these integration frameworks

- [OAuthSwiftFutures](https://github.com/OAuthSwift/OAuthSwiftFutures) - [BrightFutures](https://github.com/Thomvis/BrightFutures)
- [OAuthRxSwift](https://github.com/OAuthSwift/OAuthRxSwift) - [RxSwift](https://github.com/ReactiveX/RxSwift)
- [OAuthReactiveSwift](https://github.com/OAuthSwift/OAuthReactiveSwift) - [ReactiveSwift](https://github.com/ReactiveCocoa/ReactiveSwift)

## License

OAuthSwift is available under the MIT license. See the LICENSE file for more info.

[![License](https://img.shields.io/badge/license-MIT-blue.svg?style=flat)](https://mit-license.org) [![Platform](https://img.shields.io/badge/platform-iOS_macOS_tvOS_watchOS_visionOS-lightgrey.svg?style=flat)](https://developer.apple.com/) [![Language](https://img.shields.io/badge/language-swift-orange.svg?style=flat)](https://developer.apple.com/swift) [![Cocoapod](https://img.shields.io/cocoapods/v/OAuthSwift.svg?style=flat)](https://cocoapods.org/pods/OAuthSwift)
[![Carthage compatible](https://img.shields.io/badge/Carthage-compatible-4BC51D.svg?style=flat)](https://github.com/Carthage/Carthage) [![Test](https://github.com/OAuthSwift/OAuthSwift/actions/workflows/test.yml/badge.svg)](https://github.com/OAuthSwift/OAuthSwift/actions/workflows/test.yml)
