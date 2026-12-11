import CryptoKit
import DecantCoreFoundation
import Foundation
import Testing

@testable import DecantCore

/// Hybrid loading (Ed25519 + ML-DSA-87): a bundle loads only if every required detached signature
/// verifies. Uses throwaway keypairs generated per test.
struct HybridSignatureTests {
  static let ed25519Name = "rules.bundle.json.sig"
  static let mldsaName = "rules.bundle.json.mldsa87.sig"

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  private struct Fixture {
    let ed25519Key = Curve25519.Signing.PrivateKey()
    let mldsaKey: MLDSA87.PrivateKey
    let bytes: Data
    let loader: RuleBundleLoader

    init() throws {
      mldsaKey = try MLDSA87.PrivateKey()
      let url = try #require(Bundle.module.url(forResource: "rules.bundle", withExtension: "json"))
      bytes = try Data(contentsOf: url)
      loader = RuleBundleLoader(requiredSignatures: [
        HybridSignatureTests.ed25519Name: try Ed25519SignatureVerifier(
          rawPublicKey: ed25519Key.publicKey.rawRepresentation),
        HybridSignatureTests.mldsaName: try MLDSA87SignatureVerifier(
          rawPublicKey: mldsaKey.publicKey.rawRepresentation),
      ])
    }

    func signatures(over message: Data) throws -> [String: Data] {
      [
        HybridSignatureTests.ed25519Name: try ed25519Key.signature(for: message),
        HybridSignatureTests.mldsaName: try mldsaKey.signature(for: message),
      ]
    }

    func expectRejected(_ signatures: [String: Data]) {
      #expect(throws: RuleBundleLoader.LoadError.badSignature) {
        try loader.load(bundleBytes: bytes, signatures: signatures, cachedGeneration: nil)
      }
    }
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func validPairAccepted() throws {
    let f = try Fixture()
    let bundle = try f.loader.load(
      bundleBytes: f.bytes, signatures: try f.signatures(over: f.bytes), cachedGeneration: nil)
    #expect(bundle.generation == 1)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func mldsaMissingRejected() throws {
    let f = try Fixture()
    var signatures = try f.signatures(over: f.bytes)
    signatures[Self.mldsaName] = nil
    f.expectRejected(signatures)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func ed25519MissingRejected() throws {
    let f = try Fixture()
    var signatures = try f.signatures(over: f.bytes)
    signatures[Self.ed25519Name] = nil
    f.expectRejected(signatures)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test(arguments: [ed25519Name, mldsaName])
  func eitherSignatureInvalidRejected(name: String) throws {
    let f = try Fixture()
    var signatures = try f.signatures(over: f.bytes)
    signatures[name]![0] ^= 0x01
    f.expectRejected(signatures)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func swappedSignaturesRejected() throws {
    let f = try Fixture()
    let signatures = try f.signatures(over: f.bytes)
    f.expectRejected([
      Self.ed25519Name: signatures[Self.mldsaName]!,
      Self.mldsaName: signatures[Self.ed25519Name]!,
    ])
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test(arguments: [ed25519Name, mldsaName])
  func signatureOverDifferentBytesRejected(name: String) throws {
    let f = try Fixture()
    var signatures = try f.signatures(over: f.bytes)
    signatures[name] = try f.signatures(over: f.bytes + Data([0x20]))[name]
    f.expectRejected(signatures)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test(arguments: [ed25519Name, mldsaName])
  func truncatedSignatureRejected(name: String) throws {
    let f = try Fixture()
    var signatures = try f.signatures(over: f.bytes)
    signatures[name] = signatures[name]!.dropLast()
    f.expectRejected(signatures)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test(arguments: [ed25519Name, mldsaName])
  func oversizedSignatureRejected(name: String) throws {
    let f = try Fixture()
    var signatures = try f.signatures(over: f.bytes)
    signatures[name]!.append(0x00)
    f.expectRejected(signatures)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func singleSignatureLoadDoesNotDowngrade() throws {
    let f = try Fixture()
    let signature = try f.ed25519Key.signature(for: f.bytes)
    #expect(throws: RuleBundleLoader.LoadError.badSignature) {
      try f.loader.load(bundleBytes: f.bytes, signature: signature, cachedGeneration: nil)
    }
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func emptyPolicyRejectsEverything() throws {
    let f = try Fixture()
    let signatures = try f.signatures(over: f.bytes)
    #expect(throws: RuleBundleLoader.LoadError.badSignature) {
      try RuleBundleLoader(requiredSignatures: [:]).load(
        bundleBytes: f.bytes, signatures: signatures, cachedGeneration: nil)
    }
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func unrequiredSignatureIgnored() throws {
    let f = try Fixture()
    var signatures = try f.signatures(over: f.bytes)
    signatures["rules.bundle.json.other.sig"] = Data([0x00])
    let bundle = try f.loader.load(
      bundleBytes: f.bytes, signatures: signatures, cachedGeneration: nil)
    #expect(bundle.generation == 1)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func rollbackStillEnforcedAfterBothVerify() throws {
    let f = try Fixture()
    let signatures = try f.signatures(over: f.bytes)
    #expect(throws: RuleBundleLoader.LoadError.rollback(generation: 1, cached: 1)) {
      try f.loader.load(bundleBytes: f.bytes, signatures: signatures, cachedGeneration: 1)
    }
  }

  /// Fails, rather than letting the ML-DSA tests skip silently, on an OS without CryptoKit `MLDSA87`.
  @Test func mldsaTestsRunOnThisOS() {
    if #unavailable(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26) {
      Issue.record("ML-DSA-87 tests need OS 26 or later; they were skipped")
    }
  }
}
