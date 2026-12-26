#!/usr/bin/env bash
# =============================================================================
# qos/precheck.sh  -  Quality-of-Service gate for the cross-cloud test users HW
# -----------------------------------------------------------------------------
# Owner:   Claude (QoS role). The student writes ALL Terraform; this script only
#          READS it and reports. It never edits .tf / .tfvars files.
#
# Usage:   qos/precheck.sh [tf-dir]        # default tf-dir: entra-user-setup
#          Exit code = number of failed checks (0 = all green).
#          Full logs per check land in qos/out/<check>.log (git-ignored).
#
# Checks (in order):
#   fmt         terraform fmt -check  -> style only, never rewrites files
#   init        provider download into the TEMP copy (-backend=false, no state)
#   validate    syntax + type checking against the provider schemas
#   tflint      lint rules from ../.tflint.hcl (aws / google / azurerm rulesets)
#   checkov     security/misconfig scan (e.g. CKV_GCP_117 flags basic roles)
#   no-secrets  grep for hard-coded password/secret strings in *.tf
#
# Lesson learned (Gate 2, finding F5): an earlier version ran `terraform init`
# directly in the student's folder and rewrote their .terraform.lock.hcl
# (google provider pinned to 4.85.0). It now works on a throwaway copy instead.
# =============================================================================
set -uo pipefail   # no -e: we want every check to run even if one fails

# Repo root (one level above qos/). Exported so the `bash -c` used by the
# tflint check can see it - a plain variable is not inherited by subshells.
export ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/${1:-entra-user-setup}"; [ -d "$SRC" ] || { echo "no such dir: $SRC"; exit 1; }

# Read-only QoS: copy the folder to a temp dir and work there, so `init` never
# touches the student's .terraform/ or lock file. The trap deletes the copy on
# exit. .terraform/ IS copied (providers already downloaded) because a fresh
# init in the copy once failed on a registry timeout. State and plan files are
# excluded - they can contain passwords and are not needed for static checks.
WORK="${TMPDIR:-/tmp}/qos-precheck.$$"; mkdir -p "$WORK"; trap 'rm -rf "$WORK"' EXIT
rsync -a --exclude '*.tfstate*' --exclude '*.tfplan' "$SRC/" "$WORK/"
cd "$WORK"

OUT="$ROOT/qos/out"; mkdir -p "$OUT"
pass=0; fail=0

# check <name> <command...>  -> runs the command, logs output, prints ✅/❌
check() { local name=$1; shift; if "$@" >"$OUT/$name.log" 2>&1; then echo "✅ $name"; ((pass++)); else echo "❌ $name (see $OUT/$name.log)"; ((fail++)); fi; }

check fmt       terraform fmt -check -recursive -diff
check init      terraform init -backend=false -input=false
check validate  terraform validate
check tflint    bash -c 'tflint --init --config "$ROOT/.tflint.hcl" >/dev/null && tflint --config "$ROOT/.tflint.hcl"'
check checkov   checkov -d . --framework terraform --quiet --compact
# Matches e.g. password = "Hunter2xyz" but NOT password = var.x or "${...}" (the
# [^\"$] excludes interpolations). random_password results are never in .tf.
check no-secrets bash -c '! grep -RInE "(password|secret|client_secret)\s*=\s*\"[^\"$]{6,}\"" --include=*.tf .'

echo "---- $pass passed, $fail failed"
exit $fail
