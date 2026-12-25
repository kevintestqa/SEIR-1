# Gate 01/02 — dedicated private VPC. No IGW, no NAT (decisions D1–D3).

resource "aws_vpc" "balerica" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "balerica-vpc" }
}

resource "aws_subnet" "private" {
  for_each = var.private_subnets

  vpc_id            = aws_vpc.balerica.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az

  tags = { Name = "balerica-private-${each.key}" }
}

# Local route only — nothing leaves the VPC except through interface endpoints.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.balerica.id
  tags   = { Name = "balerica-private-rt" }
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

resource "aws_security_group" "endpoints" {
  name        = "balerica-endpoints-sg"
  description = "HTTPS from Balerica VPC to SSM and DS interface endpoints"
  vpc_id      = aws_vpc.balerica.id

  ingress {
    description = "Balerica VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "balerica-endpoints-sg" }
}

# BALBANK-APP01: no inbound at all. Access is SSM / Fleet Manager only.
resource "aws_security_group" "app" {
  name        = "balerica-app-sg"
  description = "BALBANK-APP01 - no inbound; managed via Systems Manager"
  vpc_id      = aws_vpc.balerica.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "balerica-app-sg" }
}

# ssm/ssmmessages/ec2messages = Session Manager + Fleet Manager RDP.
# ds = lets the SSM domain-join document call Directory Service privately.
# Removed while lab_paused (~$29/mo); recreated before APP01 starts on resume.
resource "aws_vpc_endpoint" "interface" {
  for_each = var.lab_paused ? toset([]) : toset(["ssm", "ssmmessages", "ec2messages", "ds"])

  vpc_id              = aws_vpc.balerica.id
  service_name        = "com.amazonaws.${var.aws_region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true
  subnet_ids          = [aws_subnet.private["a"].id]
  security_group_ids  = [aws_security_group.endpoints.id]

  tags = { Name = "balerica-${each.key}-endpoint" }
}
