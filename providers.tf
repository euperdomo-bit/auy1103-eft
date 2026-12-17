terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# La región ya no está fija: sale del mapa var.regiones según el ambiente.
provider "aws" {
  region = local.region

  # Todas las etiquetas comunes se aplican automáticamente a cada recurso
  default_tags {
    tags = local.tags_comunes
  }
}
