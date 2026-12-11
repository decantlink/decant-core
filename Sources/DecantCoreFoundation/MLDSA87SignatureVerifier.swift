import CryptoKit
import DecantCore
import Foundation

/// The Apple-platform ``SignatureVerifier`` adapter for ML-DSA-87 (FIPS 204) via CryptoKit `MLDSA87`.
///
/// Verifies with the **empty context string** (CryptoKit `isValidSignature(_:for:)`), so the signer
/// must sign without a context. The public key is supplied by the app as raw bytes, pinned in the
/// app binary. Use it beside ``Ed25519SignatureVerifier`` through
/// `RuleBundleLoader(requiredSignatures:)`, which requires both to verify.
@available(macOS 26, iOS 26, macCatalyst 26, tvOS 26, watchOS 26, visionOS 26, *)
public struct MLDSA87SignatureVerifier: SignatureVerifier {
  private let publicKey: MLDSA87.PublicKey

  /// Creates a verifier from a raw ML-DSA-87 public key (the 2,592-byte FIPS 204 encoding).
  /// - Parameter rawPublicKey: The raw public-key bytes pinned in the app.
  /// - Throws: If `rawPublicKey` is not a valid ML-DSA-87 public key.
  public init(rawPublicKey: Data) throws {
    publicKey = try MLDSA87.PublicKey(rawRepresentation: rawPublicKey)
  }

  public func verify(_ signature: Data, of message: Data) -> Bool {
    publicKey.isValidSignature(signature, for: message)
  }
}
