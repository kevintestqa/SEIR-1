#!/usr/bin/env bash
# QoS gate (Claude-owned): static checks on the student's Terraform. Never edits .tf files.
set -uo pipefail
# usage: qos/precheck.sh [tf-dir]   (default: entra-user-setup)
export ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/${1:-entra-user-setup}"; [ -d "$SRC" ] || exit 1
# Read-only QoS: run against a throwaway copy so init never touches the student's .terraform or lock file.
WORK="${TMPDIR:-/tmp}/qos-precheck.$$"; mkdir -p "$WORK"; trap 'rm -rf "$WORK"' EXIT
rsync -a --exclude '*.tfstate*' --exclude '*.tfplan' "$SRC/" "$WORK/"
cd "$WORK"
OUT="$ROOT/qos/out"; mkdir -p "$OUT"
pass=0; fail=0
check() { local name=$1; shift; if "$@" >"$OUT/$name.log" 2>&1; then echo "✅ $name"; ((pass++)); else echo "❌ $name (see $OUT/$name.log)"; ((fail++)); fi; }
check fmt       terraform fmt -check -recursive -diff
check init      terraform init -backend=false -input=false
check validate  terraform validate
check tflint    bash -c 'tflint --init --config "$ROOT/.tflint.hcl" >/dev/null && tflint --config "$ROOT/.tflint.hcl"'
check checkov   checkov -d . --framework terraform --quiet --compact
check no-secrets bash -c '! grep -RInE "(password|secret|client_secret)\s*=\s*\"[^\"$]{6,}\"" --include=*.tf .'
echo "---- $pass passed, $fail failed"
exit $fail
