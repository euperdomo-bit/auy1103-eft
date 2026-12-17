locals {
  # Valores elegidos según el ambiente (funciones lookup con valor por defecto)
  region          = lookup(var.regiones, var.ambiente, "us-east-1")
  tipo_instancia  = lookup(var.tipos_instancia, var.ambiente, "t2.micro")
  n_instancias    = lookup(var.cantidad_instancias, var.ambiente, 1)
  disco_gb        = lookup(var.tamano_disco_gb, var.ambiente, 8)
  cidr_vpc        = lookup(var.cidr_vpc, var.ambiente, "10.0.0.0/16")
  reglas_ingreso  = lookup(var.reglas_ingreso, var.ambiente, [])
  llave_ssh       = lookup(var.nombre_llave, var.ambiente, "")

  # Condicionales
  es_produccion   = contains(["staging", "prod"], var.ambiente)
  monitoreo_ec2   = var.ambiente == "prod" ? true : false

  # Dos subredes públicas calculadas a partir del CIDR de la VPC
  cidrs_subredes  = [cidrsubnet(local.cidr_vpc, 8, 1), cidrsubnet(local.cidr_vpc, 8, 2)]

  prefijo         = "${var.proyecto}-${var.ambiente}"

  tags_comunes = {
    Proyecto   = upper(var.proyecto)
    Ambiente   = var.ambiente
    Gestionado = "Terraform"
  }
}
