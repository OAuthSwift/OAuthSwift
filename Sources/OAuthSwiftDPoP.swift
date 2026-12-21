//
//  OAuthSwiftDPoP.swift
//  OAuthSwift
//
//  OAuth 2.0 Demonstrating Proof of Possession (DPoP), RFC 9449.
//

import Foundation

#if os(Linux)
import Crypto
#else
import CommonCrypto
#endif

// MARK: - Signer

/// Signs DPoP proofs (RFC 9449) with a private key owned by the application.
///
/// DPoP is opt-in: it is only used when an instance is set on `OAuthSwiftCredential.dpopSigner`.
/// The application is responsible for keeping the private key (Keychain, Secure Enclave, ...),
/// the same key must be used as long as the tokens obtained with it are used.
public protocol OAuthSwiftDPoPSigner {

    /// JWS algorithm of the key, sent as `alg` in the proof header. Default: `ES256`.
    var algorithm: String { get }

    /// Public key as JSON Web Key (RFC 7517), sent as `jwk` in the proof header.
    /// Must contain public members only, ie. for a P-256 key: `kty`, `crv`, `x` and `y`.
    var publicJWK: [String: String] { get }

    /// Sign `message` and return the signature in JWS format (RFC 7518).
    /// For `ES256` this is the 64 bytes concatenation R || S, not a DER encoded signature.
    func sign(_ message: Data) throws -> Data
}

public extension OAuthSwiftDPoPSigner {
    var algorithm: String { return "ES256" }
}

// MARK: - Proof

enum OAuthSwiftDPoP {

    static let proofHeader = "DPoP"
    static let nonceHeader = "DPoP-Nonce"
    static let authenticateHeader = "WWW-Authenticate"
    static let tokenType = "DPoP"
    static let nonceError = "use_dpop_nonce"

    /// Create a DPoP proof JWT for one request.
    /// - Parameters:
    ///   - accessToken: the token sent with the request, `nil` for a request to the token endpoint
    ///   - nonce: the last `DPoP-Nonce` provided by the server which receives the request
    static func proof(signer: OAuthSwiftDPoPSigner, method: String, url: URL, accessToken: String? = nil, nonce: String? = nil,
                      date: Date = Date(), identifier: String = UUID().uuidString) throws -> String {
        let header: [String: Any] = [
            "typ": "dpop+jwt",
            "alg": signer.algorithm,
            "jwk": signer.publicJWK
        ]
        var payload: [String: Any] = [
            "jti": identifier,
            "htm": method,
            "htu": targetURI(url),
            "iat": Int(date.timeIntervalSince1970)
        ]
        if let accessToken = accessToken {
            payload["ath"] = accessTokenHash(accessToken)
        }
        if let nonce = nonce {
            payload["nonce"] = nonce
        }

        let encodedHeader = try JSONSerialization.data(withJSONObject: header, options: []).base64URLEncodedString
        let encodedPayload = try JSONSerialization.data(withJSONObject: payload, options: []).base64URLEncodedString
        let signingInput = "\(encodedHeader).\(encodedPayload)"
        let signature = try signer.sign(Data(signingInput.utf8))
        return "\(signingInput).\(signature.base64URLEncodedString)"
    }

    /// `htu` claim: the request URL without query and fragment
    static func targetURI(_ url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            return url.absoluteString
        }
        components.query = nil
        components.fragment = nil
        return components.string ?? url.absoluteString
    }

    /// `ath` claim: base64url encoded SHA-256 hash of the access token
    static func accessTokenHash(_ accessToken: String) -> String {
        return sha256(Data(accessToken.utf8)).base64URLEncodedString
    }

    static func sha256(_ data: Data) -> Data {
        #if os(Linux)
        return Data(SHA256.hash(data: data))
        #else
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        data.withUnsafeBytes {
            _ = CC_SHA256($0.baseAddress, CC_LONG(data.count), &digest)
        }
        return Data(digest)
        #endif
    }

    /// Nonces are bound to the server which provides them: scheme, host and port
    static func origin(_ url: URL) -> String {
        let scheme = url.scheme?.lowercased() ?? ""
        let host = url.host?.lowercased() ?? ""
        let port = url.port.map { ":\($0)" } ?? ""
        return "\(scheme)://\(host)\(port)"
    }

    static func header(_ name: String, in response: HTTPURLResponse) -> String? {
        for (key, value) in response.allHeaderFields {
            if let key = key as? String, key.caseInsensitiveCompare(name) == .orderedSame, let value = value as? String {
                return value
            }
        }
        return nil
    }

    /// The server rejects the request because the proof contains no nonce or an outdated one.
    /// Authorization server: 400 with `{"error": "use_dpop_nonce"}`.
    /// Resource server: 401 with `WWW-Authenticate: DPoP error="use_dpop_nonce"`.
    static func isNonceError(_ error: NSError, response: HTTPURLResponse) -> Bool {
        if let challenge = header(authenticateHeader, in: response), challenge.contains(nonceError) {
            return true
        }
        if let data = error.userInfo[OAuthSwiftError.ResponseDataKey] as? Data,
            let json = (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any],
            let code = json["error"] as? String {
            return code == nonceError
        }
        return false
    }
}

extension Data {
    /// Base 64 encoding with URL and filename safe alphabet, without padding (RFC 7515)
    var base64URLEncodedString: String {
        return self.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

// MARK: - Nonce

/// Last `DPoP-Nonce` provided by each server
final class OAuthSwiftDPoPNonceStore {

    // Using NSLock for Linux compatible locking
    private let lock = NSLock()
    private var nonces = [String: String]()

    func nonce(for url: URL) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return nonces[OAuthSwiftDPoP.origin(url)]
    }

    func set(_ nonce: String, for url: URL) {
        lock.lock()
        defer { lock.unlock() }
        nonces[OAuthSwiftDPoP.origin(url)] = nonce
    }
}

// MARK: - Credential

extension OAuthSwiftCredential {

    /// `true` if `makeHeaders` adds DPoP proofs to the requests.
    /// A `headersFactory` replaces all the headers creation, DPoP included.
    var isDPoPEnabled: Bool {
        return self.version == .oauth2 && self.dpopSigner != nil && self.headersFactory == nil
    }

    /// Remember the `DPoP-Nonce` provided by a server, to use it in the next proofs sent to this server.
    /// This is done automatically for the requests started by `OAuthSwiftClient`.
    public func updateDPoPNonce(from response: HTTPURLResponse) {
        guard let url = response.url, let nonce = OAuthSwiftDPoP.header(OAuthSwiftDPoP.nonceHeader, in: response), !nonce.isEmpty else {
            return
        }
        self.dpopNonces.set(nonce, for: url)
    }

    /// Remember the nonce provided with the result of a request, if any.
    /// - Returns: `true` if the request failed because the server asks for this nonce: the request must be sent again.
    func updateDPoPNonce(from result: Result<OAuthSwiftResponse, OAuthSwiftError>) -> Bool {
        switch result {
        case .success(let response):
            self.updateDPoPNonce(from: response.response)
            return false
        case .failure(let error):
            guard let nsError = error.underlyingError as NSError?,
                let response = nsError.userInfo[OAuthSwiftError.ResponseKey] as? HTTPURLResponse else {
                    return false
            }
            self.updateDPoPNonce(from: response)
            return OAuthSwiftDPoP.header(OAuthSwiftDPoP.nonceHeader, in: response) != nil
                && OAuthSwiftDPoP.isNonceError(nsError, response: response)
        }
    }

    /// OAuth2 headers when a `dpopSigner` is defined
    func makeDPoPHeaders(signer: OAuthSwiftDPoPSigner, url: URL, method: OAuthSwiftHTTPRequest.Method) -> [String: String] {
        let accessToken = self.oauthToken
        // The server did not bind the access token to the key (ie. it does not support DPoP): use it as bearer token.
        if !accessToken.isEmpty, let tokenType = self.oauthTokenType, tokenType.caseInsensitiveCompare(OAuthSwiftDPoP.tokenType) != .orderedSame {
            return ["Authorization": "Bearer \(accessToken)"]
        }
        do {
            let proof = try OAuthSwiftDPoP.proof(signer: signer, method: method.rawValue, url: url,
                                                 accessToken: accessToken.isEmpty ? nil : accessToken,
                                                 nonce: self.dpopNonces.nonce(for: url))
            var headers = [OAuthSwiftDPoP.proofHeader: proof]
            if !accessToken.isEmpty {
                headers["Authorization"] = "\(OAuthSwiftDPoP.tokenType) \(accessToken)"
            }
            return headers
        } catch {
            // Do not send a bound token without its proof
            OAuthSwift.log?.error("DPoP: could not sign the proof: \(error)")
            return [:]
        }
    }
}

// MARK: - Request handle

/// Handle on a request which could be sent again with a server provided nonce
final class OAuthSwiftDPoPRequestHandle: NSObject, OAuthSwiftRequestHandle {

    // Using NSLock for Linux compatible locking
    private let lock = NSLock()
    private var request: OAuthSwiftRequestHandle
    private var cancelRequested = false

    init(_ request: OAuthSwiftRequestHandle) {
        self.request = request
    }

    /// - Returns: `false` if cancel has been requested: the new request must not be started.
    func replace(with request: OAuthSwiftRequestHandle) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if cancelRequested {
            return false
        }
        self.request = request
        return true
    }

    func cancel() {
        lock.lock()
        cancelRequested = true
        let request = self.request
        lock.unlock()
        request.cancel()
    }
}
