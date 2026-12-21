//
//  OAuthSwiftDPoPTests.swift
//  OAuthSwift
//
//  OAuth 2.0 Demonstrating Proof of Possession (DPoP), RFC 9449.
//

import XCTest
import CryptoKit
@testable import OAuthSwift

@available(iOS 13.0, macOS 10.15, tvOS 13.0, *)
class OAuthSwiftDPoPTests: XCTestCase {

    static let server = TestServer()

    var server: TestServer { return OAuthSwiftDPoPTests.server }

    override class func setUp() {
        super.setUp()
        do {
            server.port = 8903
            try server.start()
        } catch let e {
            XCTFail("Failed to start server \(e)")
        }
    }

    override class func tearDown() {
        server.stop()
        super.tearDown()
    }

    override func setUp() {
        super.setUp()
        server.resetDPoPRequests()
    }

    let callbackURL = "test://callback"
    let resourceURL = URL(string: "https://api.example.com/resource?a=b#fragment")!
    let emptyParameters = OAuthSwift.Parameters()

    func makeCredential(signer: OAuthSwiftDPoPSigner? = OAuthSwiftDPoPP256Signer()) -> OAuthSwiftCredential {
        let credential = OAuthSwiftCredential(consumerKey: "key", consumerSecret: "secret")
        credential.version = .oauth2
        credential.dpopSigner = signer
        return credential
    }

    /// Check the format and the signature of a proof, then return its claims.
    func verifyProof(_ proof: String?, file: StaticString = #file, line: UInt = #line) -> [String: Any] {
        guard let proof = proof, let jwt = TestServer.decodeJWT(proof) else {
            XCTFail("No valid DPoP proof", file: file, line: line)
            return [:]
        }
        XCTAssertEqual(jwt.header["typ"] as? String, "dpop+jwt", file: file, line: line)
        XCTAssertEqual(jwt.header["alg"] as? String, "ES256", file: file, line: line)
        guard let jwk = jwt.header["jwk"] as? [String: String],
            let x = jwk["x"].flatMap(TestServer.decodeBase64URL), let y = jwk["y"].flatMap(TestServer.decodeBase64URL) else {
                XCTFail("No public key in DPoP proof", file: file, line: line)
                return [:]
        }
        XCTAssertEqual(jwk["kty"], "EC", file: file, line: line)
        XCTAssertEqual(jwk["crv"], "P-256", file: file, line: line)
        XCTAssertEqual(jwk.count, 4, "only public members", file: file, line: line)
        do {
            let publicKey = try P256.Signing.PublicKey(rawRepresentation: x + y)
            let signature = try P256.Signing.ECDSASignature(rawRepresentation: jwt.signature)
            XCTAssertTrue(publicKey.isValidSignature(signature, for: jwt.signingInput), "invalid signature", file: file, line: line)
        } catch {
            XCTFail("Invalid key or signature: \(error)", file: file, line: line)
        }
        XCTAssertNotNil(jwt.payload["jti"] as? String, file: file, line: line)
        if let iat = jwt.payload["iat"] as? Double {
            XCTAssertEqual(iat, Date().timeIntervalSince1970, accuracy: 60, file: file, line: line)
        } else {
            XCTFail("No iat claim", file: file, line: line)
        }
        return jwt.payload
    }

    // MARK: headers

    func testNoDPoPWithoutSigner() {
        let credential = makeCredential(signer: nil)
        XCTAssertEqual(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters), [:])

        credential.oauthToken = "token"
        credential.oauthTokenType = "DPoP"
        XCTAssertEqual(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters), ["Authorization": "Bearer token"])
    }

    func testResourceRequestHeaders() {
        let credential = makeCredential()
        credential.oauthToken = "token"

        let headers = credential.makeHeaders(resourceURL, method: .POST, parameters: emptyParameters)

        XCTAssertEqual(headers.count, 2)
        XCTAssertEqual(headers["Authorization"], "DPoP token")
        let claims = verifyProof(headers["DPoP"])
        XCTAssertEqual(claims["htm"] as? String, "POST")
        XCTAssertEqual(claims["htu"] as? String, "https://api.example.com/resource")
        XCTAssertEqual(claims["ath"] as? String, Data(SHA256.hash(data: Data("token".utf8))).base64URLEncodedString)
        XCTAssertNil(claims["nonce"])
    }

    func testTokenRequestHeaders() {
        let credential = makeCredential()

        let headers = credential.makeHeaders(URL(string: "https://server.example.com/token")!, method: .POST, parameters: emptyParameters)

        XCTAssertEqual(headers.count, 1)
        let claims = verifyProof(headers["DPoP"])
        XCTAssertEqual(claims["htm"] as? String, "POST")
        XCTAssertEqual(claims["htu"] as? String, "https://server.example.com/token")
        XCTAssertNil(claims["ath"])
    }

    func testProofsAreUnique() {
        let credential = makeCredential()
        let first = verifyProof(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters)["DPoP"])
        let second = verifyProof(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters)["DPoP"])
        XCTAssertNotEqual(first["jti"] as? String, second["jti"] as? String)
    }

    func testBearerTokenType() {
        let credential = makeCredential()
        credential.oauthToken = "token"
        credential.oauthTokenType = "Bearer"
        XCTAssertEqual(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters), ["Authorization": "Bearer token"])

        credential.oauthTokenType = "dpop"
        XCTAssertEqual(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters)["Authorization"], "DPoP token")
    }

    func testOAuth1IsNotModified() {
        let credential = makeCredential()
        credential.version = .oauth1
        let headers = credential.makeHeaders(URL(string: "https://api.example.com/resource")!, method: .GET, parameters: emptyParameters)
        XCTAssertEqual(headers.count, 1)
        XCTAssertEqual(headers["Authorization"]?.hasPrefix("OAuth "), true)
    }

    func testHeadersFactoryReplacesDPoP() {
        struct Factory: OAuthSwiftCredentialHeadersFactory {
            func make(_ url: URL, method: OAuthSwiftHTTPRequest.Method, parameters: OAuthSwift.Parameters, body: Data?) -> [String: String] {
                return ["Authorization": "Custom"]
            }
        }
        let credential = makeCredential()
        credential.oauthToken = "token"
        credential.headersFactory = Factory()
        XCTAssertFalse(credential.isDPoPEnabled)
        XCTAssertEqual(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters), ["Authorization": "Custom"])
    }

    func testSignerFailure() {
        struct FailingSigner: OAuthSwiftDPoPSigner {
            let publicJWK = ["kty": "EC"]
            func sign(_ message: Data) throws -> Data {
                throw NSError(domain: "test", code: 1, userInfo: nil)
            }
        }
        let credential = makeCredential(signer: FailingSigner())
        credential.oauthToken = "token"
        XCTAssertEqual(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters), [:], "a bound token is not sent without proof")
    }

    func testNonceIsBoundToServer() {
        let credential = makeCredential()
        let response = HTTPURLResponse(url: URL(string: "https://api.example.com/other")!, statusCode: 200, httpVersion: nil, headerFields: ["dpop-nonce": "nonce1"])!
        credential.updateDPoPNonce(from: response)

        let sameServer = verifyProof(credential.makeHeaders(resourceURL, method: .GET, parameters: emptyParameters)["DPoP"])
        XCTAssertEqual(sameServer["nonce"] as? String, "nonce1")

        let otherServer = verifyProof(credential.makeHeaders(URL(string: "https://server.example.com/token")!, method: .POST, parameters: emptyParameters)["DPoP"])
        XCTAssertNil(otherServer["nonce"])
    }

    // MARK: signer

    func testSignerRestoration() throws {
        let signer = OAuthSwiftDPoPP256Signer()
        let restored = try OAuthSwiftDPoPP256Signer(rawRepresentation: signer.rawRepresentation)
        XCTAssertEqual(signer.publicJWK, restored.publicJWK)
        XCTAssertNotEqual(signer.publicJWK, OAuthSwiftDPoPP256Signer().publicJWK)
    }

    // MARK: coding

    func testCodingKeepsTokenType() throws {
        let credential = makeCredential()
        credential.oauthToken = "token"
        credential.oauthTokenType = "DPoP"

        let decoded = try JSONDecoder().decode(OAuthSwiftCredential.self, from: JSONEncoder().encode(credential))
        XCTAssertEqual(decoded.oauthTokenType, "DPoP")
        XCTAssertNil(decoded.dpopSigner, "the signer is not encoded")
        XCTAssertEqual(credential, decoded)

        let archived = try NSKeyedArchiver.archivedData(withRootObject: credential, requiringSecureCoding: true)
        let unarchived = try NSKeyedUnarchiver.unarchivedObject(ofClass: OAuthSwiftCredential.self, from: archived)
        XCTAssertEqual(unarchived?.oauthTokenType, "DPoP")
        XCTAssertEqual(credential, unarchived)
    }

    func testCodingWithoutTokenType() throws {
        let credential = makeCredential(signer: nil)
        credential.oauthToken = "token"

        let encoded = try JSONEncoder().encode(credential)
        XCTAssertFalse(String(data: encoded, encoding: .utf8)!.contains("oauthTokenType"), "nothing new is encoded without DPoP")
        let decoded = try JSONDecoder().decode(OAuthSwiftCredential.self, from: encoded)
        XCTAssertNil(decoded.oauthTokenType)
        XCTAssertEqual(credential, decoded)

        let archived = try NSKeyedArchiver.archivedData(withRootObject: credential, requiringSecureCoding: true)
        let unarchived = try NSKeyedUnarchiver.unarchivedObject(ofClass: OAuthSwiftCredential.self, from: archived)
        XCTAssertNil(unarchived?.oauthTokenType)
        XCTAssertEqual(credential, unarchived)
    }

    // MARK: request handle

    func testCancelledHandleRefusesNewRequest() {
        class Handle: NSObject, OAuthSwiftRequestHandle {
            var cancelled = false
            func cancel() { cancelled = true }
        }
        let first = Handle(), second = Handle(), third = Handle()
        let handle = OAuthSwiftDPoPRequestHandle(first)
        XCTAssertTrue(handle.replace(with: second))
        handle.cancel()
        XCTAssertFalse(first.cancelled)
        XCTAssertTrue(second.cancelled)
        XCTAssertFalse(handle.replace(with: third))
    }

    // MARK: server

    func makeOAuth(signer: OAuthSwiftDPoPSigner? = OAuthSwiftDPoPP256Signer()) -> OAuth2Swift {
        let oauth = OAuth2Swift(
            consumerKey: server.valid_key,
            consumerSecret: server.valid_secret,
            authorizeUrl: server.authorizeURLV2,
            accessTokenUrl: server.dpopAccessTokenURL,
            responseType: "code"
        )
        oauth.client.credential.dpopSigner = signer
        return oauth
    }

    func authorize(_ oauth: OAuth2Swift, file: StaticString = #file, line: UInt = #line) -> Result<Void, OAuthSwiftError> {
        let state = generateState(withLength: 20)
        let handler = TestOAuthSwiftURLHandler(callbackURL: callbackURL, authorizeURL: server.authorizeURLV2, version: .oauth2)
        handler.accessTokenResponse = .code("code", state: state)
        oauth.authorizeURLHandler = handler

        var authorizeResult: Result<Void, OAuthSwiftError>?
        let expectation = self.expectation(description: "authorize should finish")
        _ = oauth.authorize(withCallbackURL: URL(string: callbackURL)!, scope: "all", state: state) { result in
            authorizeResult = result.map { _ in () }
            expectation.fulfill()
        }
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
        return authorizeResult ?? .failure(.missingToken)
    }

    func get(_ oauth: OAuth2Swift, _ url: String) -> Result<OAuthSwiftResponse, OAuthSwiftError>? {
        var requestResult: Result<OAuthSwiftResponse, OAuthSwiftError>?
        let expectation = self.expectation(description: "request should finish")
        _ = oauth.startAuthorizedRequest(url, method: .GET, parameters: [:]) { result in
            requestResult = result
            expectation.fulfill()
        }
        waitForExpectations(timeout: DefaultTimeout, handler: nil)
        return requestResult
    }

    func testAuthorizeAndRequestWithNonce() {
        let oauth = makeOAuth()
        let credential = oauth.client.credential

        // Token request: sent again with the nonce asked by the authorization server
        if case .failure(let error) = authorize(oauth) {
            XCTFail("The authorization should not fail. \(error)")
            return
        }
        XCTAssertEqual(credential.oauthToken, server.oauth_token)
        XCTAssertEqual(credential.oauthTokenType, "DPoP")
        XCTAssertEqual(credential.oauthRefreshToken, server.dpopRefreshToken)

        var requests = server.dpopRequests
        XCTAssertEqual(requests.count, 2)
        if requests.count == 2 {
            let first = verifyProof(requests[0].proof)
            let second = verifyProof(requests[1].proof)
            XCTAssertNil(first["nonce"])
            XCTAssertEqual(second["nonce"] as? String, server.dpopAccessTokenNonce)
            XCTAssertNotEqual(first["jti"] as? String, second["jti"] as? String)
            for (request, claims) in zip(requests, [first, second]) {
                XCTAssertNil(request.authorization)
                XCTAssertEqual(claims["htm"] as? String, "POST")
                XCTAssertEqual(claims["htu"] as? String, server.dpopAccessTokenURL)
                XCTAssertNil(claims["ath"])
            }
        }

        // Resource request: sent again with the nonce asked by the resource server
        server.resetDPoPRequests()
        guard case .success(let response)? = get(oauth, "\(server.dpopResourceURL)?a=b") else {
            XCTFail("The request should not fail.")
            return
        }
        XCTAssertEqual(response.string, "resource")

        requests = server.dpopRequests
        XCTAssertEqual(requests.count, 2)
        if requests.count == 2 {
            let first = verifyProof(requests[0].proof)
            let second = verifyProof(requests[1].proof)
            // nonces are bound to the URL origin, authorization and resource servers are the same test server
            XCTAssertEqual(first["nonce"] as? String, server.dpopAccessTokenNonce)
            XCTAssertEqual(second["nonce"] as? String, server.dpopResourceNonce)
            for (request, claims) in zip(requests, [first, second]) {
                XCTAssertEqual(request.authorization, "DPoP \(server.oauth_token)")
                XCTAssertEqual(claims["htm"] as? String, "GET")
                XCTAssertEqual(claims["htu"] as? String, server.dpopResourceURL)
                XCTAssertEqual(claims["ath"] as? String, OAuthSwiftDPoP.accessTokenHash(server.oauth_token))
            }
        }

        // The nonce is kept for the next request
        server.resetDPoPRequests()
        guard case .success? = get(oauth, server.dpopResourceURL) else {
            XCTFail("The request should not fail.")
            return
        }
        XCTAssertEqual(server.dpopRequests.count, 1)
    }

    func testRenewAccessToken() {
        let oauth = makeOAuth()
        oauth.client.credential.oauthToken = "expired"

        let expectation = self.expectation(description: "renew should succeed")
        oauth.renewAccessToken(withRefreshToken: server.dpopRefreshToken) { result in
            if case .failure(let error) = result {
                XCTFail("The renewal should not fail. \(error)")
            }
            expectation.fulfill()
        }
        waitForExpectations(timeout: DefaultTimeout, handler: nil)

        XCTAssertEqual(oauth.client.credential.oauthToken, server.oauth_token)
        let requests = server.dpopRequests
        XCTAssertEqual(requests.count, 2)
        for request in requests {
            XCTAssertNil(request.authorization, "the expired token is not presented")
            XCTAssertNil(verifyProof(request.proof)["ath"])
        }
    }

    func testNonceErrorWithoutSigner() {
        // Without signer nothing is sent again: the server answer is returned as before
        let oauth = makeOAuth(signer: nil)

        guard case .failure(let error) = authorize(oauth) else {
            XCTFail("The authorization should fail.")
            return
        }
        guard case .requestError = error else {
            XCTFail("Unexpected error \(error)")
            return
        }
        XCTAssertEqual(server.dpopRequests.count, 1)
        XCTAssertNil(server.dpopRequests.first?.proof)
        XCTAssertNil(oauth.client.credential.oauthTokenType)
    }
}
