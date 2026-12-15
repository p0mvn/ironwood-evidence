# Scanning diversified Ironwood payments with a 44-byte lattice hint

**The wallet recovered both notes without searching a list of addresses and spent them together to a legacy Ironwood receiver.** This is a local experiment with synthetic funds. The privacy of the extra lattice component is unproven.

[Protocol, assumptions and limits](protocol.md) · [Test output](regtest.log) · [Reproduction script](reproduce.sh) · [Common diff](common.patch) · [Zakura diff](zakura.patch)

## What changed

Each address now carries a different standard ML-KEM-768 public key and a second lattice public vector derived using the same matrix seed. One wallet-wide scanning secret lets the wallet recover a candidate 11-byte diversifier from the 960-byte u component of the KEM ciphertext and a 44-byte hint. The hint uses the same ephemeral vector as encapsulation with fresh, independent error. The wallet regenerates just the candidate address's KEM key pair and verifies the complete hybrid note.

| Item | Previous BLAKE2b prototype | Lattice hint |
| --- | ---: | ---: |
| Raw receiver | 1,227 bytes | 2,379 bytes |
| Opaque field per action | 1,088 bytes | 1,132 bytes |
| Opaque fields for two actions | 2,176 bytes | 2,264 bytes |

This removes the repeated ML-KEM public key when using distinct diversifiers. The scanner performs one candidate derivation and one decapsulation per well-formed hybrid action, regardless of address count. It still needs full delivery data. This is neither a compact scan filter nor a constant-time implementation.

## Reproduce

From the extracted package, with Git, Bash, Rust and Zakura's native dependencies, run

```sh
bash reproduce.sh
```

The script verifies checksums, fetches the upstream bases and restores the bundled commits into fresh sibling directories. It checks each diff against the Git objects, runs six Common tests, then runs the hybrid payment and ordinary NU8 acceptance tests on local ephemeral nodes. The script prints its temporary directory and retains it for inspection. For source verification only, use `bash reproduce.sh --prepare-only`.

| Checkout | Base | Tested commit |
| --- | --- | --- |
| Common | [fd65a951](https://github.com/zakura-core/common/commit/fd65a9512b45628f79444fb87f53cb1df1ac9933) | [18944a2c9c9f987fdc6b0c085ee2e0920552f35a](common.bundle) |
| Zakura | [d016927d](https://github.com/zakura-core/zakura/commit/d016927df0f9aa89cacf49101434464cbb2d3784) | [0a14141b3954eafc3c8dcade3d5e22c408d97475](zakura.bundle) |

## What the tests cover

- All 25 ML-KEM-768 encapsulation cases in the pinned NIST fixture match standard ciphertexts and shared secrets. The additional hint recovers the chosen diversifier in each case. NIST does not test this extension.
- A separate 25-case arithmetic test compares the reconstructed matrix products and encrypted coefficient prefix against libcrux. The wallet test uses two boundary diversifiers and 198 random ones, regenerates their keys after restoration, and checks incorrect scan and master seeds.
- At height 102 the sender pays Bob 0.68745 and 1.37490 test ZEC at different addresses. At height 103 Bob spends both notes and Carol decrypts 2.06225 test ZEC with ordinary Ironwood after a 0.00010 fee. Both nullifiers match and both transactions survive restart.
- Changing the signed KEM field or hint independently in every action produces eight rejected submissions. A changed hint also fails both local recipient and sender recovery. Wrong keys fail and a legacy recipient needs no KEM key.
- Test IDs, keys and commitments are generated afresh. Compare the checks and values across runs rather than expecting identical transaction IDs.

The new receiver format is experimental. Use only the matching wallet and regtest node. No production key management, security proof, independent cryptographic review, compact scanning or mainnet activation is included.
