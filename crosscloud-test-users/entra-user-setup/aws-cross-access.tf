data "aws_ssoadmin_instances" "sso_admin" {}

data "aws_identitystore_group" "cross_cloud_store" {
  identity_store_id = tolist(data.aws_ssoadmin_instances.sso_admin.identity_store_ids)[0]
  alternate_identifier {
    unique_attribute {
      attribute_value = var.balerica_readonly_group_name
      attribute_path  = "DisplayName"
    }
  }
}

resource "aws_ssoadmin_permission_set" "cross_cloud_permission_set" {
  instance_arn = tolist(data.aws_ssoadmin_instances.sso_admin.arns)[0]
  name         = "CrossCloud-TestUser-ViewOnly"
  description  = "Permission set for Cross Cloud Login group"
}

resource "aws_ssoadmin_account_assignment" "cross_cloud_account_assignment" {
  instance_arn       = tolist(data.aws_ssoadmin_instances.sso_admin.arns)[0]
  permission_set_arn = aws_ssoadmin_permission_set.cross_cloud_permission_set.arn
  principal_id       = data.aws_identitystore_group.cross_cloud_store.id
  principal_type     = "GROUP"
  target_id          = data.aws_caller_identity.current.account_id
  target_type        = "AWS_ACCOUNT"
  depends_on         = [aws_ssoadmin_managed_policy_attachment.cross_cloud_managed_policy_attachment]
}

resource "aws_ssoadmin_managed_policy_attachment" "cross_cloud_managed_policy_attachment" {
  instance_arn       = tolist(data.aws_ssoadmin_instances.sso_admin.arns)[0]
  permission_set_arn = aws_ssoadmin_permission_set.cross_cloud_permission_set.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/job-function/ViewOnlyAccess"
}