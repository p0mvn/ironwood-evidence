#!/usr/bin/env bash
# Reconstruct the tested commits in new sibling directories. Keep them for inspection.
set -euo pipefail
cd "$(dirname "$0")"
package=$PWD
case "${1:-}" in
  ""|--prepare-only) ;;
  *) echo "Usage: bash reproduce.sh [--prepare-only]" >&2; exit 2 ;;
esac
if command -v shasum >/dev/null; then
    shasum -a 256 -c SHA256SUMS
else
    sha256sum -c SHA256SUMS
fi
dest=$(mktemp -d "${TMPDIR:-/tmp}/ironwood-mlkem.XXXXXXXX")
printf 'Working directory: %s\n' "$dest"

restore() {
    local name=$1 base=$2 head=$3 source=$4
    local repo="$dest/$name"
    git init -q "$repo"
    git -C "$repo" fetch --quiet --no-tags --depth=1 "$source" "$base"
    git -C "$repo" bundle verify "$package/$name.bundle"
    git -C "$repo" fetch -q --no-tags "$package/$name.bundle" HEAD
    test "$(git -C "$repo" rev-parse FETCH_HEAD)" = "$head"
    git -C "$repo" merge-base --is-ancestor "$base" "$head"
    git -C "$repo" checkout --quiet --detach "$head"
    git -C "$repo" apply --reverse --check "$package/$name.patch"
    git -C "$repo" apply --cached --reverse "$package/$name.patch"
    git -C "$repo" diff --cached --exit-code --quiet "$base"
    git -C "$repo" read-tree "$head"
    git -C "$repo" diff --exit-code --quiet
    printf 'Verified %s %s\n' "$name" "$head"
}

restore common fd65a9512b45628f79444fb87f53cb1df1ac9933 18944a2c9c9f987fdc6b0c085ee2e0920552f35a \
    "${COMMON_REPO:-https://github.com/zakura-core/common.git}"
restore zakura d016927df0f9aa89cacf49101434464cbb2d3784 0a14141b3954eafc3c8dcade3d5e22c408d97475 \
    "${ZAKURA_REPO:-https://github.com/zakura-core/zakura.git}"
if [[ ${1:-} == --prepare-only ]]; then exit 0; fi

export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$dest/target}"
export CARGO_INCREMENTAL=0 CARGO_PROFILE_DEV_DEBUG=0
cd "$dest/common"
cargo test --locked -q -p zakura-orchard --features regtest-mlkem --lib regtest_mlkem \
    2>&1 | tee "$dest/derivations.log"
grep -q '^test result: ok. 6 passed; 0 failed;' "$dest/derivations.log"

cd "$dest/zakura"
export SOURCE_DATE_EPOCH="$(git log -1 --format=%ct)"
cargo test --locked -q -p zakura --features regtest-mlkem --test acceptance -- \
    --exact regtest_ironwood_mlkem768_to_legacy regtest_v7_transactions_across_nu8 \
    --test-threads=1 --nocapture 2>&1 | tee "$dest/run.log"
grep -q '^test result: ok. 2 passed; 0 failed;' "$dest/run.log"
grep -q "^Both mined nullifiers matched" "$dest/run.log"
test "$(grep -c '^regtest modified delivery rejected' "$dest/run.log")" -eq 8
printf 'Wallet and node tests passed. Local log: %s/run.log\n' "$dest"
