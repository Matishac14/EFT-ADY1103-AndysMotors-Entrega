# ---------------------------------------------------------------------------
# Security Groups: app (sitio + scrape) y mon (Grafana/Prometheus).
# SSM Session Manager no requiere reglas de entrada (solo egress HTTPS).
# ---------------------------------------------------------------------------

resource "aws_security_group" "app" {
  name        = "eft-andysmotors-app-sg"
  description = "EFT app: sitio publico; metricas solo desde mon + admin_cidr"
  vpc_id      = data.aws_vpc.default.id

  # Sitio Andys Motors
  ingress {
    description = "HTTP publico"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH admin"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  # Metricas / portales: admin y scrape desde mon
  ingress {
    description = "Plataformas /metrics (admin)"
    from_port   = 8081
    to_port     = 8086
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "HAProxy metrics (admin)"
    from_port   = 8404
    to_port     = 8404
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "node_exporter (admin)"
    from_port   = 9100
    to_port     = 9100
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description     = "Scrape Prometheus to plataformas"
    from_port       = 8081
    to_port         = 8086
    protocol        = "tcp"
    security_groups = [aws_security_group.mon.id]
  }

  ingress {
    description     = "Scrape Prometheus to HAProxy"
    from_port       = 8404
    to_port         = 8404
    protocol        = "tcp"
    security_groups = [aws_security_group.mon.id]
  }

  ingress {
    description     = "Scrape Prometheus to node_exporter"
    from_port       = 9100
    to_port         = 9100
    protocol        = "tcp"
    security_groups = [aws_security_group.mon.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "eft-andysmotors-app-sg" }
}

resource "aws_security_group" "mon" {
  name        = "eft-andysmotors-mon-sg"
  description = "EFT mon: Grafana y Prometheus solo desde admin_cidr"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH admin"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "Grafana"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "Prometheus"
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "eft-andysmotors-mon-sg" }
}
