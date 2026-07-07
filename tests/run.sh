#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() {
  printf 'not ok - %s\n' "$1" >&2
  exit 1
}

assert_contains() {
  local haystack=$1 needle=$2 label=$3
  if [[ "$haystack" != *"$needle"* ]]; then
    fail "$label"
  fi
}

cp "$ROOT_DIR/conf/tunnels.json" "$tmp/registry.json"

listing="$(TUNNEL_REGISTRY="$tmp/registry.json" "$ROOT_DIR/bin/tunnel" list)"
assert_contains "$listing" "dns-primary" "list includes dns-primary"
assert_contains "$listing" "15353" "list includes local port"

dry_run="$(TUNNEL_REGISTRY="$tmp/registry.json" TUNNEL_DRY_RUN=1 "$ROOT_DIR/bin/tunnel" start dns-primary)"
assert_contains "$dry_run" "ssh" "dry run prints ssh"
assert_contains "$dry_run" "15353:ns1.dns.internal:53" "dry run includes forward"

if TUNNEL_REGISTRY="$tmp/registry.json" "$ROOT_DIR/bin/tunnel" start missing >/dev/null 2>&1; then
  fail "unknown tunnel should fail"
fi

printf '{"tunnels": []}\n' > "$tmp/bad.json"
if TUNNEL_REGISTRY="$tmp/bad.json" "$ROOT_DIR/bin/tunnel" list >/dev/null 2>&1; then
  fail "invalid registry should fail"
fi

printf '{"tunnels": {}}\n' > "$tmp/empty.json"
empty_listing="$(TUNNEL_REGISTRY="$tmp/empty.json" "$ROOT_DIR/bin/tunnel" list)"
if [[ -n "$empty_listing" ]]; then
  fail "empty registry should list nothing"
fi

printf 'ok - tunnel manager tests\n'
