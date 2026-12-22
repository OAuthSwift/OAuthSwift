# Migration guide

How to update an application to OAuthSwift 3.

- [From 3.0 to 3.1](#from-30-to-31): no change of code
- [From 2.x to 3.0](#from-2x-to-30): higher minimum OS versions, no change of code
- [From 1.x to 3.0](#from-1x-to-30): the closures changed in 2.0, the calls must be rewritten

For a new integration, read the [integration guide](Integration.md) instead.

## From 3.0 to 3.1

No public API was removed or renamed between 3.0.0 and 3.1.0, and the requirements are the same: the code of an application written for 3.0 compiles without change.

### 1. Update the dependency

With Swift Package Manager, `.upToNextMajor(from: "3.0.0")` already takes 3.1.0: update the package. With Carthage, `~> 3.0.0` stops before 3.1.0: write `~> 3.1.0`. With CocoaPods, give the Git tag: `pod 'OAuthSwift', :git => 'https://github.com/OAuthSwift/OAuthSwift.git', :tag => '3.1.0'`.

### 2. Check these points

- **Renewal with Basic authentication.** With `accessTokenBasicAuthentification = true`, the `Authorization: Basic` header is now sent when the token is renewed too, by `renewAccessToken` and by `startAuthorizedRequest`. 3.0 sent it only when the code was exchanged. Nothing changes when the option is `false`.
- **Request token of OAuth 1.0a.** The request of the request token is now signed without the token and the token secret of a previous authorization. With 3.0, calling `authorize` again on the same object, after `cancel()` or after a completed authorization, sent the previous token.
- **Subclasses.**
  - `OAuthSwiftClient` has two new properties, `timeoutInterval` and `httpShouldHandleCookies`. A subclass which declares a property with one of these names must rename it.
  - The initializer of `ASWebAuthenticationURLHandler` got a new parameter with a default value, `handlesCallbackURL`. Calls are not affected, but an `override` of it must take the new signature.
- **macOS.** `ASWebAuthenticationURLHandler` now exists on macOS too. A type of your application with the same name still takes precedence in your module.

### 3. What you can use now

All of it is opt-in.

- **`OAuth1Swift.authorize(withVerifier:)`**: for the providers which display a verification code (out-of-band, callback URL `oob`). See the [integration guide](Integration.md#a-provider-which-displays-a-verification-code).
- **`handlesCallbackURL`** of `ASWebAuthenticationURLHandler`: the handler gives the result of the sign-in sheet to OAuthSwift itself, without a URL scheme in `Info.plist` nor a call to `OAuthSwift.handle(url:)`. See the [integration guide](Integration.md#the-sign-in-sheet-without-registering-the-scheme).
- **`ASWebAuthenticationURLHandler` on macOS**: the sign-in page in a window of the system instead of a tab of the web browser.
- **`timeoutInterval` and `httpShouldHandleCookies`** of `OAuthSwiftClient`: the timeout and the cookies of the requests that the client builds.

## From 2.x to 3.0

No public API was removed or renamed between 2.2.0 and 3.0.0: the code of an application written for 2.x compiles without change. What changes is what your project must support.

### 1. Check the requirements

| | 2.2.0 | 3.0.0 |
| --- | --- | --- |
| iOS | 9.0 | 17.0 |
| macOS | 10.10 | 14.0 |
| tvOS | 9.0 | 17.0 |
| watchOS | 3.0 | 10.0 |
| visionOS | not supported | supported |
| Swift tools (Swift Package Manager) | 5.0 | 5.9, Xcode 15 or later |

If your application supports older OS versions, stay on 2.2.0: `.upToNextMajor(from: "2.2.0")` with Swift Package Manager, `pod 'OAuthSwift', '~> 2.2.0'` with CocoaPods.

### 2. Update the dependency

Swift Package Manager:

```swift
.package(url: "https://github.com/OAuthSwift/OAuthSwift.git", .upToNextMajor(from: "3.1.0"))
```

CocoaPods, with the Git tag (CocoaPods trunk is read-only since December 2nd 2026 and its last version is 2.2.0):

```ruby
platform :ios, '17.0'
pod 'OAuthSwift', :git => 'https://github.com/OAuthSwift/OAuthSwift.git', :tag => '3.1.0'
```

Carthage:

```text
github "OAuthSwift/OAuthSwift" ~> 3.1.0
```

### 3. Check these points

- **Subclasses.** Two functions got new parameters with default values. Calls are not affected, but an `override` of one of them must take the new signature.
  - `OAuth2Swift.renewAccessToken(withRefreshToken:parameters:headers:customKeypath:customAccessTokenParams:completionHandler:)`
  - `OAuthSwiftClient.renewAccessToken(accessTokenUrl:withRefreshToken:parameters:headers:contentType:accessTokenBasicAuthentification:customKeypath:customAccessTokenParams:completionHandler:)`
- **Network activity indicator.** OAuthSwift does not show the network activity indicator of the status bar any more. The property `isNetworkActivityIndicatorVisible` of the session factory is still there and has no effect.
- **Saved credentials.** `OAuthSwiftCredential` encodes two more values, `idToken` and `oauthTokenType`. A credential saved by 2.x is still decoded by 3.0, with `Codable` and with `NSSecureCoding`: the users stay signed in after the update.

### 4. What you can use now

All of it is opt-in.

- **DPoP (RFC 9449)**: tokens bound to a private key of the application. Set `credential.dpopSigner`. See the [README](../README.md#oauth20-with-dpop-sender-constrained-tokens).
- **`credential.idToken`**: the `id_token` of the token response, when the server sends one.
- **`customKeypath` and `customAccessTokenParams`** of `OAuth2Swift`: for servers which nest the token response into a key, or need more parameters in the token request.
- **`OAuthSwift.log`** is public: set your own `OAuthLogProtocol` to receive the logs.
- **visionOS**.

## From 1.x to 3.0

The version 2.0 replaced the pairs of `success` and `failure` closures by one completion handler which receives a `Result`. This is the change which breaks the code written for 1.x. Then apply [From 2.x to 3.0](#from-2x-to-30).

### Authorize

Before (1.x):

```swift
oauthswift.authorize(
    withCallbackURL: "myapp://oauth-callback",
    scope: "profile", state: state,
    success: { credential, response, parameters in
        print(credential.oauthToken)
    },
    failure: { error in
        print(error.localizedDescription)
    }
)
```

Now:

```swift
oauthswift.authorize(
    withCallbackURL: "myapp://oauth-callback",
    scope: "profile", state: state
) { result in
    switch result {
    case .success(let (credential, response, parameters)):
        print(credential.oauthToken)
    case .failure(let error):
        print(error.localizedDescription)
    }
}
```

It is the same change for every `authorize` function of `OAuth1Swift` and `OAuth2Swift` (with PKCE, with a user name and a password, with a device token) and for `renewAccessToken`.

### Requests

Before (1.x):

```swift
oauthswift.client.get("https://api.server.example.com/me",
    success: { response in
        print(response.string ?? "")
    },
    failure: { error in
        print(error)
    }
)
```

Now:

```swift
oauthswift.client.get("https://api.server.example.com/me") { result in
    switch result {
    case .success(let response):
        print(response.string ?? "")
    case .failure(let error):
        print(error)
    }
}
```

It is the same change for `post`, `put`, `patch`, `delete`, `request`, `postImage`, `postMultiPartRequest` and `startAuthorizedRequest`.

### Token renewal

Before (1.x):

```swift
oauthswift.startAuthorizedRequest(url, method: .GET, parameters: [:],
    onTokenRenewal: { credential in
        save(credential)
    },
    success: { response in },
    failure: { error in }
)
```

Now:

```swift
oauthswift.startAuthorizedRequest(url, method: .GET, parameters: [:],
    onTokenRenewal: { result in
        if case .success(let credential) = result {
            save(credential)
        }
    }
) { result in
    // ...
}
```

### Types

| 1.x | Now |
| --- | --- |
| `OAuthSwift.TokenSuccessHandler` and `OAuthSwift.FailureHandler` | `OAuthSwift.TokenCompletionHandler`, which is `(Result<OAuthSwift.TokenSuccess, OAuthSwiftError>) -> Void` |
| `OAuthSwiftHTTPRequest.SuccessHandler` and `OAuthSwiftHTTPRequest.FailureHandler` | `OAuthSwiftHTTPRequest.CompletionHandler`, which is `(Result<OAuthSwiftResponse, OAuthSwiftError>) -> Void` |
| `OAuthSwift.TokenRenewedHandler`, `(OAuthSwiftCredential) -> Void` | `OAuthSwift.TokenRenewedHandler`, `(Result<OAuthSwiftCredential, Never>) -> Void` |

### Objective-C

The Objective-C interface was removed in 2.0. An Objective-C application stays on the tag `1.4.1`, or calls OAuthSwift from a Swift file of its own.
