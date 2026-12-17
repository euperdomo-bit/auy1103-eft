############################################
# Ambiente de despliegue (4 ambientes)
############################################
variable "ambiente" {
  description = "Ambiente de despliegue: dev, qa, staging o prod"
  type        = string

  validation {
    condition     = contains(["dev", "qa", "staging", "prod"], var.ambiente)
    error_message = "El ambiente debe ser uno de: dev, qa, staging, prod."
  }
}

variable "proyecto" {
  description = "Nombre corto del proyecto (se usa en nombres y etiquetas)"
  type        = string
  default     = "auy1103"
}

############################################
# Regiones parametrizadas por ambiente
# (AWS Academy Learner Lab solo permite us-east-1 y us-west-2)
############################################
variable "regiones" {
  description = "Región de AWS para cada ambiente"
  type        = map(string)
  default = {
    dev     = "us-east-1"
    qa      = "us-east-1"
    staging = "us-west-2"
    prod    = "us-west-2"
  }

  validation {
    condition     = alltrue([for r in values(var.regiones) : contains(["us-east-1", "us-west-2"], r)])
    error_message = "En AWS Academy solo se permiten las regiones us-east-1 y us-west-2."
  }
}

############################################
# Tamaños de instancia parametrizados por ambiente
############################################
variable "tipos_instancia" {
  description = "Tipo (tamaño) de instancia EC2 para cada ambiente"
  type        = map(string)
  default = {
    dev     = "t2.micro"
    qa      = "t2.micro"
    staging = "t2.small"
    prod    = "t2.medium"
  }
}

variable "cantidad_instancias" {
  description = "Número de instancias EC2 por ambiente"
  type        = map(number)
  default = {
    dev     = 1
    qa      = 1
    staging = 1
    prod    = 2
  }
}

variable "tamano_disco_gb" {
  description = "Tamaño del disco raíz (GB) por ambiente"
  type        = map(number)
  default = {
    dev     = 8
    qa      = 8
    staging = 10
    prod    = 20
  }
}

############################################
# Red
############################################
variable "cidr_vpc" {
  description = "Bloque CIDR de la VPC por ambiente"
  type        = map(string)
  default = {
    dev     = "10.10.0.0/16"
    qa      = "10.20.0.0/16"
    staging = "10.30.0.0/16"
    prod    = "10.40.0.0/16"
  }
}

############################################
# Políticas de seguridad parametrizadas por ambiente
# (reglas de entrada del Security Group)
############################################
variable "reglas_ingreso" {
  description = "Reglas de entrada del Security Group para cada ambiente"
  type = map(list(object({
    descripcion = string
    puerto      = number
    protocolo   = string
    cidrs       = list(string)
  })))

  default = {
    # dev: abierto para facilitar pruebas
    dev = [
      { descripcion = "SSH", puerto = 22, protocolo = "tcp", cidrs = ["0.0.0.0/0"] },
      { descripcion = "HTTP", puerto = 80, protocolo = "tcp", cidrs = ["0.0.0.0/0"] },
    ]
    # qa: SSH solo desde la propia VPC
    qa = [
      { descripcion = "SSH interno", puerto = 22, protocolo = "tcp", cidrs = ["10.20.0.0/16"] },
      { descripcion = "HTTP", puerto = 80, protocolo = "tcp", cidrs = ["0.0.0.0/0"] },
    ]
    # staging: igual que prod pero con SSH interno
    staging = [
      { descripcion = "SSH interno", puerto = 22, protocolo = "tcp", cidrs = ["10.30.0.0/16"] },
      { descripcion = "HTTP", puerto = 80, protocolo = "tcp", cidrs = ["0.0.0.0/0"] },
      { descripcion = "HTTPS", puerto = 443, protocolo = "tcp", cidrs = ["0.0.0.0/0"] },
    ]
    # prod: sin SSH, solo web
    prod = [
      { descripcion = "HTTP", puerto = 80, protocolo = "tcp", cidrs = ["0.0.0.0/0"] },
      { descripcion = "HTTPS", puerto = 443, protocolo = "tcp", cidrs = ["0.0.0.0/0"] },
    ]
  }
}

############################################
# Otros
############################################
variable "nombre_llave" {
  description = "Key pair SSH por ambiente ('vockey' existe en us-east-1 del Learner Lab; vacío = sin llave)"
  type        = map(string)
  default = {
    dev     = "vockey"
    qa      = "vockey"
    staging = ""
    prod    = ""
  }
}

############################################
# Retencion de logs de CloudWatch por ambiente
############################################
variable "retencion_logs_dias" {
  description = "Dias que se conservan los logs de CloudWatch por ambiente"
  type        = map(number)
  default = {
    dev     = 1
    qa      = 3
    staging = 7
    prod    = 30
  }
}
