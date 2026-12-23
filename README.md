# gitlab_devops_infra
Infraestructura DevOps autohosteada con GitLab CE, GitLab Runner, SonarQube Community, gobernanza GitFlow y pipelines CI/CD con despliegue idempotente.

---

## 1. Descripcion General

Este repositorio centraliza la infraestructura DevOps personal autohosteada basada en **GitLab Community Edition (CE)** y **SonarQube Community**, junto con pipelines CI/CD reutilizables, scripts de provisionamiento y plantillas base para proyectos (.NET API + Angular / SPA).

Proporciona mediante contenedores Docker y scripts POSIX funcionalidades que en GitLab estan restringidas a licencias comerciales (*Premium* y *Ultimate*):
- **Push Rules y Branch Protection avanzada:** Validacion estricta de nombres de ramas, mensajes de commit legibles y vinculacion obligatoria de issues en Merge Requests.
- **Deteccion de Secretos (Secret Detection):** Analisis continuo de historial con Gitleaks y exportacion de reportes de vulnerabilidad en formato SARIF.
- **Calidad de Codigo y Quality Gate:** Analisis estatico y cobertura (.NET OpenCover + TypeScript/JS LCOV) con SonarQube Community y bloqueo en Merge Requests hacia `main`.
- **Scoped Labels:** Taxonomia jerarquica de etiquetas (`type::*`, `priority::*`, `workflow::*`) creada via API mediante scripts idempotentes.
- **Despliegue Idempotente con Rollback:** Despliegue atomico sobre IIS o servidores web mediante SSH, proteccion con `app_offline.htm`, comprobacion de salud activa (`GET /health/live`) y restauracion automatica inmediata en caso de falla.

---

## 2. Estructura del Repositorio

```text
├── .gitlab/
│   ├── ci/
│   │   ├── gitflow.yml          # Reglas de validacion de flujo de ramas, commits e issues
│   │   ├── gitleaks.yml         # Escaneo estatico de secretos en el historial Git
│   │   └── sonarqube.yml        # Analisis de calidad y Quality Gate en SonarQube Community
│   ├── issue_templates/         # Plantillas estructuradas para Issues (Feature, Bug, Hotfix, etc.)
│   └── merge_request_templates/ # Plantillas estandarizadas para revision de codigo
├── deploy/
│   └── iis/
│       ├── desplegar.ps1        # Script de despliegue por SSH, robocopy, salud y rollback
│       └── preparar-sitio.ps1   # Script de provisionamiento de pools y aplicaciones IIS
├── scripts/
│   ├── seed-labels.sh           # Sincronizacion de etiquetas en GitLab via API REST
│   └── nuevo-proyecto.sh        # Inicializador automatico de nuevos repositorios
├── .env.gitlab.example          # Plantilla de variables para el stack GitLab + SonarQube
├── .gitlab-ci.yml               # Pipeline multietapa (validar -> test -> paquete -> desplegar)
├── .gitleaks.toml               # Reglas de exclusion y falsos positivos de secretos
├── docker-compose.gitlab.yml    # Manifiesto para GitLab CE, Runner, SonarQube y PostgreSQL 16
├── CONTRIBUTING.md              # Normativa tecnica de contribucion y convencion GitFlow
└── CHANGELOG.md                 # Historial formal de cambios bajo SemVer
```

---

## 3. Variables de Entorno Requeridas en GitLab CI/CD

Para activar los despliegues continuos hacia entornos de desarrollo, staging o produccion, configure en GitLab (**Settings -> CI/CD -> Variables**) las siguientes variables por entorno:

| Variable | Tipo | Descripcion |
|---|---|---|
| `DEPLOY_HOST` | Variable | Direccion IP o FQDN del servidor de destino. |
| `DEPLOY_USER` | Variable | Usuario del sistema con permisos SSH para desplegar (ej. `svc-deploy`). |
| `DEPLOY_SSH_KEY` | Archivo (File) | Clave privada SSH (formato OpenSSH Ed25519 o RSA) sin contraseña. |
| `DEPLOY_HOST_KEY` | Variable | (Opcional) Huella publica del servidor obtenida con `ssh-keyscan`. |
| `DEPLOY_PORT` | Variable | (Opcional) Puerto del servicio SSH (por defecto: `22`). |
| `TAG_TOKEN` | Variable (Masked) | Token de acceso personal o de proyecto con rol `Maintainer` y ambito `api` (para etiquetado automatico). |
| `SONAR_HOST_URL` | Variable | (Opcional) URL del servidor SonarQube (ej. `http://sonarqube:9000` en red Docker o IP interna). Al definirla se activa `.gitlab/ci/sonarqube.yml`. |
| `SONAR_TOKEN` | Variable (Masked) | Token de analisis de SonarQube (Global Analysis Token o Project Token). Requerido si `SONAR_HOST_URL` esta definida. |

---

## 4. Despliegue de la Infraestructura Autohosteada (GitLab CE + SonarQube)

El manifiesto `docker-compose.gitlab.yml` fija el nombre de proyecto `gitlab_devops_infra` para mantener contenedores y volumenes persistentes independientes del nombre de la carpeta local.

Para desplegar el stack completo en Docker (servidor Linux o entorno local):

1. Prepare el archivo de variables de entorno:
   ```bash
   cp .env.gitlab.example .env.gitlab
   ```
   Ajuste `SONAR_DB_PASSWORD` y, si corresponde, `GITLAB_EXTERNAL_URL`.
2. Asegure el parametro de kernel requerido por SonarQube (`vm.max_map_count`):
   * Linux: `sudo sysctl -w vm.max_map_count=524288`
   * Windows (Docker Desktop / WSL2): `wsl -d docker-desktop sysctl -w vm.max_map_count=524288`
3. Inicie GitLab CE, Runner, PostgreSQL 16 y SonarQube Community:
   ```bash
   docker compose --env-file .env.gitlab -f docker-compose.gitlab.yml up -d
   ```
   *(En equipos con <= 16 GB de RAM compartidos, puede iniciar solo los servicios necesarios: `up -d gitlab gitlab-runner` o `up -d sonarqube-db sonarqube`.)*
4. Acceda a los servicios:
   * **GitLab CE:** `http://localhost:8080` (usuario `root`; contraseña inicial con `docker exec -it <contenedor-gitlab> grep 'Password:' /etc/gitlab/initial_root_password`).
   * **SonarQube Community:** `http://localhost:9000` (credenciales iniciales `admin` / `admin`; cambiar en el primer ingreso).
5. Registre el Runner local conectado a la red Docker `red_gitlab_dev`:
   ```bash
   docker exec -it <contenedor-runner> gitlab-runner register \
     --non-interactive \
     --url "http://gitlab:8080" \
     --clone-url "http://gitlab:8080" \
     --registration-token "<TOKEN_DE_REGISTRO_O_RUNNER>" \
     --executor "docker" \
     --docker-image "mcr.microsoft.com/dotnet/sdk:8.0" \
     --docker-network-mode "red_gitlab_dev"
   ```
6. Conecte SonarQube con GitLab CI/CD:
   * En SonarQube (**My Account -> Security**), genere un **Global Analysis Token**.
   * En GitLab (**Settings -> CI/CD -> Variables**, a nivel de grupo o proyecto), configure:
     * `SONAR_HOST_URL` = `http://sonarqube:9000` (o la URL interna de su servidor SonarQube).
     * `SONAR_TOKEN` = `<token-generado>` (marcar como **Masked**).

---

## 5. Como Crear un Nuevo Proyecto con esta Plantilla

Para inicializar un repositorio nuevo en su cuenta de GitLab o GitHub:

1. Cree un repositorio vacio en su plataforma (sin marcar inicializar con README).
2. Ejecute el script de siembra:
   ```bash
   chmod +x scripts/nuevo-proyecto.sh
   ./scripts/nuevo-proyecto.sh git@gitlab.com:su-usuario/su-proyecto.git "Nombre del Proyecto"
   ```
3. Ejecute la siembra de etiquetas en el grupo:
   ```bash
   chmod +x scripts/seed-labels.sh
   export GITLAB_TOKEN="glpat-su-token-aqui"
   export GITLAB_GRUPO="su-usuario-o-grupo"
   ./scripts/seed-labels.sh
   ```
4. Configure las ramas protegidas (`main` y `develop`) y la directiva **Pipelines must succeed**.

