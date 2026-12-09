# staging: die Umgebung aus Web-App-Auftrag 2, in Auftrag 324-2 übernommen. Hier wird ein Release geprüft
# und abgenommen. Die Ressourcen beschreibt das Modul, hier steht nur, was staging ausmacht.
# Der State liegt in diesem Ordner (terraform.tfstate). Aufruf im Hauptordner: tofu -chdir=infra/envs/staging plan

terraform {
  required_version = ">= 1.8"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

locals {
  environment = "staging"
}

# Die Zugangsdaten kommen aus ~/.aws/credentials (Learner Lab), nie aus dem Code
provider "aws" {
  region = "us-east-1" # das Learner Lab erlaubt nur us-east-1 und us-west-2

  default_tags {
    tags = {
      Project     = "tictactest"
      Environment = local.environment
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment   = local.environment
  instance_type = "t2.micro"

  # Die Namen aus Web-App-Auftrag 2 bleiben. Bucket-Namen lassen sich nicht ändern: Ein neuer Name hiesse
  # neue Buckets und eine neue Adresse des Frontends. Zu staging gehören sie über das Tag Environment.
  name_prefix = "tictactest"
}

output "frontend_url" { value = module.tictactest.frontend_url }
output "web_console_url" { value = module.tictactest.web_console_url }
output "version_url" { value = module.tictactest.version_url }
output "region" { value = module.tictactest.region }
output "instance_id" { value = module.tictactest.instance_id }
output "artifacts_bucket" { value = module.tictactest.artifacts_bucket }
output "frontend_bucket" { value = module.tictactest.frontend_bucket }
