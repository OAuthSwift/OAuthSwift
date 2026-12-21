//
//  OAuthSwiftDPoPP256Signer.swift
//  OAuthSwift
//
//  Default DPoP signer: ES256 with a P-256 key.
//

import Foundation

#if canImport(CryptoKit)
import CryptoKit
#elseif canImport(Crypto)
import Crypto
#endif

#if canImport(CryptoKit) || canImport(Crypto)

/// DPoP signer using a P-256 private key (`ES256`).
///
/// The key is kept in memory only. To keep using the tokens bound to it after a restart, store `rawRepresentation`
/// in a secure place such as the Keychain and restore the signer with `init(rawRepresentation:)`.
@available(iOS 13.0, macOS 10.15, tvOS 13.0, watchOS 6.0, *)
public struct OAuthSwiftDPoPP256Signer: OAuthSwiftDPoPSigner {

    private let privateKey: P256.Signing.PrivateKey

    /// Create a signer with a new random private key.
    public init() {
        self.privateKey = P256.Signing.PrivateKey()
    }

    /// Restore a signer from the `rawRepresentation` of its private key.
    public init(rawRepresentation: Data) throws {
        self.privateKey = try P256.Signing.PrivateKey(rawRepresentation: rawRepresentation)
    }

    /// The private key. This is a secret: store it in the Keychain only.
    public var rawRepresentation: Data {
        return privateKey.rawRepresentation
    }

    public var publicJWK: [String: String] {
        // X || Y, 32 bytes each
        let coordinates = privateKey.publicKey.rawRepresentation
        let size = coordinates.count / 2
        return [
            "kty": "EC",
            "crv": "P-256",
            "x": coordinates.prefix(size).base64URLEncodedString,
            "y": coordinates.suffix(size).base64URLEncodedString
        ]
    }

    public func sign(_ message: Data) throws -> Data {
        // R || S, as expected by JWS
        return try privateKey.signature(for: message).rawRepresentation
    }
}

#endif
