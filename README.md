# DevOps Starter Kit & CI/CD Blueprint
Monorepo (.NET API + Angular / SPA) con Pipeline Automatizado, Gobernanza GitFlow y Despliegue Idempotente.

---

## 1. Descripcion General

Este proyecto constituye un **blueprint de ingenieria DevOps de nivel de produccion**, diseñado para operar de forma autonoma tanto en instancias de **GitLab Community Edition (CE)** autohospedadas como en **GitLab.com (SaaS)**.

Emula mediante contenedores Docker y scripts POSIX funcionalidades que en GitLab estan restringidas a licencias comerciales (*Premium* y *Ultimate*):
- **Push Rules y Branch Protection avanzada:** Validacion estricta de nombres de ramas, mensajes de commit legibles y vinculacion obligatoria de issues en Merge Requests.
- **Deteccion de Secretos (Secret Detection):** Analisis continuo de historial con Gitleaks y exportacion de reportes de vulnerabilidad en formato SARIF.
- **Scoped Labels:** Taxonomia jerarquica de etiquetas (`type::*`, `priority::*`, `workflow::*`) creada via API mediante scripts idempotentes.
- **Despliegue Idempotente con Rollback:** Despliegue atómico sobre IIS o servidores web mediante SSH, proteccion con `app_offline.htm`, comprobacion de salud activa (`GET /health/live`) y restauracion automatica inmediata en caso de falla.

---

## 2. Estructura del Repositorio

```text
├── .gitlab/
│   ├── ci/
│   │   ├── gitflow.yml          # Reglas de validacion de flujo de ramas, commits e issues
│   │   └── gitleaks.yml         # Escaneo estatico de secretos en el historial Git
│   ├── issue_templates/         # Plantillas estructuradas para Issues (Feature, Bug, Hotfix, etc.)
│   └── merge_request_templates/ # Plantillas estandarizadas para revision de codigo
├── deploy/
│   └── iis/
│       ├── desplegar.ps1        # Script de despliegue por SSH, robocopy, salud y rollback
│       └── preparar-sitio.ps1   # Script de provisionamiento de pools y aplicaciones IIS
├── scripts/
│   ├── seed-labels.sh           # Sincronizacion de etiquetas en GitLab via API REST
│   └── nuevo-proyecto.sh        # Inicializador automatico de nuevos repositorios
├── .gitlab-ci.yml               # Pipeline multietapa (validar -> test -> paquete -> desplegar)
├── .gitleaks.toml               # Reglas de exclusion y falsos positivos de secretos
├── docker-compose.gitlab.yml     # Manifiesto para correr GitLab CE y Runner en Docker local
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

---

## 4. Como Poner en Marcha un Laboratorio Local

Si desea experimentar con esta infraestructura en su maquina local sin costos en la nube:

1. Inicie la instancia de GitLab CE y el Runner con Docker Compose:
   ```bash
   docker compose -f docker-compose.gitlab.yml up -d
   ```
2. Abra su navegador en `http://localhost:8080`.
3. Obtenga la contraseña inicial del usuario `root`:
   ```bash
   docker exec -it devops-clean-template-gitlab-1 grep 'Password:' /etc/gitlab/initial_root_password
   ```
4. Registre el Runner local (conectado a la red Docker de GitLab):
   ```bash
   docker exec -it devops-clean-template-gitlab-runner-1 gitlab-runner register \
     --non-interactive \
     --url "http://gitlab:8080" \
     --clone-url "http://gitlab:8080" \
     --registration-token "<TOKEN_DE_REGISTRO_O_RUNNER>" \
     --executor "docker" \
     --docker-image "mcr.microsoft.com/dotnet/sdk:8.0" \
     --docker-network-mode "red_gitlab_dev"
   ```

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

