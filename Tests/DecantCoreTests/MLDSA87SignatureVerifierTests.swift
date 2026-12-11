import CryptoKit
import DecantCoreFoundation
import Foundation
import Testing

/// ML-DSA-87 known-answer vectors (`Resources/mldsa87-vectors.json`, sources listed in the file).
/// Empty-context cases go through ``MLDSA87SignatureVerifier``; NIST cases with a context check the
/// CryptoKit primitive it wraps. A public key of the wrong length must fail to construct.
struct MLDSA87SignatureVerifierTests {
  struct Vector: Decodable, CustomTestStringConvertible {
    let id: String
    let comment: String
    let publicKey: String
    let message: String
    let context: String
    let signature: String
    let valid: Bool

    var testDescription: String { "\(id): \(comment)" }
  }

  private struct VectorFile: Decodable {
    let cases: [Vector]
  }

  static let vectors: [Vector] = {
    let url = Bundle.module.url(forResource: "mldsa87-vectors", withExtension: "json")!
    return try! JSONDecoder().decode(VectorFile.self, from: Data(contentsOf: url)).cases
  }()

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test(arguments: vectors)
  func knownAnswer(_ vector: Vector) throws {
    let publicKey = try hex(vector.publicKey)
    let message = try hex(vector.message)
    let signature = try hex(vector.signature)
    let accepted: Bool
    if vector.context.isEmpty {
      let verifier = try? MLDSA87SignatureVerifier(rawPublicKey: publicKey)
      accepted = verifier?.verify(signature, of: message) ?? false
    } else {
      let key = try? MLDSA87.PublicKey(rawRepresentation: publicKey)
      accepted =
        key?.isValidSignature(signature, for: message, context: try hex(vector.context)) ?? false
    }
    #expect(accepted == vector.valid)
  }

  @Test func vectorsCoverBothOutcomes() {
    #expect(Self.vectors.count == 25)
    #expect(Self.vectors.filter(\.valid).count == 11)
  }

  @available(macOS 26, iOS 26, tvOS 26, watchOS 26, visionOS 26, *)
  @Test func roundTripWithThrowawayKey() throws {
    let key = try MLDSA87.PrivateKey()
    let message = Data("decant".utf8)
    let verifier = try MLDSA87SignatureVerifier(rawPublicKey: key.publicKey.rawRepresentation)
    #expect(verifier.verify(try key.signature(for: message), of: message))
    #expect(!verifier.verify(try key.signature(for: message, context: Data("x".utf8)), of: message))
  }

  private func hex(_ string: String) throws -> Data {
    var data = Data(capacity: string.utf8.count / 2)
    var index = string.startIndex
    while index < string.endIndex {
      let next = string.index(index, offsetBy: 2)
      data.append(try #require(UInt8(string[index..<next], radix: 16)))
      index = next
    }
    return data
  }
}
