# Ironwood payments with ML-KEM-768 on Zakura regtest

**Bob received a hybrid-encrypted Ironwood note and spent that same note to Carol’s existing EC-only Ironwood address.** Both payments were mined by a local Zakura node. The experiment changes note encryption and the v7 transaction encoding. It leaves the Ironwood proof circuit and spend authorization unchanged.

[Original run](regtest.log) · [Package rerun](replay.log) · [Protocol and limits](protocol.md) · [Common diff](common.patch) · [Zakura diff](zakura.patch) · [Runner](reproduce.sh)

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

The runner checks [file hashes](SHA256SUMS), fetches the two pinned upstream commits, applies the Git bundles in new sibling directories, and checks that reversing each patch recovers the upstream tree. It runs the hybrid payment test and the existing NU8 transaction test with the Cargo lockfile. It prints the working directory and keeps the local log there. Use `bash reproduce.sh --prepare-only` to inspect the code without building it.

Expect two passed tests, four modified deliveries rejected, and the message `Bob's mined nullifier matched`. Each run uses fresh keys and disposable regtest funds. Transaction IDs and action positions can change. The original [log](regtest.log) is a selected transcript from an Apple Silicon Mac with Rust 1.98.1. Its 24.76 seconds cover both tests and exclude compilation.

The [package rerun](replay.log) reconstructed the commits from GitHub base revisions and the two bundles. Both tests passed in 25.68 seconds using a shared Cargo build cache. Bob’s note landed at action 1 instead of action 0, and the spend matched in both runs.

## Exact sources

| Repository | Upstream base | Tested commit |
| --- | --- | --- |
| Common | [fd65a951](https://github.com/zakura-core/common/commit/fd65a9512b45628f79444fb87f53cb1df1ac9933) | [25bf277f213fcea33034f4e3b5e3222c16f2cfaa](common.bundle) |
| Zakura | [d016927d](https://github.com/zakura-core/zakura/commit/d016927df0f9aa89cacf49101434464cbb2d3784) | [85c63455e23ec5aae055348d6555b834e8350027](zakura.bundle) |

Start review in `zakura/crates/zakurad/tests/common/zip248/mlkem.rs` for the two payments and `common/crates/orchard/src/regtest_mlkem.rs` for encryption and recovery. The checksums help detect file changes. Use a trusted Git revision of this package to establish provenance.

## Scope

The opt-in `regtest-mlkem` feature uses a custom v7 encoding, raw receivers and full-block scanning. An old address can receive an EC-only payment through a client that understands this encoding. An unmodified node or wallet cannot be assumed to parse it. The experiment does not establish post-quantum spending security, production cryptographic safety, wallet backup, compact scanning or network upgrade readiness.
