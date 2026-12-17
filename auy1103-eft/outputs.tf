output "ambiente" {
  value = var.ambiente
}

output "region" {
  value = local.region
}

output "tipo_instancia" {
  value = local.tipo_instancia
}

output "vpc_id" {
  value = aws_vpc.principal.id
}

output "ids_instancias" {
  value = aws_instance.web[*].id
}

output "ips_publicas" {
  value = aws_instance.web[*].public_ip
}

output "urls_web" {
  value = [for ip in aws_instance.web[*].public_ip : "http://${ip}"]
}

output "reglas_seguridad" {
  value = [for r in local.reglas_ingreso : "${r.descripcion}: ${r.puerto}/${r.protocolo} desde ${join(", ", r.cidrs)}"]
}

output "bucket_s3" {
  value = aws_s3_bucket.datos.bucket
}
