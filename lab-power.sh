#!/usr/bin/env bash
# Pause or resume the cross-cloud labs without losing anything.
#
#   ./lab-power.sh pause    stop the GCP VM and BALBANK-APP01, remove the AWS VPC endpoints
#   ./lab-power.sh resume   recreate the endpoints, start both VMs, fix /etc/hosts
#   ./lab-power.sh status   show what is on
#
# Kept running on purpose: AWS Managed AD (cannot be stopped; deleting it loses the domain),
# IAM Identity Center, Entra users/groups/CA policies, the Arc machine resource (all free).
# The choice is stored in power.auto.tfvars (gitignored), so a later plain `terraform apply`
# keeps it. Each apply shows its plan and asks before changing anything.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
ARC="$ROOT/azure/arc-gcp-windows/terraform"
AWS="$ROOT/aws/balerica-cross-cloud/terraform"
VM_NAME="seir-crosscloud-01"

apply() { # dir paused
  echo "lab_paused = $2" > "$1/power.auto.tfvars"
  echo "==> terraform apply in ${1#"$ROOT"/} (lab_paused = $2)"
  terraform -chdir="$1" apply
}

case "${1:-}" in
  pause)
    apply "$ARC" true
    apply "$AWS" true
    echo "Paused. Still billing: Managed AD (~\$88/mo) and the stopped disks (~\$8/mo)."
    ;;
  resume)
    apply "$AWS" false
    apply "$ARC" false

    ip="$(terraform -chdir="$ARC" output -raw vm_public_ip)"
    echo "==> GCP VM public IP: $ip"
    if ! grep -qE "^$ip[[:space:]]+$VM_NAME\$" /etc/hosts; then
      echo "Updating /etc/hosts (sudo asks for your Mac password)"
      sudo sed -i '' "/[[:space:]]$VM_NAME\$/d" /etc/hosts
      echo "$ip  $VM_NAME" | sudo tee -a /etc/hosts >/dev/null
    fi

    # The RDP firewall allows one /32; a new home IP means RDP times out.
    mine="$(curl -fsS https://checkip.amazonaws.com || true)"
    allowed="$(grep -E '^rdp_source_cidr' "$ARC/terraform.tfvars" | cut -d'"' -f2)"
    if [[ -n "$mine" && "$mine/32" != "$allowed" ]]; then
      echo "WARNING: your IP is $mine but RDP allows $allowed."
      echo "         Set rdp_source_cidr = \"$mine/32\" in $ARC/terraform.tfvars and run terraform apply there."
    fi
    echo "Resumed. Arc reconnects and SSM shows Online a few minutes after boot."
    ;;
  status)
    gcloud compute instances list --filter="name=$VM_NAME" --format="table(name,status,networkInterfaces[0].accessConfigs[0].natIP)"
    aws ec2 describe-instances --region us-east-1 --filters "Name=tag:Name,Values=BALBANK-APP01" \
      --query 'Reservations[].Instances[].[Tags[?Key==`Name`]|[0].Value,State.Name]' --output text
    echo "VPC endpoints: $(aws ec2 describe-vpc-endpoints --region us-east-1 \
      --filters 'Name=tag:Name,Values=balerica-*-endpoint' --query 'length(VpcEndpoints)' --output text)"
    ;;
  *)
    echo "usage: $0 pause|resume|status" >&2
    exit 1
    ;;
esac
