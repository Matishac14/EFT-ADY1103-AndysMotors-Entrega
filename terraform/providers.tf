# Credenciales: AWS_PROFILE / entorno. Sin keys en el codigo.
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.tags
  }
}
