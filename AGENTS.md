# AGENTS.md

Instructions for AI coding agents which work **in this repository**. To use OAuthSwift in an application, read [Docs/Integration.md](Docs/Integration.md) instead.

## What this is

OAuthSwift is a Swift library for OAuth 1.0a and OAuth 2.0 on iOS, macOS, tvOS, watchOS and visionOS. It is distributed with Swift Package Manager and Carthage, and with CocoaPods from the Git tag only: CocoaPods trunk is read-only since December 2nd 2026 and its last version is 2.2.0, so a new version cannot be published there and `pod 'OAuthSwift', '~> 3.1.0'` does not work. On Apple platforms it depends on no other library. The current version is 3.1.0.

## Layout

| Path | Content |
| --- | --- |
| `Sources/` | the library |
| `Sources/Handler/` | the ways to open the sign-in page (`OAuthSwiftURLHandlerType`) |
| `OAuthSwiftTests/` | unit tests. `TestServer.swift` is a local OAuth server |
| `Demo/Common/`, `Demo/iOS/`, `Demo/OSX/` | the demo application, not part of the library |
| `Xcode/` | `Info.plist` of the framework targets |
| `Docs/` | integration and migration guides |
| `OAuthSwift.xcodeproj` | targets `OAuthSwift` (iOS), `OAuthSwiftMacOS`, `OAuthSwiftTVOS`, `OAuthSwiftWatchOS`, `OAuthSwiftTests`, `OAuthSwiftDemo`, `OAuthSwiftMacOSDemo` |

## Commands

```sh
# build and test the package (macOS)
swift build
swift test

# build the library for each platform
xcodebuild -project OAuthSwift.xcodeproj -scheme OAuthSwift -destination 'generic/platform=iOS Simulator' build
xcodebuild -project OAuthSwift.xcodeproj -scheme OAuthSwiftMacOS build
xcodebuild -project OAuthSwift.xcodeproj -scheme OAuthSwiftTVOS -destination 'generic/platform=tvOS Simulator' build
xcodebuild -project OAuthSwift.xcodeproj -scheme OAuthSwiftWatchOS -destination 'generic/platform=watchOS Simulator' build

# build the demo applications
xcodebuild -project OAuthSwift.xcodeproj -scheme OAuthSwiftDemo -destination 'generic/platform=iOS Simulator' build
xcodebuild -project OAuthSwift.xcodeproj -scheme OAuthSwiftMacOSDemo CODE_SIGNING_ALLOWED=NO build

# lint, as the CI does (configuration in .swiftlint.yml, only Sources/ is linted)
swiftlint --strict
```

The CI (`.github/workflows/`) runs `swiftlint --strict`, `swift test`, then `pod update` and `xcodebuild -workspace OAuthSwift.xcworkspace -scheme OAuthSwiftMacOS test`. A change is done when the library builds for the four platforms, `swift test` has no failure and the lint has no violation.

`ServicesTests` sign in to real providers. They are skipped when no key is configured: this is expected, do not try to make them run.

## Rules

### Public API

- Applications depend on this API, and the classes are `open` and subclassed. Do not remove or rename a public declaration, and do not change its behaviour, without being asked to.
- Add a parameter with a default value instead of changing a signature.
- A new feature must be opt-in: nothing changes for an application which does not use it.
- Write a documentation comment for each new public declaration.

### Platforms

- The library must build for iOS, macOS, tvOS, watchOS and visionOS. Guard the code of one platform with `#if os(...)`, and what is not available in application extensions with `#if !OAUTH_APP_EXTENSIONS`.
- Do not add a dependency to the library.

### Files

- A new file of `Sources/` must be added to the four framework targets of `OAuthSwift.xcodeproj`, and a new test file to the target `OAuthSwiftTests`. Swift Package Manager and CocoaPods find the files by their folder.
- `OAuthSwiftTests/Services.swift` is a copy of `Demo/Common/Services.swift` for Swift Package Manager: keep the same content in both.
- Do not reformat the code that you do not modify.

### Secrets

- Never commit a key, a secret or a token. The values of `Demo/Common/Services.plist` and of `OAuthSwiftTests/ServicesTest.plist` stay empty in the repository.
- Do not print tokens in the output of the tests, and blur them in the screenshots.
- The tests must not call a real provider: use `TestServer`.

### Values written in several places

Change all of them together.

| Value | Places |
| --- | --- |
| Version | `OAuthSwift.podspec`, the installation examples of `README.md` and of `Docs/`, `.github/ISSUE_TEMPLATE.md`, `AGENTS.md`, `llms.txt` |
| Minimum OS versions | `OAuthSwift.podspec`, `Package.swift`, `OAuthSwift.xcodeproj`, `Podfile`, `README.md`, `Docs/Integration.md`, `Docs/Migration.md` |

### Documentation

- The examples of `README.md`, `Docs/Integration.md` and `Docs/Migration.md` are copied by developers and by AI assistants. Each of them must compile with the current API: check it when you change a public declaration, and update the examples in the same change.
- When a change breaks existing code, describe what to do in `Docs/Migration.md`.

### Commits and pull requests

- One subject per pull request, see [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md).
- A commit message is one short line in English which says what the commit does.
