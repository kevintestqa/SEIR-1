# Gate 01 — AWS Managed Microsoft AD (the bank's "legacy" domain).
# This is NOT the IAM Identity Center identity source; workforce identity comes from Entra (D5).
# Creation takes ~20–40 minutes.

resource "aws_directory_service_directory" "balerica" {
  name        = var.directory_name
  short_name  = var.directory_short_name
  password    = var.directory_admin_password
  type        = "MicrosoftAD"
  description = "SEIR Foundations - Balerica Bank Managed AD"
  edition     = "Standard"

  vpc_settings {
    vpc_id     = aws_vpc.balerica.id
    subnet_ids = [for s in aws_subnet.private : s.id]
  }

  lifecycle {
    # The password can't be read back; ignoring it stops an imported directory being replaced.
    ignore_changes = [password]
  }
}

# The directory creates its own "<id>_controllers" security group; tag it as Balerica (Gate 08).
resource "aws_ec2_tag" "directory_sg" {
  for_each = local.balerica_tags

  resource_id = aws_directory_service_directory.balerica.security_group_id
  key         = each.key
  value       = each.value
}
