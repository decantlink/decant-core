# decant-core — Decant rule engine (public, MIT)

Deterministic, on-device URL-cleaning engine. Consumes the signed rule bundle defined by
`decant-rules`; exposes the cleaning API the app depends on. Foundation-only core; no UIKit/
SwiftUI/AppKit. Standalone Swift package — clones build with no extra setup.

## Structure

```
Sources/DecantCore/           pure engine (Foundation only: URL/Data/Date; no CryptoKit)
  Engine/                     RuleEngine, CleanResult, RuleCompiler, CompiledRuleSet,
                              QueryParameters, URLParts
  Loading/                    RuleBundleLoader, SignatureVerifier (protocol)
  Models/                     Rule, RuleBundle, Codable, decoding errors
  Validation/                 RuleValidator, RuleDiagnostic
Sources/DecantCoreFoundation/ CryptoKit-backed Ed25519 and ML-DSA-87 verifiers (kept out of the pure core)
Tests/DecantCoreTests/        model decoding, bundle loader, hybrid signatures + ML-DSA-87 vectors,
                              validator, URL-fidelity, query splicing
```

## Commands

| Command | Description |
|---|---|
| `swift build` | build both library products |
| `swift test` | run all tests (uses bundled `Resources/rules.bundle.json` + fidelity corpus) |

Products: `DecantCore` (pure) + `DecantCoreFoundation` (Apple crypto adapter). Platforms macOS 13 / iOS 16+;
`MLDSA87SignatureVerifier` needs OS 26 (CryptoKit `MLDSA87`), so its tests need a macOS 26+ host.

## Preflight

Before every push, both must pass:

```
xcrun swift-format lint --recursive --strict Sources Tests
swift test
```

`mise run preflight` runs the same two commands; `mise run install-hooks` installs a git pre-push hook that does so
automatically. Formatting rules live in `.swift-format`.

## Conventions

- `DecantCore` stays **crypto-free and platform-free** — anything needing CryptoKit/Apple SDKs goes in `DecantCoreFoundation`.
- Engine is **deterministic + side-effect-free**: same URL → same `CleanResult`; URLs never leave the device.
- Runtime never re-serializes rules — verify bytes, then parse, then compile to in-memory indices.
- Swift Testing rejects `@Test` inside a type marked `@available`: put `@available` on each test function.

## Contracts

- Engine API → **canonical here**: `RuleEngine.clean(_:) -> CleanResult` — the public seam consumers depend on.
- Bundle loading → **canonical here**: `RuleBundleLoader`. One signature: `init(verifier:)` +
  `load(bundleBytes:signature:cachedGeneration:)` (unchanged since 0.3.0). Several:
  `init(requiredSignatures:)` + `load(bundleBytes:signatures:cachedGeneration:)`, every one must verify.
  Any failure is `LoadError.badSignature`. Signature file names come from `decant-rules`.
- Query tokenizer/splicer → **canonical here**: `QueryParameters` (public). `clean` runs on it; never add a second
  query split or splice.
- Rule data format → **consumed from** `decant-rules/SCHEMA.md` + `schema/*.json`. Don't redefine the schema here; conform the decoder/validator to it.

## Pointers
- Engine rationale + invariants: `DESIGN.md`. Rule data contract: `decant-rules` (`SCHEMA.md`).

<!-- Update on: public API change, new target/product, changed schema conformance, new test resource. -->
