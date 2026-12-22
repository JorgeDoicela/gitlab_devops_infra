# Arquitectura de Infraestructura y Despliegue Continuo (CI/CD)

Este documento detalla la topologia tecnica, la configuracion de servidores, los agentes de ejecucion (runners) y los flujos de entrega continua hacia entornos de desarrollo, staging y produccion.

---

## 1. Topologia de la Infraestructura

```
[ Desarrollador ]
       │ git push / glab mr
       ▼
[ Servidor GitLab ] (CE, EE o GitLab.com)
       │ Dispara Pipeline según .gitlab-ci.yml
       ▼
[ GitLab Runners (Agentes) ]
  ├── Runner CI (Ejecutor Docker):
  │     - Contenedor alpine: validaciones gitflow y gitleaks
  │     - Contenedor mcr.microsoft.com/dotnet/sdk:8.0: build, test, vulnerabilidades y dotnet-sonarscanner
  │     - Contenedor trion/ng-cli-karma: pruebas unitarias de SPA con Chrome headless (cobertura Cobertura + LCOV)
  │     - Contenedor node:20: auditoria npm y empaquetado de producción
  │     - Contenedor sonarsource/sonar-scanner-cli: análisis estático genérico (proyectos sin .NET)
  │           │
  │           ▼
  │     [ SonarQube Community + PostgreSQL 16 ] (Quality Gate bloqueante en MR hacia main)
  │
  └── Runner Deploy (Ejecutor Shell o Docker con SSH):
        - Empaqueta zips en release.zip (api + app)
        - Transporte SCP/SSH con llaves criptográficas Ed25519
        ▼
[ Servidor Web de Destino (IIS / Linux / Nginx) ]
  ├── Copia atomica de artefactos con robocopy o rsync
  ├── Modo mantenimiento preventivo (app_offline.htm)
  ├── Sondeo activo de salud HTTP (/health/live)
  └── Rollback defensivo inmediato si la salud no responde 200 OK
```

---

## 2. Agentes de Ejecucion (GitLab Runners)

### Estrategia de Runners Separados
Para un rendimiento optimo y seguridad operacional, la arquitectura recomienda dos perfiles de runner:

1. **Runner de Pruebas y Compilacion (Tag: `ci`):**
   - **Ejecutor:** Docker.
   - **Mision:** Ejecutar tareas de análisis estático, escaneo de secretos, compilación y tests automatizados en entornos efímeros y aislados.
   - **Recursos recomendados:** 4 a 6 vCPUs, 4 a 8 GB RAM, con Docker Desktop o Docker Engine.

2. **Runner de Despliegue (Tag: `deploy` o `iis`):**
   - **Ejecutor:** Docker con cliente OpenSSH o Shell en servidor dedicado.
   - **Mision:** Gestionar el empaquetado de artefactos, el transporte seguro vía SSH/SCP y la ejecución remota de scripts de actualización.
   - **Seguridad:** Este runner debe marcarse como **Protected Runner** en GitLab para que únicamente atienda pipelines ejecutados sobre ramas protegidas (`main`, `develop`) o etiquetas versionadas (`v*`).

---

## 3. Matriz de Variables de CI/CD (Settings -> CI/CD -> Variables)

Las variables deben configurarse con **ámbito de entorno (Environment Scope)** estricto para garantizar que los secretos de producción nunca sean accesibles desde pipelines de desarrollo:

| Variable | Tipo | Ámbito `desarrollo` | Ámbito `staging` | Ámbito `produccion` | Reglas de Seguridad |
|---|---|---|---|---|---|
| `DEPLOY_HOST` | Variable | IP/Host de Dev | IP/Host de Staging | IP/Host de Prod | Enmascarada |
| `DEPLOY_PORT` | Variable | 22 | 22 | 22 (o puerto seguro, ej. 2422) | Texto plano |
| `DEPLOY_USER` | Variable | Usuario de Dev | Usuario de Staging | `svc-deploy` | Enmascarada |
| `DEPLOY_SSH_KEY` | File | Clave privada SSH Dev | Clave privada SSH Staging | Clave privada SSH Prod | **Protegida** (Debe terminar con salto de línea) |
| `DEPLOY_HOST_KEY` | Variable | Clave pública del host | Clave pública del host | Clave pública del host | Known hosts del servidor |
| `TAG_TOKEN` | Variable | N/A | N/A | Token GitLab (Maintainer, api) | **Protegida y Enmascarada** |
| `SONAR_HOST_URL` | Variable | `*` (Grupo o Proyecto) | `*` | `*` | URL del servidor SonarQube (ej. `http://sonarqube:9000`) |
| `SONAR_TOKEN` | Variable | `*` (Grupo o Proyecto) | `*` | `*` | **Enmascarada** (Global Analysis Token o Project Token) |

---

## 3.1. Requisitos de Infraestructura para GitLab CE + SonarQube Autohosteado

### Dimensionamiento de Recursos
* **Entorno compartido / producción:** Se recomienda un servidor Linux dedicado con al menos **16 GB RAM dedicados** (ideal 24–32 GB) o **desacoplar GitLab CE y SonarQube en dos hosts independientes** (arquitectura recomendada para evitar contención entre Puma/Sidekiq y Elasticsearch).
* **Laboratorio local (equipos con 16 GB RAM compartidos con el SO):** Usar `docker-compose.gitlab.yml` con los límites de memoria definidos (`GITLAB_MEM_LIMIT=6g`, `SONAR_MEM_LIMIT=3g`, `SONAR_DB_MEM_LIMIT=512m`) o levantar los servicios por bloques (`gitlab gitlab-runner` / `sonarqube-db sonarqube`).

### Parámetros de Kernel Requeridos por SonarQube (Elasticsearch)
SonarQube requiere `vm.max_map_count >= 524288` y `fs.file-max >= 131072`:

* **En servidores Linux (persistente):**
  ```bash
  sudo tee /etc/sysctl.d/99-sonarqube.conf <<'EOF'
  vm.max_map_count=524288
  fs.file-max=131072
  EOF
  sudo sysctl --system
  ```
* **En Windows con Docker Desktop (WSL2):**
  ```powershell
  wsl -d docker-desktop sysctl -w vm.max_map_count=524288
  ```

---

## 4. Configuracion del Servidor Destino (Windows / IIS)

### A. Usuario de Servicio de Despliegue (`svc-deploy`)
- Usuario estándar de Windows sin membresía en el grupo Administradores.
- Acceso SSH exclusivo mediante clave pública en `C:\Users\svc-deploy\.ssh\authorized_keys`.
- Permisos NTFS: Permiso `Modificar` únicamente sobre las carpetas de las aplicaciones (`api<App>`, `app<App>`) y sus directorios de trabajo (`C:\despliegue`, `C:\respaldos-despliegue`).

### B. Arquitectura de Pools en IIS
- **ASP.NET Core In-Process Hosting:** Exige **un Application Pool independiente por cada API**. Compartir un mismo pool entre múltiples aplicaciones .NET Core provoca bloqueos o colisiones en el módulo `AspNetCoreModuleV2`.
- **Configuración del Pool:**
  - .NET CLR Version: `No Managed Code`.
  - Identity: `ApplicationPoolIdentity`.
  - Permisos NTFS: El pool requiere permisos de lectura (`RX`) sobre la carpeta de la API y permisos de escritura/modificación (`M`) sobre las subcarpetas `logs` y `Uploads`.

---

## 5. Protocolo de Despliegue Idempotente y Rollback

El script de despliegue (`deploy/iis/desplegar.ps1`) implementa una máquina de estados segura:

1. **Respaldo Preventivo:** Copia el estado actual de `api` y `app` en `C:\respaldos-despliegue\<App>-<entorno>\<fecha-hora>`.
2. **Puesta Fuera de Línea:** Escribe `app_offline.htm` en la API. IIS responde inmediatamente HTTP 503 a los clientes y descarga la DLL de memoria.
3. **Liberación de DLL:** El script monitorea activamente la apertura en modo exclusivo de la DLL hasta que IIS la libera (máximo 60 s).
4. **Copia Segura (robocopy):** Copia los nuevos binarios y la SPA. **Nunca sobrescribe** archivos de entorno (`appsettings*.json`), `web.config` preexistente, ni carpetas de almacenamiento (`Uploads/`, `logs/`).
5. **Comprobación de Salud (Liveness Probe):**
   - Sondea `http://servidor/api<App>/health/live` y la URL de la SPA (hasta 6 intentos, con 5 segundos de espera entre ellos).
   - Si la API y la SPA devuelven HTTP 200, el despliegue se considera exitoso y borra `app_offline.htm`.
6. **Mecanismo de Rollback Defensivo:**
   - Si la comprobación de salud falla o se produce cualquier excepción durante el proceso:
   - Se restaura de forma automática e inmediata la copia de respaldo generada en el paso 1.
   - El script termina con código de error `1`, dejando el pipeline en rojo y el servidor en su estado funcional previo sin intervención humana requerida.

