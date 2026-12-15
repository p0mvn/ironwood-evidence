# Ironwood ML-KEM-768 regtest

Use two sibling local checkouts named `zakura` and `common`. This branch patches the Common dependencies in Cargo.toml to the sibling directory. Use Common commit `9868c4c4250c87789c6b38fbf8495ccf59270a9a` (based on the sources published as Common 7.0.0). The branch is a local experiment. Keep its incompatible transaction format on a disposable regtest chain.

## Run the payment test

From the Zakura checkout, using the normal Rust and native dependencies needed to build Zakura, run

```sh
cargo test --locked -p zakura --features regtest-mlkem --test acceptance -- \
  --exact regtest_ironwood_mlkem768_to_legacy --nocapture
```

The test starts its own node, mines mature transparent funding, and submits two v7 transactions through RPC. Each must enter the mempool, appear in the block template, pass proposal validation and be mined. The test uses an isolated data directory and stops the node at the end. It requires neither an existing wallet nor a running node. Keys and transaction IDs change on each run.

1. Alice pays Bob's hybrid Ironwood receiver. Bob uses both his incoming viewing key and his independent ML-KEM private key to scan the transaction fetched from the chain. Native EC decryption and either wrong key must fail.
2. Bob constructs a witness using the commitments in the mined transaction. The test's earlier blocks contain no Ironwood outputs. He spends the recovered note to Carol's ordinary Ironwood address, deducting the shielded transaction fee. The second mined transaction must contain the nullifier of the recovered note exactly once. Carol decrypts with Common's native Ironwood reader.
3. Both senders check outgoing recovery. The node must reject changes to every opaque field after signing. After restarting the node, the test reads both payments back again.

## Encoding and scope

The opt-in v7 Ironwood effecting payload sets bit 7 of the wire flag byte and appends one 1,088-byte opaque field per action after that byte, in action order. Both implementations hash the extended wire flag and the concatenated fields after the three existing action digests. The proof and the circuit use the original flags. The decoder enforces the full length. Consensus rejects this extension outside non-coinbase regtest payments. Normal v7 payments remain valid. Each extended bundle includes the same number of fields as actions, including padding. The node treats these bytes as opaque.

The raw hybrid receiver contains a 43-byte native address and a validated 1,184-byte ML-KEM-768 public key. Legacy and padding outputs use disposable encapsulations. Legacy payments retain EC-only confidentiality. The hybrid outgoing field encrypts the diversified EC public key and the final note key for the sender.

## BLAKE2b-256 derivation, experiment 2

Each row uses unkeyed BLAKE2b with a 32-byte digest and the indicated 16 ASCII bytes in its personalization parameter. Concatenate the fields in order without separators. The suite is the ten ASCII bytes `ML-KEM-768`. The ciphertext is the entire 1,088-byte ML-KEM ciphertext.

| Purpose | Personalization | Input in order |
| --- | --- | --- |
| Public-key hash | `Zcash_IW_KemPub2` | ML-KEM public key (1,184 bytes) |
| Recipient note key | `Zcash_IW_Hybrid2` | Native EC note key, ML-KEM shared secret, suite, public-key hash, ephemeral public key, note commitment, ciphertext |
| Sender recovery key | `Zcash_IW_OutKey2` | Native outgoing cipher key, suite, ciphertext |

All remaining inputs are 32 bytes each. Native Ironwood derives its EC and outgoing keys as usual. ML-KEM-768 is unchanged. The fixed widths make the concatenation unambiguous. Distinct personalization strings separate the three uses. For an honest sender and an authenticated receiver, the design aims to keep the note key hidden if one input secret remains unpredictable. This assumes an uncompromised sender recovery key. These are experimental design goals and require independent cryptographic review.

The previous HKDF experiment and this one use the same wire layout but derive incompatible hybrid keys. Use a fresh regtest chain. The wallet never retries a failed hybrid decryption with the previous derivation.

The test uses synthetic funds and full-block scanning with Common wallet code. It does not implement wallet persistence, seed recovery, a Unified Address type, lightwalletd, PCZT signing or hardware wallet support. Sender recovery alone cannot prove recipient decryptability. A production design needs cryptographic review, a downgrade-resistant address format, key derivation, a network upgrade and a bandwidth assessment.
