#!/usr/bin/env bash
# Make a release of the rules and sign it with the team's key, for the
# eml-analyzer module's "Update rules" to download and Limen to check.
#
#   scripts/sign-rules.sh [--ref REF] [--out DIR]
#
#   --ref REF   the commit that is released (default: HEAD). A tag named as
#               rules/VERSION reads has to point at it.
#   --out DIR   where the two files go (default: dist)
#
# Writes:
#   rules.zip       the rules/ folder of REF, exactly as the repository has it,
#                   stored without compression — the module carries no
#                   decompressor
#   rules.zip.sig   the detached signature of that file
#
# Upload both to the GitHub release of the tag. The module asks for the latest
# release's files by these names, so the names must not change.
#
# A release is taken by the module only if rules/VERSION is higher than the
# rules it already has: raise it with every release, and tag the commit with it.
#
# The key has to be in this machine's keyring; gpg asks for its passphrase.
# RULES_SIGN_KEY names another key than the team's. LIMEN_CLI names a limen-cli
# to check the result with, the way Limen will.
set -euo pipefail

cd "$(dirname "$0")/.."
sign_key="${RULES_SIGN_KEY:-8D151FD231907502BBFA528E140ABA21244518B8}"

ref="HEAD" out="dist"
while [ $# -gt 0 ]; do
    case "$1" in
        --ref) ref="$2"; shift 2 ;;
        --out) out="$2"; shift 2 ;;
        -h|--help) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
        *) echo "usage: $0 [--ref REF] [--out DIR]" >&2; exit 2 ;;
    esac
done

commit=$(git rev-parse --verify "$ref^{commit}")
version=$(git show "$commit:rules/VERSION" | tr -d '[:space:]')
[[ "$version" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || {
    echo "rules/VERSION is not a version: '$version' (numbers with dots between: 1.4.0)" >&2; exit 2; }

# Only what a tag names is released, and the tag is the version.
tagged=$(git rev-parse --verify --quiet "refs/tags/$version^{commit}" || true)
[ "$tagged" = "$commit" ] || {
    echo "the tag $version does not point at ${commit:0:12}: tag the release first" >&2
    echo "  git tag -s $version ${commit:0:12}" >&2
    exit 2; }

gpg --list-secret-keys "$sign_key" >/dev/null 2>&1 || {
    echo "the signing key $sign_key is not in this machine's keyring" >&2; exit 2; }

mkdir -p "$out"
# The commit's files, not the working copy's; no line endings rewritten, and
# nothing compressed.
git -c core.autocrlf=false archive --format=zip -0 -o "$out/rules.zip" "$commit" rules/
echo ">> rules $version, of ${commit:0:12}: $out/rules.zip"

echo ">> signing with $sign_key"
gpg --batch --yes --local-user "$sign_key" --detach-sign -o "$out/rules.zip.sig" "$out/rules.zip"

# Checked the way Limen will check it: by the keys built into Limen.
cli="${LIMEN_CLI:-}"
if [ -z "$cli" ]; then
    for c in ../Limen/target/release/limen-cli ../Limen/target/debug/limen-cli "$(command -v limen-cli || true)"; do
        if [ -n "$c" ] && [ -x "$c" ]; then cli="$c"; break; fi
    done
fi
if [ -n "$cli" ] && "$cli" verify-signature --help >/dev/null 2>&1; then
    if "$cli" verify-signature "$out/rules.zip" "$out/rules.zip.sig"; then :
    elif [ -n "${RULES_SIGN_KEY:-}" ]; then
        echo "   (signed with RULES_SIGN_KEY, which is not one of the keys built into Limen)"
    else
        echo ">> the signature does not verify against the keys built into Limen" >&2; exit 1
    fi
else
    echo "   (no limen-cli found to check the signature with: set LIMEN_CLI)"
fi

echo
echo "upload both to the release of the tag $version, for example:"
echo "  gh release create $version --verify-tag --title \"Rules $version\" $out/rules.zip $out/rules.zip.sig"
