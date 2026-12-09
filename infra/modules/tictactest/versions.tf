# Alle Ressourcen einer Umgebung, nur einmal beschrieben. Welche Umgebung es ist, bestimmen die Ordner unter
# infra/envs/: Dort stehen der Provider, die Werte der Umgebung und ihr State.

terraform {
  required_version = ">= 1.8"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Region und Konto kommen vom Provider der Umgebung
data "aws_region" "current" {}

data "aws_caller_identity" "current" {}
