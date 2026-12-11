data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    # "2023.*" excluye la variante minimal (al2023-ami-minimal-*), que no trae amazon-ssm-agent.
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Learner Lab: perfil con SSM + CloudWatch Agent.
data "aws_iam_instance_profile" "lab" {
  name = "LabInstanceProfile"
}
