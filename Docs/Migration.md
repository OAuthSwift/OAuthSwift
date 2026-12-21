# Migration guide

How to update an application to OAuthSwift 3.

- [From 2.x to 3.0](#from-2x-to-30): higher minimum OS versions, no change of code
- [From 1.x to 3.0](#from-1x-to-30): the closures changed in 2.0, the calls must be rewritten

For a new integration, read the [integration guide](Integration.md) instead.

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
.package(url: "https://github.com/OAuthSwift/OAuthSwift.git", .upToNextMajor(from: "3.0.0"))
```

CocoaPods:

```ruby
platform :ios, '17.0'
pod 'OAuthSwift', '~> 3.0.0'
```

Carthage:

```text
github "OAuthSwift/OAuthSwift" ~> 3.0.0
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
