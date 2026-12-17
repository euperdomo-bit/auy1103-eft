# Evaluación Final Transversal AUY1103 – Guía paso a paso

Proyecto Terraform con **4 ambientes (dev, qa, staging, prod)**, **tamaños de instancia**, **regiones** y **políticas de seguridad** parametrizadas, sobre AWS Academy Learner Lab.

```
auy1103-eft/
├── providers.tf    # Terraform + provider AWS (región según ambiente)
├── variables.tf    # Mapas por ambiente: regiones, tamaños, reglas de seguridad...
├── locals.tf       # lookup() y condicionales que eligen los valores del ambiente
├── main.tf         # VPC, subredes, IGW, rutas, Security Group, EC2, logs CloudWatch, S3
├── outputs.tf      # Datos para verificar el despliegue
└── envs/
    ├── dev.tfvars
    ├── qa.tfvars
    ├── staging.tfvars
    └── prod.tfvars
```

| Ambiente | Región     | Instancia  | N.º EC2 | Disco | Seguridad (entrada)                    | Retención logs |
|----------|------------|------------|---------|-------|----------------------------------------|----------------|
| dev      | us-east-1  | t2.micro   | 1       | 8 GB  | SSH y HTTP abiertos                    | 1 día          |
| qa       | us-east-1  | t2.micro   | 1       | 8 GB  | SSH solo desde la VPC, HTTP abierto    | 3 días         |
| staging  | us-west-2  | t2.small   | 1       | 10 GB | SSH interno, HTTP y HTTPS              | 7 días         |
| prod     | us-west-2  | t2.medium  | 2       | 20 GB | Sin SSH, solo HTTP y HTTPS             | 30 días        |

---

## ÍTEM I – Ejecución del Terraform

### 1. Iniciar la consola de AWS Academy

1. Entra a AWS Academy → tu curso → **Modules** → **Launch AWS Academy Learner Lab**.
2. Pulsa **Start Lab** y espera a que el círculo junto a "AWS" quede **verde**.
3. Pulsa **AWS Details** → **AWS CLI: Show** y copia el bloque completo (`aws_access_key_id`, `aws_secret_access_key` y `aws_session_token`).
4. Pégalo en tu equipo en el archivo de credenciales (reemplazando lo anterior):
   - Windows: `C:\Users\TU_USUARIO\.aws\credentials`
   - Linux/Mac: `~/.aws/credentials`
5. Comprueba la conexión:

```bash
aws sts get-caller-identity
```

Si responde con tu `Account` y un `Arn` que contiene `voclabs`, estás conectada.

> Las credenciales cambian **cada vez que reinicias el laboratorio** (duran unas 4 horas). Si ves `ExpiredToken`, repite los pasos 3 y 4.

### 2. Clonar el repositorio

```bash
git clone https://github.com/euperdomo-bit/NOMBRE-DE-TU-REPO.git
cd NOMBRE-DE-TU-REPO
git checkout -b eft        # rama nueva para no romper lo de la EP3
```

Si usas este proyecto como base, copia sus archivos dentro de tu repo (o compáralos con los tuyos y agrega lo que falte).

### 3. Configurar las variables

- Los valores de cada ambiente están en los **mapas** de `variables.tf` (`regiones`, `tipos_instancia`, `cantidad_instancias`, `reglas_ingreso`, etc.).
- Cada archivo `envs/<ambiente>.tfvars` indica qué ambiente se despliega (`ambiente = "dev"`).
- Para cambiar un valor solo en un ambiente puedes editar el mapa en `variables.tf` o sobrescribirlo en su `.tfvars`.

### 4. Ejecutar el script (primero en dev)

```bash
terraform init                       # descarga los providers
terraform fmt                        # ordena el formato
terraform validate                   # revisa la sintaxis
terraform workspace new dev          # un estado separado por ambiente
terraform plan  -var-file=envs/dev.tfvars
terraform apply -var-file=envs/dev.tfvars    # escribe "yes"
```

Al final verás los **outputs** (IP pública, URL, grupo de logs, reglas de seguridad).

### 5. Incorporar nuevos objetos

Se agregan dos objetos nuevos por ambiente:

1. **Grupo de logs de CloudWatch** (`aws_cloudwatch_log_group.app`), con la retención parametrizada en `var.retencion_logs_dias`.
2. **Bucket S3** con bloqueo de acceso público, cifrado AES256 y versionado solo en staging y prod.

> **Restricción del Learner Lab:** su política (SCP) niega `s3:GetBucketObjectLockConfiguration`, una lectura que el recurso `aws_s3_bucket` hace siempre, y el `apply` falla con `AccessDenied`. Por eso el bucket se crea y se elimina con la AWS CLI desde `terraform_data` (provisioners `local-exec`), y su configuración (acceso público, cifrado, versionado) se mantiene como recursos normales de Terraform. Requiere tener la AWS CLI instalada.

```bash
terraform init                               # random y terraform_data no requieren provider nuevo
terraform plan  -var-file=envs/dev.tfvars    # deben aparecer solo los recursos nuevos con "+ create"
terraform apply -var-file=envs/dev.tfvars
```

Toma captura del `plan`: muestra que Terraform agrega solo lo nuevo sin recrear lo que ya existía.

### 6. Verificar los recursos desplegados

Desde la terminal:

```bash
terraform output
terraform state list
aws ec2 describe-instances --region us-east-1 \
  --filters "Name=tag:Ambiente,Values=dev" \
  --query "Reservations[].Instances[].[InstanceId,InstanceType,State.Name,PublicIpAddress]" --output table
aws logs describe-log-groups --log-group-name-prefix /auy1103 --region us-east-1
aws s3 ls | findstr auy1103
```

Desde la consola web (botón **AWS** del Learner Lab), **revisa que la región arriba a la derecha sea la del ambiente**:
- **VPC** → `auy1103-dev-vpc`, sus 2 subredes, IGW y tabla de rutas.
- **EC2** → instancia `auy1103-dev-web-1` en estado *running*; pestaña **Security** con sus reglas.
- **CloudWatch → Log groups** → `/auy1103/dev/app` con retención de 1 día.
- **S3** → bucket `auy1103-dev-datos-xxxxxx` (pestaña *Permissions*: acceso público bloqueado).
- Abre en el navegador la URL de `urls_web` (espera 1–2 minutos tras crear la instancia): debe mostrar `DEV - instancia 1 - t2.micro`.

---

## ÍTEM II – Modificación del script

### Qué se optimizó y dónde mostrarlo

| Requisito | Dónde está | Qué explicar |
|-----------|-----------|--------------|
| Tamaños de instancia parametrizados | `variables.tf` → `tipos_instancia`, `cantidad_instancias`, `tamano_disco_gb`; `locals.tf` → `lookup(...)` | Ya no hay `instance_type` fijo: cada ambiente toma su tamaño del mapa. |
| 4 ambientes | `variable "ambiente"` con `validation` + `envs/*.tfvars` + workspaces | Solo se aceptan dev, qa, staging y prod; cada uno con su propio estado. |
| Regiones parametrizadas | `variables.tf` → `regiones`; `providers.tf` → `region = local.region` | La región cambia por ambiente; la validación limita a las permitidas por Learner Lab. |
| Políticas de seguridad parametrizadas | `variables.tf` → `reglas_ingreso`; `main.tf` → bloque `dynamic "ingress"` | Cada ambiente tiene reglas distintas: prod sin SSH, dev abierto, etc. |
| Condicionales y funciones | `locals.tf` | `lookup`, `contains`, `cidrsubnet`, `upper`, operador `? :` (monitoreo detallado, llave SSH). |

### Volver a ejecutar en los 4 ambientes

```bash
terraform init
terraform validate

terraform workspace new qa      ; terraform apply -var-file=envs/qa.tfvars
terraform workspace new staging ; terraform apply -var-file=envs/staging.tfvars
terraform workspace new prod    ; terraform apply -var-file=envs/prod.tfvars
```

(Si el workspace ya existe, usa `terraform workspace select <ambiente>`.)

> **Importante:** antes de cada `apply`, comprueba con `terraform workspace show` que estás en el ambiente correcto y que el `-var-file` corresponde al mismo ambiente.

### Verificar el resultado

```bash
terraform workspace list
for amb in dev qa staging prod; do
  terraform workspace select $amb
  echo "== $amb =="; terraform output region; terraform output tipo_instancia; terraform output reglas_seguridad
done
```

Qué deberías comprobar (y capturar):
- dev y qa en **us-east-1**; staging y prod en **us-west-2** (cambia la región en la consola para verlos).
- Tipos distintos: t2.micro / t2.micro / t2.small / t2.medium; prod con **2 instancias**.
- Security Group de **prod sin puerto 22**; el de dev con 22 abierto.
- Grupos de logs con retención 1 / 3 / 7 / 30 días según el ambiente.
- Buckets de staging y prod con **Bucket Versioning: Enabled**; dev y qa en *Suspended*.

Prueba de la validación (buena evidencia):

```bash
terraform plan -var="ambiente=test"
# Error: El ambiente debe ser uno de: dev, qa, staging, prod.
```

### Subir los cambios

```bash
git add .
git commit -m "EFT: 4 ambientes, tamaños, regiones y seguridad parametrizados"
git push -u origin eft
```

No subas `.terraform/`, `*.tfstate` ni credenciales. Agrega un `.gitignore` con:

```
.terraform/
*.tfstate
*.tfstate.*
.terraform.lock.hcl
```

### Limpiar al terminar (cuida el presupuesto del laboratorio)

```bash
for amb in prod staging qa dev; do
  terraform workspace select $amb
  terraform destroy -var-file=envs/$amb.tfvars -auto-approve
done
```


---

## Errores frecuentes

| Error | Causa | Solución |
|-------|-------|----------|
| `ExpiredToken` / `InvalidClientTokenId` | Credenciales vencidas | Copia de nuevo AWS Details → AWS CLI al archivo `credentials`. |
| `UnauthorizedOperation` al crear EC2 | Tipo de instancia o región no permitidos en Learner Lab | Usa t2/t3 hasta *large*, solo us-east-1 / us-west-2. |
| `InvalidKeyPair.NotFound` | La llave no existe en esa región | Deja `nombre_llave` vacío para ese ambiente. |
| `Inconsistent dependency lock file` | Provider nuevo agregado | `terraform init -upgrade`. |
| `AccessDenied ... s3:GetBucketObjectLockConfiguration` | El Learner Lab bloquea una lectura que hace `aws_s3_bucket` | Crear el bucket con la AWS CLI desde `terraform_data` (así está en `main.tf`). |
| `'aws' no se reconoce...` en un `local-exec` | Falta la AWS CLI | Instalar la AWS CLI y volver a ejecutar. |
| Plan quiere destruir todo otro ambiente | Workspace equivocado | `terraform workspace show` y cambia con `select`. |
