# Use the network that every AWS account comes with
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

data "aws_ssm_parameter" "amazon_linux" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_security_group" "app" {
  name        = var.project
  description = "Web access from one IP address only. No SSH."
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  #checkov:skip=CKV_AWS_260:Limited to one /32 address by the validation in variables.tf
  security_group_id = aws_security_group.app.id
  description       = "HTTP from my IP"
  cidr_ipv4         = var.my_ip_cidr
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.app.id
  description       = "HTTPS out, for AWS services and updates"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_instance" "app" {
  #checkov:skip=CKV_AWS_88:Needs a public IP because this small setup has no load balancer
  #checkov:skip=CKV_AWS_126:Detailed monitoring costs extra
  #checkov:skip=CKV_AWS_135:t3 instances are EBS-optimised by default
  ami                         = data.aws_ssm_parameter.amazon_linux.insecure_value
  instance_type               = "t3.micro"
  subnet_id                   = sort(data.aws_subnets.default.ids)[0]
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.server.name

  user_data = templatefile("${path.module}/scripts/setup.sh.tftpl", {
    region = var.region
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required" # IMDSv2: blocks a common credential theft trick
    http_put_response_hop_limit = 1          # containers can't reach the server's credentials
  }

  root_block_device {
    encrypted   = false
    volume_type = "gp3"
  }

  lifecycle {
    ignore_changes = [ami] # don't rebuild the server whenever AWS releases a new image
  }

  tags = { Name = var.project }

  depends_on = [aws_iam_role_policy.server, aws_iam_role_policy_attachment.session_manager]
}

# The only command the pipeline is allowed to run on the server
resource "aws_ssm_document" "deploy" {
  name          = "${var.project}-deploy"
  document_type = "Command"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Deploy one image, roll back if it is unhealthy"
    parameters = {
      imageTag = {
        type           = "String"
        description    = "Full Git commit SHA"
        allowedPattern = "^[a-f0-9]{40}$"
      }
    }
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "deploy"
      inputs = {
        timeoutSeconds = "240"
        runCommand = [templatefile("${path.module}/scripts/deploy.sh.tftpl", {
          region     = var.region
          repository = aws_ecr_repository.app.repository_url
          log_group  = aws_cloudwatch_log_group.app.name
        })]
      }
    }]
  })
}
