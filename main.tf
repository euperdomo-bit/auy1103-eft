############################################
# Datos
############################################
data "aws_availability_zones" "disponibles" {
  state = "available"
}

# AMI de Amazon Linux 2023 más reciente en la región del ambiente
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

############################################
# Red: VPC, subredes, IGW, tabla de rutas
############################################
resource "aws_vpc" "principal" {
  cidr_block           = local.cidr_vpc
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = { Name = "${local.prefijo}-vpc" }
}

resource "aws_subnet" "publica" {
  count                   = length(local.cidrs_subredes)
  vpc_id                  = aws_vpc.principal.id
  cidr_block              = local.cidrs_subredes[count.index]
  availability_zone       = data.aws_availability_zones.disponibles.names[count.index]
  map_public_ip_on_launch = true

  tags = { Name = "${local.prefijo}-subred-publica-${count.index + 1}" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.principal.id
  tags   = { Name = "${local.prefijo}-igw" }
}

resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.principal.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = { Name = "${local.prefijo}-rt-publica" }
}

resource "aws_route_table_association" "publica" {
  count          = length(aws_subnet.publica)
  subnet_id      = aws_subnet.publica[count.index].id
  route_table_id = aws_route_table.publica.id
}

############################################
# Seguridad: Security Group con reglas por ambiente
############################################
resource "aws_security_group" "web" {
  name        = "${local.prefijo}-sg-web"
  description = "Politica de seguridad del ambiente ${var.ambiente}"
  vpc_id      = aws_vpc.principal.id

  # Una regla de entrada por cada elemento de var.reglas_ingreso[ambiente]
  dynamic "ingress" {
    for_each = local.reglas_ingreso
    content {
      description = ingress.value.descripcion
      from_port   = ingress.value.puerto
      to_port     = ingress.value.puerto
      protocol    = ingress.value.protocolo
      cidr_blocks = ingress.value.cidrs
    }
  }

  egress {
    description = "Salida a Internet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.prefijo}-sg-web" }
}

############################################
# Cómputo: instancias EC2
############################################
resource "aws_instance" "web" {
  count                  = local.n_instancias
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = local.tipo_instancia
  subnet_id              = aws_subnet.publica[count.index % length(aws_subnet.publica)].id
  vpc_security_group_ids = [aws_security_group.web.id]
  key_name               = local.llave_ssh != "" ? local.llave_ssh : null
  monitoring             = local.monitoreo_ec2

  root_block_device {
    volume_size = local.disco_gb
    volume_type = "gp3"
    encrypted   = true
  }

  # Servidor web simple para comprobar el despliegue en el navegador
  user_data = <<-EOF
    #!/bin/bash
    dnf install -y httpd
    echo "<h1>${upper(var.ambiente)} - instancia ${count.index + 1} - ${local.tipo_instancia}</h1>" > /var/www/html/index.html
    systemctl enable --now httpd
  EOF

  tags = { Name = "${local.prefijo}-web-${count.index + 1}" }
}

############################################
# Nuevos objetos: grupo de logs de CloudWatch por ambiente
# (retención parametrizada: más días en los ambientes productivos)
############################################
resource "aws_cloudwatch_log_group" "app" {
  name              = "/${var.proyecto}/${var.ambiente}/app"
  retention_in_days = lookup(var.retencion_logs_dias, var.ambiente, 1)

  tags = { Name = "${local.prefijo}-logs" }
}

############################################
# Nuevos objetos: bucket S3 por ambiente
#
# El Learner Lab bloquea (SCP) s3:GetBucketObjectLockConfiguration, una
# lectura que el recurso aws_s3_bucket hace siempre. Por eso el bucket
# se crea y elimina con la AWS CLI desde terraform_data, y su
# configuración (acceso público, cifrado, versionado) sigue en Terraform.
############################################
resource "random_id" "sufijo_bucket" {
  byte_length = 3
}

resource "terraform_data" "bucket_datos" {
  input = {
    nombre = "${local.prefijo}-datos-${random_id.sufijo_bucket.hex}"
    region = local.region
  }

  # Si cambia el nombre o la región, el bucket se vuelve a crear
  triggers_replace = [local.prefijo, local.region, random_id.sufijo_bucket.hex]

  provisioner "local-exec" {
    command = "aws s3 mb s3://${self.input.nombre} --region ${self.input.region}"
  }

  provisioner "local-exec" {
    when    = destroy
    command = "aws s3 rb s3://${self.output.nombre} --force --region ${self.output.region}"
  }
}

# Bloqueo de acceso público en todos los ambientes
resource "aws_s3_bucket_public_access_block" "datos" {
  bucket                  = terraform_data.bucket_datos.output.nombre
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Cifrado del lado del servidor
resource "aws_s3_bucket_server_side_encryption_configuration" "datos" {
  bucket = terraform_data.bucket_datos.output.nombre

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Versionado solo en staging y prod (condicional)
resource "aws_s3_bucket_versioning" "datos" {
  bucket = terraform_data.bucket_datos.output.nombre

  versioning_configuration {
    status = local.es_produccion ? "Enabled" : "Suspended"
  }
}
