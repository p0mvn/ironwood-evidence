# Ironwood payments with ML-KEM-768 and BLAKE2b-256 on Zakura regtest

**Bob received a hybrid-encrypted Ironwood note and spent that same note to Carol’s existing EC-only Ironwood address.** Both payments were mined by a local Zakura node. The experiment changes note encryption and the v7 transaction encoding. It leaves the Ironwood proof circuit and spend authorization unchanged.

[Original run](regtest.log) · [Package rerun](replay.log) · [Protocol and limits](protocol.md) · [Common diff](common.patch) · [Zakura diff](zakura.patch) · [Runner](reproduce.sh)

This version uses personalized BLAKE2b-256 for the public-key hash, hybrid note key and sender recovery key. It retains native Ironwood encryption for legacy payments and uses ML-KEM-768 unchanged. Use a fresh chain. Hybrid notes from the [previous HKDF version](https://github.com/valargroup/zakura/tree/3cd604916d2f6290753cd436c2b33c795f77f6ea) require that version to decrypt. The SHA-256 checksums in this package verify files only.

## What happened on the chain

| Block | Payment | What the test checked |
| --- | --- | --- |
| 102 | Alice → Bob, 2.06235 ZEC | Bob scanned the mined transaction using his Ironwood viewing key and ML-KEM-768 private key. EC alone and either wrong key failed. |
| 103 | Bob → Carol, 2.06225 ZEC | The spend included the recovered note’s nullifier exactly once. Carol decrypted the payment with her ordinary Ironwood viewing key. The fee was 10,000 zatoshis. |

The nullifier is the unique value the network records when the note is spent. Matching it ties the two payments together in this test. The match uses Bob’s private wallet data.

Both transactions passed mempool admission, block template selection, proposal validation and mining. Both senders recovered their outputs. After restarting the node, the test read both transactions back from their blocks. Changing one ciphertext at a time after signing caused four submissions to be rejected.

Each transaction included two actions. The experiment adds 1,088 bytes to every action, including padding and legacy payments, for **2,176 bytes per transaction** in this run. The legacy output carries a disposable encapsulation and retains EC-only confidentiality.

## Reproduce

Use Git, Bash and the normal Rust and native build dependencies for Zakura. From this directory run

```sh
bash reproduce.sh
```

The runner checks [file hashes](SHA256SUMS), fetches the two pinned upstream commits, applies the Git bundles in new sibling directories, and checks that reversing each patch recovers the upstream tree. It checks the Common wallet against independent BLAKE2b vectors, exercises malformed addresses and ciphertext changes, then runs the hybrid payment and existing NU8 transaction tests. Both builds use their committed lockfiles. It prints the working directory and keeps the local log there. Use `bash reproduce.sh --prepare-only` to inspect the code without building it.

Expect three wallet tests and two acceptance tests to pass, four modified deliveries to be rejected, and the message `Bob's mined nullifier matched`. Each run uses fresh keys and disposable regtest funds. Transaction IDs and action positions can change.

The [original run](regtest.log) and [package rerun](replay.log) took 26.50 and 26.87 seconds respectively for the two acceptance tests on an Apple Silicon Mac with Rust 1.98.1. These timings exclude compilation. The rerun restored both repositories from their upstream bases and Git bundles, using a shared build cache. Each log contains selected output.

## Exact sources

| Repository | Upstream base | Tested commit |
| --- | --- | --- |
| Common | [fd65a951](https://github.com/zakura-core/common/commit/fd65a9512b45628f79444fb87f53cb1df1ac9933) | [9868c4c4250c87789c6b38fbf8495ccf59270a9a](common.bundle) |
| Zakura | [d016927d](https://github.com/zakura-core/zakura/commit/d016927df0f9aa89cacf49101434464cbb2d3784) | [585e2776c76559baf0d988157b0d3a59067f9fa5](zakura.bundle) |

Start review in `zakura/crates/zakurad/tests/common/zip248/mlkem.rs` for the two payments and `common/crates/orchard/src/regtest_mlkem.rs` for encryption and recovery. The checksums help detect file changes. Use a trusted Git revision of this package to establish provenance.

## Diversifiers and scanning

The test creates one hybrid receiver. It preserves Ironwood’s 11-byte diversifier and 32-byte diversified EC public key, then appends a separately generated 1,184-byte ML-KEM public key. The experiment never derives an ML-KEM key from a diversifier.

Reusing an ML-KEM public key across receivers links their addresses to anyone who sees both. The on-chain field carries the ciphertext, not that public key. Giving each address its own ML-KEM key would remove the repeated bytes, but the diversifier is encrypted inside the note. With this scanner a wallet may have to try every candidate ML-KEM key per action before it can read the diversifier. Efficient, unlinkable multi-address scanning remains open.

## Scope

The opt-in `regtest-mlkem` feature uses a custom v7 encoding, raw receivers and full-block scanning. An old address can receive an EC-only payment through a client that understands this encoding. An unmodified node or wallet cannot be assumed to parse it. The experiment does not establish post-quantum spending security, production cryptographic safety, wallet backup, compact scanning or network upgrade readiness.
