//
//  OAuthSwiftTests.swift
//  OAuthSwiftTests
//
//  Created by phimage on 17/11/15.
//  Copyright © 2015 Dongri Jin. All rights reserved.
//

import XCTest
@testable import OAuthSwift


let DefaultTimeout: TimeInterval = 10

/// Opens no page: the provider would display the verifier to the user
private class OutOfBandURLHandler: NSObject, OAuthSwiftURLHandlerType {
    let opened: (URL) -> Void

    init(opened: @escaping (URL) -> Void) {
        self.opened = opened
    }

    func handle(_ url: URL) {
        self.opened(url)
    }
}

class OAuth1SwiftTests: XCTestCase {
    
    static let server = TestServer()
    var server: TestServer { return OAuth1SwiftTests.server }
    
    override class func setUp() {
        super.setUp()
        do {
            server.port = 8901
            try server.start()
        }catch let e {
            XCTFail("Failed to start server \(e)")
        }
    }
    
    override class func tearDown() {
        server.stop()
        super.tearDown()
    }
    
    let callbackURL = "test://callback"
    
    func testSuccess() {
        let oauth = OAuth1Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            requestTokenUrl: server.requestTokenURL,
            authorizeUrl: server.authorizeURL,
            accessTokenUrl: server.accessTokenURL
        )
        oauth.allowMissingOAuthVerifier = true
        oauth.authorizeURLHandler = TestOAuthSwiftURLHandler(
            callbackURL: callbackURL,
            authorizeURL: server.authorizeURL,
            version: .oauth1
        )
        
        let expectation = self.expectation(description: "request should succeed")
        
        let _ = oauth.authorize(withCallbackURL: URL(string:callbackURL)!) { result in
            switch result {
            case .success:
                expectation.fulfill()
            case .failure(let error):
                XCTFail("The failure handler should not be called.\(error)")
            }
        }
        
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
        
        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_token)
        XCTAssertEqual(oauth.client.credential.oauthTokenSecret, server.oauth_token_secret)
    }
    
    // MARK: verifier given by the application (out-of-band)

    /// Start an authorization with the "oob" callback and wait until the sign-in page is opened
    func startOutOfBandAuthorization(_ oauth: OAuth1Swift, completionHandler completion: @escaping OAuthSwift.TokenCompletionHandler) {
        let pageOpened = self.expectation(description: "the sign-in page should be opened")
        oauth.authorizeURLHandler = OutOfBandURLHandler { _ in
            pageOpened.fulfill()
        }
        oauth.authorize(withCallbackURL: "oob", completionHandler: completion)
        wait(for: [pageOpened], timeout: DefaultTimeout)
    }

    func makeOAuth() -> OAuth1Swift {
        return OAuth1Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            requestTokenUrl: server.requestTokenURL,
            authorizeUrl: server.authorizeURL,
            accessTokenUrl: server.accessTokenURL
        )
    }

    func testVerifier() {
        let oauth = makeOAuth()
        let verifier = "123456"

        XCTAssertFalse(oauth.authorize(withVerifier: verifier), "No authorization is started")

        let completed = self.expectation(description: "request should succeed")
        startOutOfBandAuthorization(oauth) { result in
            switch result {
            case .success:
                completed.fulfill()
            case .failure(let error):
                XCTFail("The failure handler should not be called.\(error)")
            }
        }
        XCTAssertEqual(server.parameters(ofV1Request: "requestToken")["oauth_callback"], "oob")

        XCTAssertTrue(oauth.authorize(withVerifier: verifier))
        wait(for: [completed], timeout: DefaultTimeout)

        let parameters = server.parameters(ofV1Request: "accessToken")
        XCTAssertEqual(parameters["oauth_token"], server.oauth_request_token)
        XCTAssertEqual(parameters["oauth_verifier"], verifier)
        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_token)
        XCTAssertEqual(oauth.client.credential.oauthTokenSecret, server.oauth_token_secret)
        XCTAssertEqual(oauth.client.credential.oauthVerifier, verifier)

        XCTAssertFalse(oauth.authorize(withVerifier: verifier), "The authorization is finished")
    }

    func testVerifierIsSentWhenItCanBeMissing() {
        let oauth = makeOAuth()
        oauth.allowMissingOAuthVerifier = true
        let verifier = "654321"

        let completed = self.expectation(description: "request should succeed")
        startOutOfBandAuthorization(oauth) { result in
            if case .success = result {
                completed.fulfill()
            }
        }
        XCTAssertTrue(oauth.authorize(withVerifier: verifier))
        wait(for: [completed], timeout: DefaultTimeout)

        XCTAssertEqual(server.parameters(ofV1Request: "accessToken")["oauth_verifier"], verifier)
    }

    func testVerifierAfterCancel() {
        let oauth = makeOAuth()

        let completed = self.expectation(description: "the completion handler should not be called")
        completed.isInverted = true
        startOutOfBandAuthorization(oauth) { _ in
            completed.fulfill()
        }
        oauth.cancel()

        XCTAssertFalse(oauth.authorize(withVerifier: "123456"), "The authorization is cancelled")
        wait(for: [completed], timeout: 1)
    }

    /// `SafariURLHandler` removes the observer without `cancel()` when the user closes the page
    func testVerifierAfterObserverRemoved() {
        let oauth = makeOAuth()

        var captured: NSObject? = NSObject()
        weak var weakCaptured = captured
        startOutOfBandAuthorization(oauth) { [captured] _ in
            _ = captured
        }
        captured = nil
        oauth.removeCallbackNotificationObserver()

        XCTAssertFalse(oauth.authorize(withVerifier: "123456"), "The authorization does not wait anymore")
        // the completion handler is not kept by the object
        let released = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in weakCaptured == nil }, object: nil)
        wait(for: [released], timeout: DefaultTimeout)
    }

    func testVerifierAfterCallbackURL() {
        let oauth = makeOAuth()
        oauth.allowMissingOAuthVerifier = true
        oauth.authorizeURLHandler = TestOAuthSwiftURLHandler(
            callbackURL: callbackURL,
            authorizeURL: server.authorizeURL,
            version: .oauth1
        )

        let completed = self.expectation(description: "request should succeed")
        oauth.authorize(withCallbackURL: URL(string: callbackURL)!) { result in
            if case .success = result {
                completed.fulfill()
            }
        }
        wait(for: [completed], timeout: DefaultTimeout)

        XCTAssertFalse(oauth.authorize(withVerifier: "123456"), "The authorization is finished")
    }

    // MARK: request token asked again with the same object

    /// With PLAINTEXT the signature is the signing key: "consumer secret&token secret"
    func makePlaintextOAuth() -> OAuth1Swift {
        let oauth = makeOAuth()
        oauth.client.credential.signatureMethod = .PLAINTEXT
        return oauth
    }

    func testRequestTokenAfterCancel() {
        let oauth = makePlaintextOAuth()

        startOutOfBandAuthorization(oauth) { _ in }
        oauth.cancel()
        // the token of the cancelled authorization is still in the credential
        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_request_token)
        XCTAssertEqual(oauth.client.credential.oauthTokenSecret, server.oauth_request_token_secret)

        startOutOfBandAuthorization(oauth) { _ in }

        let parameters = server.parameters(ofV1Request: "requestToken")
        XCTAssertNil(parameters["oauth_token"], "A request token is asked without token")
        XCTAssertEqual(parameters["oauth_signature"], "\(server.valid_secret)&", "The secret of the previous token does not sign the request")
        XCTAssertEqual(parameters["oauth_callback"], "oob")
        XCTAssertFalse(oauth.client.credential.signsWithoutToken)
        oauth.cancel()
    }

    func testRequestTokenAfterSuccess() {
        let oauth = makePlaintextOAuth()

        let completed = self.expectation(description: "request should succeed")
        startOutOfBandAuthorization(oauth) { result in
            if case .success = result {
                completed.fulfill()
            }
        }
        XCTAssertTrue(oauth.authorize(withVerifier: "123456"))
        wait(for: [completed], timeout: DefaultTimeout)

        // the access token request is signed with the request token
        let accessParameters = server.parameters(ofV1Request: "accessToken")
        XCTAssertEqual(accessParameters["oauth_token"], server.oauth_request_token)
        XCTAssertEqual(accessParameters["oauth_signature"], "\(server.valid_secret)&\(server.oauth_request_token_secret)")
        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_token)

        // sign in again: the access token is not presented
        startOutOfBandAuthorization(oauth) { _ in }

        let parameters = server.parameters(ofV1Request: "requestToken")
        XCTAssertNil(parameters["oauth_token"], "A request token is asked without token")
        XCTAssertEqual(parameters["oauth_signature"], "\(server.valid_secret)&")
        oauth.cancel()
    }

    func testRequestTokenWithHMAC() {
        let oauth = makeOAuth()
        oauth.client.credential.oauthToken = "previous"
        oauth.client.credential.oauthTokenSecret = "previoussecret"

        startOutOfBandAuthorization(oauth) { _ in }

        let parameters = server.parameters(ofV1Request: "requestToken")
        XCTAssertNil(parameters["oauth_token"], "A request token is asked without token")
        XCTAssertEqual(parameters["oauth_signature_method"], "HMAC-SHA1")
        oauth.cancel()
    }

    func testCredentialIsKeptWhenRequestTokenFails() {
        let oauth = OAuth1Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            requestTokenUrl: "\(server.v1)unknown",
            authorizeUrl: server.authorizeURL,
            accessTokenUrl: server.accessTokenURL
        )
        // signed in
        oauth.client.credential.oauthToken = "previous"
        oauth.client.credential.oauthTokenSecret = "previoussecret"

        let failed = self.expectation(description: "request should fail")
        oauth.authorize(withCallbackURL: URL(string: callbackURL)!) { result in
            if case .failure = result {
                failed.fulfill()
            }
        }
        // the credential is not modified while the request token is asked
        XCTAssertEqual(oauth.client.credential.oauthToken, "previous")
        wait(for: [failed], timeout: DefaultTimeout)

        XCTAssertEqual(oauth.client.credential.oauthToken, "previous")
        XCTAssertEqual(oauth.client.credential.oauthTokenSecret, "previoussecret")
        XCTAssertFalse(oauth.client.credential.signsWithoutToken)
    }

    // MARK: OAuthBin: not respoding anymore, TODO new test on fake server must be implemented
    let requestTokenUrl = "http://www.oauthbin.com/v1/request-token"
    let accessTokenUrl = "http://www.oauthbin.com/v1/access-token"
    func _testOAuthbinSuccess() {
        let fakeAuthorizeURL = "automatic://host/autorize"
        let oauth = OAuth1Swift(
            consumerKey: "key",
            consumerSecret: "secret",
            requestTokenUrl: requestTokenUrl,
            authorizeUrl: fakeAuthorizeURL,
            accessTokenUrl: accessTokenUrl
        )
        oauth.allowMissingOAuthVerifier = true
        oauth.authorizeURLHandler = TestOAuthSwiftURLHandler(
            callbackURL: callbackURL,
            authorizeURL: fakeAuthorizeURL,
            version: .oauth1
        )
        
        let expectation = self.expectation(description: "request should succeed")
        
        let _ = oauth.authorize(withCallbackURL: URL(string:callbackURL)!) { result in
            switch result {
            case .success:
                expectation.fulfill()
            case .failure(let e):
                XCTFail("The failure handler should not be called. \(e)")
            }
        }
        
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
        
        let oauth_token = "accesskey"
        let oauth_token_secret = "accesssecret"
        XCTAssertEqual(oauth.client.credential.oauthToken, oauth_token)
        XCTAssertEqual(oauth.client.credential.oauthTokenSecret, oauth_token_secret)
    }
    
    func _testOAuthbinBadConsumerKey() {
        let fakeAuthorizeURL = "automatic://host/autorize"
        let oauth = OAuth1Swift(
            consumerKey: "badkey",
            consumerSecret: "secret",
            requestTokenUrl: requestTokenUrl,
            authorizeUrl: fakeAuthorizeURL,
            accessTokenUrl: accessTokenUrl
        )
        oauth.allowMissingOAuthVerifier = true
        oauth.authorizeURLHandler = TestOAuthSwiftURLHandler(
            callbackURL: callbackURL,
            authorizeURL: fakeAuthorizeURL,
            version: .oauth1
        )
        
        let expectation = self.expectation(description: "request should failed")
        
        let _ = oauth.authorize(withCallbackURL: URL(string:callbackURL)!) { result in
            switch result {
            case .success:
                XCTFail("The success handler should not be called.")
            case .failure:
                //  check exact exception ? missing token?
                expectation.fulfill()
            }
        }
        
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
    }
    
    func _testOAuthbinBadConsumerSecret() {
        let fakeAuthorizeURL = "automatic://host/autorize"
        let oauth = OAuth1Swift(
            consumerKey: "key",
            consumerSecret: "badsecret",
            requestTokenUrl: requestTokenUrl,
            authorizeUrl: fakeAuthorizeURL,
            accessTokenUrl: accessTokenUrl
        )
        oauth.allowMissingOAuthVerifier = true
        oauth.authorizeURLHandler = TestOAuthSwiftURLHandler(
            callbackURL: callbackURL,
            authorizeURL: fakeAuthorizeURL,
            version: .oauth1
        )
        
        let expectation = self.expectation(description: "request should failed")
        
        let _ = oauth.authorize(withCallbackURL: callbackURL) { result in
            switch result {
            case .success:
                XCTFail("The success handler should not be called.")
            case .failure:
                expectation.fulfill()
            }
        }
        
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
    }
    
}
