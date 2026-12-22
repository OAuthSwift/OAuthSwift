//
//  OAuth2SwiftTests.swift
//  OAuthSwift
//
//  Created by phimage on 17/11/15.
//  Copyright © 2015 Dongri Jin. All rights reserved.
//

import XCTest
@testable import OAuthSwift
#if os(iOS) || os(macOS)
import AuthenticationServices
#endif

/// Opens no page: the test gives the result of the sign-in itself
private class NoPageURLHandler: NSObject, OAuthSwiftURLHandlerType {
    func handle(_ url: URL) {
    }
}

class OAuth2SwiftTests: XCTestCase {
    
    static let server = TestServer()
    
    //Using NSLock for Linux compatible locking
    let serverLock = NSLock()
    
    var server: TestServer { return OAuth2SwiftTests.server }

    override class func setUp() {
        super.setUp()
        do {
            server.port = 8902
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

    func testDataSuccess() {
       serverLock.lock()
        let state = generateState(withLength: 20)
        testSuccess(.data, response: .code("code", state:state))
        serverLock.unlock()
    }
    func testJSON_Code_Success() {
       serverLock.lock()
        let state = generateState(withLength: 20)
        testSuccess(.json, response: .code("code", state:state))
        serverLock.unlock()
    }
    func testJSON_AccessToken_Success() {
       serverLock.lock()
        testSuccess(.json, response: .accessToken(server.oauth_token))
        serverLock.unlock()
    }

    func testSuccess(_ accessReturnType: TestServer.AccessReturnType, response: AccessTokenResponse) {
        let oauth = OAuth2Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            authorizeUrl: server.authorizeURLV2,
            accessTokenUrl: server.accessTokenURLV2,
            responseType: response.responseType
        )
        server.accessReturnType = accessReturnType
 
        let handler = TestOAuthSwiftURLHandler(
            callbackURL: callbackURL,
            authorizeURL: server.authorizeURL,
            version: .oauth2
        )
        handler.accessTokenResponse = response
        oauth.authorizeURLHandler = handler
        
        let expectation = self.expectation(description: "request should succeed")

		var state = ""

		if case .code(_, let extractedState) = response {
			state = extractedState ?? ""
		}
        let _ = oauth.authorize(
            withCallbackURL: URL(string:callbackURL)!, scope: "all", state: state, parameters: [:]) { result in
            switch result {
            case .success:
                expectation.fulfill()
            case .failure(let error):
                XCTFail("The failure handler should not be called.\(error)")
            }
        }
        
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
        
        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_token)

        if case .code = response {
            XCTAssertEqual(oauth.client.credential.idToken, self.server.id_token)
        }
    }
    
    func testJSON_Error_Failure() {
       serverLock.lock()
        testFailure(.json, response: .error("bad", "very bad"))
        serverLock.unlock()
    }

    func testJSON_None_Failure() {
       serverLock.lock()
        testFailure(.json, response: .none)
        serverLock.unlock()
    }
    
    func testFailure(_ accessReturnType: TestServer.AccessReturnType, response: AccessTokenResponse) {
        let oauth = OAuth2Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            authorizeUrl: server.authorizeURLV2,
            accessTokenUrl: server.accessTokenURLV2,
            responseType: response.responseType
        )
        server.accessReturnType = accessReturnType
        
        let handler = TestOAuthSwiftURLHandler(
            callbackURL: callbackURL,
            authorizeURL: server.authorizeURL,
            version: .oauth2
        )
        handler.accessTokenResponse = response
        oauth.authorizeURLHandler = handler
        
        let expectation = self.expectation(description: "request should failed")
        
        let state = generateState(withLength: 20)
        let _ = oauth.authorize(
        withCallbackURL: URL(string:callbackURL)!, scope: "all", state: state, parameters: [:]) { result in
            switch result {
            case .success:
                XCTFail("The success handler should not be called.")
            case .failure:
                expectation.fulfill()
            }
        }
        
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
    }
    
    // MARK: token renewal

    let refreshToken = "refreshkey"
    /// client id and secret, as the `Authorization` header of the token request
    var basicAuthorization: String {
        return "Basic " + Data("\(server.valid_key):\(server.valid_secret)".utf8).base64EncodedString()
    }

    func makeOAuthForRenewal(basicAuthentification: Bool) -> OAuth2Swift {
        let oauth = OAuth2Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            authorizeUrl: server.authorizeURLV2,
            accessTokenUrl: server.accessTokenURLV2,
            responseType: "code"
        )
        oauth.accessTokenBasicAuthentification = basicAuthentification
        oauth.client.credential.oauthToken = "expired"
        oauth.client.credential.oauthRefreshToken = refreshToken
        server.accessReturnType = .json
        server.resetTokenRequests()
        return oauth
    }

    func renewAccessToken(_ oauth: OAuth2Swift) {
        let expectation = self.expectation(description: "renewal should succeed")
        oauth.renewAccessToken(withRefreshToken: refreshToken) { result in
            if case .failure(let error) = result {
                XCTFail("The renewal should not fail. \(error)")
            }
            expectation.fulfill()
        }
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
    }

    func testRenewAccessTokenWithBasicAuthentification() {
        serverLock.lock()
        defer { serverLock.unlock() }
        let oauth = makeOAuthForRenewal(basicAuthentification: true)

        renewAccessToken(oauth)

        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_token)
        let requests = server.tokenRequests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.authorization, basicAuthorization)
        XCTAssertEqual(requests.first?.parameters["grant_type"], "refresh_token")
        XCTAssertEqual(requests.first?.parameters["refresh_token"], refreshToken)
    }

    func testRenewAccessTokenWithoutBasicAuthentification() {
        serverLock.lock()
        defer { serverLock.unlock() }
        let oauth = makeOAuthForRenewal(basicAuthentification: false)

        renewAccessToken(oauth)

        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_token)
        let requests = server.tokenRequests
        XCTAssertEqual(requests.count, 1)
        XCTAssertNil(requests.first?.authorization)
        XCTAssertEqual(requests.first?.parameters["client_id"], server.valid_key)
        XCTAssertEqual(requests.first?.parameters["client_secret"], server.valid_secret)
    }

    func testAutomaticRenewalWithBasicAuthentification() {
        serverLock.lock()
        defer { serverLock.unlock() }
        let oauth = makeOAuthForRenewal(basicAuthentification: true)

        let expectation = self.expectation(description: "request should succeed after the renewal")
        let renewed = self.expectation(description: "the token should be renewed")
        oauth.startAuthorizedRequest(server.resourceURLV2, method: .GET, parameters: [:], onTokenRenewal: { _ in
            renewed.fulfill()
        }, completionHandler: { result in
            if case .failure(let error) = result {
                XCTFail("The request should not fail. \(error)")
            }
            expectation.fulfill()
        })
        waitForExpectations(timeout: DefaultTimeout, handler: nil)

        let requests = server.tokenRequests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.authorization, basicAuthorization)
    }

    // MARK: result of the sign-in sheet of the system

    #if os(iOS) || os(macOS)
    /// Start an authorization, give it the result of the sheet and return what the completion handler receives
    func authorize(sessionResult: (_ state: String) -> (callbackURL: URL?, error: Error?)) -> Result<OAuthSwift.TokenSuccess, OAuthSwiftError>? {
        serverLock.lock()
        defer { serverLock.unlock() }
        let oauth = OAuth2Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            authorizeUrl: server.authorizeURLV2,
            accessTokenUrl: server.accessTokenURLV2,
            responseType: "code"
        )
        server.accessReturnType = .json
        oauth.authorizeURLHandler = NoPageURLHandler()
        // nothing is registered for the scheme "test": the handler gives the result itself
        let handler = ASWebAuthenticationURLHandler(callbackUrlScheme: "test", presentationContextProvider: nil, handlesCallbackURL: true)

        var received: Result<OAuthSwift.TokenSuccess, OAuthSwiftError>?
        let expectation = self.expectation(description: "the completion handler should be called")
        let state = generateState(withLength: 20)
        oauth.authorize(withCallbackURL: callbackURL, scope: "all", state: state) { result in
            received = result
            expectation.fulfill()
        }
        let result = sessionResult(state)
        handler.sessionDidComplete(callbackURL: result.callbackURL, error: result.error)
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
        return received
    }

    func testWebAuthenticationCallbackURL() {
        let result = authorize { state in
            (URL(string: "\(self.callbackURL)?code=code&state=\(state)"), nil)
        }
        guard case .success(let (credential, _, _))? = result else {
            XCTFail("The authorization should succeed. \(String(describing: result))")
            return
        }
        XCTAssertEqual(credential.oauthToken, server.oauth_token)
    }

    func testWebAuthenticationCancelled() {
        let result = authorize { _ in
            (nil, ASWebAuthenticationSessionError(.canceledLogin))
        }
        guard case .failure(.cancelled)? = result else {
            XCTFail("The authorization should be cancelled. \(String(describing: result))")
            return
        }
    }

    func testWebAuthenticationError() {
        let result = authorize { _ in
            (nil, NSError(domain: "test", code: 5, userInfo: [NSLocalizedDescriptionKey: "Sign-in failed"]))
        }
        guard case .failure(.serverError)? = result else {
            XCTFail("The authorization should fail with the error of the session. \(String(describing: result))")
            return
        }
    }
    #endif

    func testExpire() {
        let expectation = self.expectation(description: "request should failed")

        let oauth = OAuth2Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            authorizeUrl: server.authorizeURLV2,
            accessTokenUrl: server.accessTokenURLV2,
            responseType: "code"
        )
        let _ = oauth.client.get(server.expireURLV2, parameters: [:]) { result in
            switch result {
            case .success(let response):
                XCTFail("data receive \(response.data).")
            case .failure(let error):
                switch error {
                case .tokenExpired(let error):
                    expectation.fulfill()
                    
                    // additional check about origin error
                    let nserror = error as NSError?
                    if nserror?.code == 401 {
                        if let reponseHeaders = nserror?.userInfo["Response-Headers"] as? [String:String],
                            let authenticateHeader = reponseHeaders["WWW-Authenticate"] ?? reponseHeaders["Www-Authenticate"] {
                            print(authenticateHeader)
                            
                            
                            let headerDictionary = authenticateHeader.headerDictionary
                            print(headerDictionary["error"] ?? "no error")
                            print(headerDictionary["error_description"] ?? "no error description")
                        }
                        else {
                            XCTFail("\(String(describing: error)).")
                        }
                    }
                default:
                    XCTFail("Wrong exception type \(error)")
                }
            }
        }
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
    }
}
