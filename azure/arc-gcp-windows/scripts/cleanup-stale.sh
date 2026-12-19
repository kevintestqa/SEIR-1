#!/usr/bin/env bash
# Removes the stale Arc machine and Entra device left by the 2026-11-21 teardown.
# Run before re-onboarding, signed in to az as the subscription Owner.
set -euo pipefail

RG="${RG:-SEIR-ARC-RG}"
NAME="${NAME:-seir-crosscloud-01}"

echo "Arc machine:"
az connectedmachine show -g "$RG" -n "$NAME" --query "{name:name,status:status}" -o table 2>/dev/null || echo "  (none)"
echo "Entra devices named $NAME:"
DEVICES=$(az rest --method get \
  --url "https://graph.microsoft.com/v1.0/devices?\$filter=displayName eq '$NAME'&\$select=id,deviceId" \
  --query "value[].id" -o tsv)
echo "${DEVICES:-  (none)}"

read -r -p "Delete the above? [y/N] " answer
[[ "$answer" == "y" ]] || { echo "Aborted."; exit 1; }

az connectedmachine delete -g "$RG" -n "$NAME" --yes 2>/dev/null || true
for id in $DEVICES; do
  az rest --method delete --url "https://graph.microsoft.com/v1.0/devices/$id"
done
echo "Done."
