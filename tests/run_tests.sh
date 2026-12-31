#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FPC_BIN="${FPC:-fpc}"
OUT="$(mktemp -d /tmp/powerftp-tests.XXXXXX)"
trap 'rm -rf "$OUT"' EXIT

cd "$ROOT"
COMMON=(-Mobjfpc -Sh -Fusrc -Fuvendor/synapse -FE"$OUT")

run_test() {
  local source="$1" name="$2" timeout_seconds="$3"
  echo "== $name =="
  "$FPC_BIN" "${COMMON[@]}" "$source" >/dev/null
  timeout "$timeout_seconds" "$OUT/$name"
}

run_test tests/test_core.pas test_core 60
run_test tests/test_updates.pas test_updates 60
run_test tests/test_server_client.pas test_server_client 120
run_test tests/test_passive_fallback.pas test_passive_fallback 60
run_test tests/test_compare.pas test_compare 120
run_test tests/test_queue.pas test_queue 180

echo "All PowerFTP tests passed."
