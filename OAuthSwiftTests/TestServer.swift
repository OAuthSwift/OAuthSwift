//
//  TestServer.swift
//  OAuthSwift
//
//  Created by phimage on 17/11/15.
//  Copyright © 2015 Dongri Jin. All rights reserved.
//

import Foundation
import Swifter

class TestServer {
    
    let server: HttpServer
    var port: in_port_t = 8766
    
    var baseurl: String { return "http://localhost:\(self.port)/" }
    

    var v1: String { return "\(baseurl)1/" }
    var authorizeURL: String { return "\(v1)authorize" }
    var accessTokenURL: String { return "\(v1)accessToken" }
    var requestTokenURL: String { return "\(v1)requestToken" }
    
    var v2: String { return "\(baseurl)2/" }
    var authorizeURLV2: String { return "\(v2)authorize" }
    var accessTokenURLV2: String { return "\(v2)accessToken" }
    var expireURLV2: String { return "\(v2)expire" }
    
    enum AccessReturnType {
        case json, data
    }
    var accessReturnType: AccessReturnType  = .data
    
    

    let oauth_token = "accesskey"
    let oauth_token_secret = "accesssecret"
    let id_token = "idtoken"
    let valid_key = "key"
    let valid_secret = "key"

    // MARK: OAuth 1
    let oauth_request_token = "requestkey"
    let oauth_request_token_secret = "requestsecret"

    private let v1Lock = NSLock()
    private var _v1Parameters = [String: [String: String]]()

    /// OAuth parameters of the `Authorization` header of the last OAuth 1 request received at this path ("requestToken" or "accessToken")
    func parameters(ofV1Request path: String) -> [String: String] {
        v1Lock.lock()
        defer { v1Lock.unlock() }
        return _v1Parameters[path] ?? [:]
    }

    private func recordV1Parameters(_ request: HttpRequest, path: String) {
        var parameters = [String: String]()
        // OAuth oauth_token="...", oauth_verifier="..."
        if let authorization = request.headers["authorization"], authorization.hasPrefix("OAuth ") {
            for component in authorization.dropFirst("OAuth ".count).components(separatedBy: ", ") {
                let pair = component.components(separatedBy: "=")
                if pair.count == 2 {
                    parameters[pair[0]] = pair[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"")).removingPercentEncoding
                }
            }
        }
        v1Lock.lock()
        _v1Parameters[path] = parameters
        v1Lock.unlock()
    }

    // MARK: OAuth 2 token requests
    /// Answers 401 with an expired token error until the access token of the server is presented
    var resourceURLV2: String { return "\(v2)resource" }

    struct TokenRequest {
        let authorization: String?
        let parameters: [String: String]
    }
    private let tokenLock = NSLock()
    private var _tokenRequests = [TokenRequest]()
    /// Token requests received by the server at "2/accessToken"
    var tokenRequests: [TokenRequest] {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        return _tokenRequests
    }

    func resetTokenRequests() {
        tokenLock.lock()
        _tokenRequests = []
        tokenLock.unlock()
    }

    private func recordTokenRequest(_ request: HttpRequest) {
        var parameters = [String: String]()
        for (name, value) in request.parseUrlencodedForm() {
            parameters[name] = value
        }
        tokenLock.lock()
        _tokenRequests.append(TokenRequest(authorization: request.headers["authorization"], parameters: parameters))
        tokenLock.unlock()
    }

    // MARK: DPoP
    var dpopAccessTokenURL: String { return "\(v2)dpop/accessToken" }
    var dpopResourceURL: String { return "\(v2)dpop/resource" }
    let dpopAccessTokenNonce = "token-nonce"
    let dpopResourceNonce = "resource-nonce"
    let dpopRefreshToken = "refreshkey"

    struct DPoPRequest {
        let path: String
        let authorization: String?
        let proof: String?
    }
    private let dpopLock = NSLock()
    private var _dpopRequests = [DPoPRequest]()
    /// DPoP requests received by the server
    var dpopRequests: [DPoPRequest] {
        dpopLock.lock()
        defer { dpopLock.unlock() }
        return _dpopRequests
    }

    func resetDPoPRequests() {
        dpopLock.lock()
        _dpopRequests = []
        dpopLock.unlock()
    }

    /// Record the request and return the claims of its DPoP proof
    private func dpopClaims(_ request: HttpRequest) -> [String: Any]? {
        let proof = request.headers["dpop"]
        dpopLock.lock()
        _dpopRequests.append(DPoPRequest(path: request.path, authorization: request.headers["authorization"], proof: proof))
        dpopLock.unlock()
        return proof.flatMap { TestServer.decodeJWT($0)?.payload }
    }

    static func decodeJWT(_ jwt: String) -> (header: [String: Any], payload: [String: Any], signingInput: Data, signature: Data)? {
        let parts = jwt.components(separatedBy: ".")
        guard parts.count == 3,
            let headerData = decodeBase64URL(parts[0]), let payloadData = decodeBase64URL(parts[1]), let signature = decodeBase64URL(parts[2]),
            let header = (try? JSONSerialization.jsonObject(with: headerData, options: [])) as? [String: Any],
            let payload = (try? JSONSerialization.jsonObject(with: payloadData, options: [])) as? [String: Any] else {
                return nil
        }
        return (header, payload, Data("\(parts[0]).\(parts[1])".utf8), signature)
    }

    static func decodeBase64URL(_ string: String) -> Data? {
        var base64 = string.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 {
            base64 += "="
        }
        return Data(base64Encoded: base64)
    }

    init() {
        server = HttpServer()
        server["1/requestToken"] = { request in
            guard request.method == "POST" else {
                return .badRequest(.text("Method must be POST"))
            }
            // TODO check request.headers["authorization"] for consumer key, etc...
            self.recordV1Parameters(request, path: "requestToken")

            return .ok(.text("oauth_token=\(self.oauth_request_token)&oauth_token_secret=\(self.oauth_request_token_secret)" as String) )
        }
        server["1/accessToken"] = { request in
            guard request.method == "POST" else {
                return HttpResponse.badRequest(.text("Method must be POST"))
            }
            // TODO check request.headers["authorization"] for consumer key, etc...
            self.recordV1Parameters(request, path: "accessToken")

            return .ok(.text("oauth_token=\(self.oauth_token)&oauth_token_secret=\(self.oauth_token_secret)" as String) )
        }
        
        /*
        server["1/authorize"] = {
            .OK(.HTML("You asked for " + $0.url))
        }
        server["/callback"] = {
            .OK(.HTML("You asked for " + $0.url))
        }
        */
        
        server["2/accessToken"] = { request in
            guard request.method == "POST" else {
                return .badRequest(.text("Method must be POST"))
            }
            /*guard let autho = request.headers["authorization"] where autho == "Beared" else {
                return HttpResponse.BadRequest
            }*/
            // TODO check body for consumer key, etc...
            self.recordTokenRequest(request)

            switch self.accessReturnType {
            case .json:
                return .ok(.json(["access_token":self.oauth_token, "id_token":self.id_token] as AnyObject))
            case .data:
                return .ok(.text("access_token=\(self.oauth_token)&id_token=\(self.id_token)" as String))
            }
            
        }
        server["2/authorize"] = { request in
            return .ok(HttpResponseBody.html("You asked for \(request.path)"))
        }
        server["2/expire"] = { request in
            return HttpResponse.raw(401, "Unauthorized",["WWW-Authenticate": "Bearer realm=\"example\",error=\"invalid_token\",error_description=\"The access token expired\""], nil)
        }
        server["2/resource"] = { request in
            guard request.headers["authorization"] == "Bearer \(self.oauth_token)" else {
                return HttpResponse.raw(401, "Unauthorized", ["WWW-Authenticate": "Bearer realm=\"example\",error=\"invalid_token\",error_description=\"The access token expired\""], nil)
            }
            return .ok(.text("resource"))
        }

        // The authorization server requires a nonce in the DPoP proof
        server["2/dpop/accessToken"] = { request in
            guard let claims = self.dpopClaims(request) else {
                return .badRequest(.text("invalid_dpop_proof"))
            }
            guard claims["nonce"] as? String == self.dpopAccessTokenNonce else {
                return .raw(400, "Bad Request", ["Content-Type": "application/json", "DPoP-Nonce": self.dpopAccessTokenNonce]) { writer in
                    try writer.write(Data("{\"error\":\"use_dpop_nonce\",\"error_description\":\"Authorization server requires nonce in DPoP proof\"}".utf8))
                }
            }
            return .ok(.json(["access_token": self.oauth_token, "token_type": "DPoP", "refresh_token": self.dpopRefreshToken] as AnyObject))
        }
        // The resource server requires a nonce in the DPoP proof, not the same one
        server["2/dpop/resource"] = { request in
            guard let claims = self.dpopClaims(request), request.headers["authorization"] == "DPoP \(self.oauth_token)" else {
                return .raw(401, "Unauthorized", ["WWW-Authenticate": "DPoP error=\"invalid_token\""], nil)
            }
            guard claims["nonce"] as? String == self.dpopResourceNonce else {
                return .raw(401, "Unauthorized", ["WWW-Authenticate": "DPoP error=\"use_dpop_nonce\", error_description=\"Resource server requires nonce in DPoP proof\"", "DPoP-Nonce": self.dpopResourceNonce], nil)
            }
            return .ok(.text("resource"))
        }
    }
    
    func start() throws {
        try server.start(self.port)
    }
    
    func stop() {
        self.server.stop()
    }
    
}
