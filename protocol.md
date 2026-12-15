# Ironwood ML-KEM-768 with a 44-byte lattice hint

This is a local, unaudited regtest experiment. Use an isolated chain and synthetic keys. The transaction format and keys are incompatible with the earlier regtest experiments. The branch pairs Zakura with the sibling Common checkout at `18944a2c9c9f987fdc6b0c085ee2e0920552f35a`.

## Reproduce

From Common run the wallet tests.

```sh
cargo test --locked -p zakura-orchard --features regtest-mlkem --lib regtest_mlkem
```

Then from Zakura run the real node test.

```sh
cargo test --locked -p zakura --features regtest-mlkem --test acceptance -- \
  --exact regtest_ironwood_mlkem768_to_legacy --nocapture
```

Alice funds two different receivers belonging to Bob on a fresh NU8 regtest chain. A new scanner recovers both payments from the mined actions with Bob's native incoming viewing key and a restored 64-byte experiment seed. No list of issued addresses enters the scanner. The test verifies the two amounts, memos and sender recovery. It spends both notes to Carol's legacy Ironwood receiver, checks both nullifiers and native decryption, and reads both transactions back after a restart. For each action it separately mutates the KEM and the hint after signing and requires rejection. Local decryption tests also change the hint without relying on consensus rejection.

## Encoding

The 2,379-byte raw receiver contains the 11-byte diversifier d, 32-byte native transmission key, 1,184-byte ML-KEM-768 encapsulation key ek and 1,152-byte scanning public vector. The latter uses three polynomials of 256 coefficients each, encoded as canonical 12-bit values below 3329. The matrix seed rho is already the last 32 bytes of ek. Validate both encodings, authenticate the entire receiver externally and select legacy encryption explicitly. Canonical encoding alone cannot prove that the recipient controls both keys.

Each extended v7 Ironwood action contributes exactly 1,132 bytes. The first 1,088 are the standard ML-KEM-768 ciphertext (960 bytes u and 128 bytes v). The last 44 are the hint. The existing regtest bit 7 in the wire flag byte introduces the fields in action order. The extended flag and all fields are bound by the transaction effects digest. The circuit continues to see its normal flags. The node rejects this experimental extension outside non-coinbase regtest transactions. Legacy and padding outputs use disposable encapsulations and hints. Legacy confidentiality remains EC-only. An updated parser is still required.

## Key derivation and scanning

Use a separate high-entropy 64-byte seed per account and scope. This prototype does not define a production wallet derivation path. The first 32 bytes are the master for diversified keys. The other 32 bytes seed a single secret scan vector. Reusing the seed and diversifier repeats the same public components.

1. Derive 64 bytes with keyed BLAKE2b-512 using the master, personalization `Zcash_IW_KeyGen3` and input d. Pass these bytes to libcrux ML-KEM-768 key generation. Use SHAKE256 with counters 0–2 and centered binomial sampling with eta 2 for the scan secret. Generate independent address error using BLAKE2b-256 personalized with `Zcash_IW_ErrGen3` over master || d || rho, followed by the same sampler with counters 3–5. Construct the scan vector as A(rho) times the scan secret plus the address error, in the ML-KEM transform domain.
2. Encapsulate with libcrux using fresh 32-byte randomness m. Reconstruct the ephemeral polynomial vector y from the second half of SHA3-512(m || SHA3-256(ek)) using counters 0–2. The standard KEM remains unchanged. Use the scanning public vector and y to compute a second inner product. Transform back to coefficients and add a fresh, independently sampled error polynomial. Add 1665 for a one bit and zero for a zero bit to the first 88 coefficients. Read the bits of d least significant first and compress each coefficient to four bits. Pack the even coefficient in the low nibble.
3. The recipient decompresses u and subtracts the scan secret's inner product with it from the expanded hint. Rounding yields one candidate d. Regenerate one ML-KEM key pair for that d and decapsulate once. Every well-formed unrelated action also incurs this work. There is no inexpensive rejection tag.
4. Accept only after authenticated note decryption, matching the recovered diversifier to the plaintext, and verifying the commitment and ephemeral key. The candidate is never a payment by itself. The code has no search over issued addresses. This is an operation-count claim, not a timing side-channel guarantee.

Each hash below uses BLAKE2b with a 32-byte digest and the 16-byte ASCII personalization shown. Concatenate the fixed-width inputs in order. The suite is the ten ASCII bytes `ML-KEM-768`. Delivery means the entire 1,132-byte field including the hint.

| Purpose | Personalization | Inputs |
| --- | --- | --- |
| Public-key hash | `Zcash_IW_KemPub3` | ek |
| Note key | `Zcash_IW_Hybrid3` | Native EC note key, ML-KEM shared secret, suite, public-key hash, ephemeral public key, note commitment, delivery |
| Recovery key | `Zcash_IW_OutKey3` | Native outgoing cipher key, suite, delivery |

All other hash inputs are 32 bytes. The outgoing field seals the diversified EC public key and final note key. Sender recovery cannot establish recipient decryptability.

## Evidence and limitations

[FIPS 203](https://doi.org/10.6028/NIST.FIPS.203) defines the ML-KEM primitives. It does not standardize this hint. The test fixture is group 2 of the [NIST ACVP encapsulation vectors](https://github.com/usnistgov/ACVP-Server/tree/c719d09ba78c58c8a2083f0967c23fafb2e088bc/gen-val/json-files/ML-KEM-encapDecap-FIPS203). Concatenate the hex-decoded ek, m, c and k for each tcId in order from prompt.json and expectedResults.json. The resulting fixture has SHA-256 digest `082fc42b28e2a8fc2a91946f95728ee328466b841add4b2674cdc4d4a080ad68`. NIST covers only the original ciphertext and shared secret. The hint tests are local.

The intended benefit is that an observer who knows an address and can break ECDH still lacks the wallet's scan secret. No proof establishes this. The design adds a related public vector and a second ciphertext component using the same ephemeral vector. Key privacy, shared-secret security, linkability across many addresses, malicious inputs and the probability of losing a note to rounding failure require independent analysis. The extra lattice arithmetic is reference code with no constant-time or full memory-erasure guarantees. The PoC uses full blocks. It does not reduce scanning bandwidth, support production addresses or change spending proofs.
