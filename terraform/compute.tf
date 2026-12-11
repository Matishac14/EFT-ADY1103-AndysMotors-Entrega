# ---------------------------------------------------------------------------
# 2 EC2: infra base solamente.
# - app: Docker + demo del caso (sin CloudWatch Agent ni exporters)
# - mon: Docker (sin Prometheus/Grafana/dashboards)
# Configuracion de agentes y dashboards: manual con archivos de observabilidad/
# ---------------------------------------------------------------------------

locals {
  subnet_id = sort(data.aws_subnets.default.ids)[0]
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type_app
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = data.aws_iam_instance_profile.lab.name
  key_name                    = var.key_name
  associate_public_ip_address = true

  user_data = templatefile("${path.module}/templates/user_data_app.sh.tftpl", {
    demo_repo_url = var.demo_repo_url
    db_password   = var.db_password
    admin_token   = var.admin_token
  })
  user_data_replace_on_change = true

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name       = "app"
    Rol        = "app"
    Plataforma = "transversal"
  }
}

resource "aws_instance" "mon" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type_mon
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.mon.id]
  iam_instance_profile        = data.aws_iam_instance_profile.lab.name
  key_name                    = var.key_name
  associate_public_ip_address = true

  user_data                   = templatefile("${path.module}/templates/user_data_mon.sh.tftpl", {})
  user_data_replace_on_change = true

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name       = "monitoreo"
    Rol        = "monitoreo"
    Plataforma = "transversal"
  }
}
