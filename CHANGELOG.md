# Changelog

Todos los cambios notables en este proyecto seran documentados en este archivo.
El formato se basa en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/)
y este proyecto adhiere a [Semantic Versioning](https://semver.org/lang/es/).

## [Unreleased]

### Cambiado
- Renombrado del repositorio a `gitlab_devops_infra` y consolidacion como repositorio de infraestructura DevOps autohosteada (GitLab CE, Runner, SonarQube Community y pipelines CI/CD).
- Fijado `name: gitlab_devops_infra` en `docker-compose.gitlab.yml` para desacoplar el nombrado de contenedores y volumenes persistentes del directorio local.

### Añadido
- Integración de SonarQube Community y PostgreSQL 16 en `docker-compose.gitlab.yml` con healthchecks, ulimits, límites de memoria y plantilla `.env.gitlab.example`.
- Módulo agnóstico `.gitlab/ci/sonarqube.yml` con soporte para `.NET` (`dotnet-sonarscanner` + OpenCover + LCOV) y proyectos genéricos (`sonar-scanner-cli`), Quality Gate bloqueante en MR hacia `main` y activación condicional por `SONAR_HOST_URL`.
- ADR 0005 (`docs/decisiones/0005-calidad-codigo-sonarqube-community.md`) y actualización de requisitos de kernel y dimensionamiento en `docs/infraestructura.md` y `README.md`.
- Exportación de reporte `lcov.info` en `web/karma.conf.js` para cobertura frontend en SonarQube.

### Corregido
- Comando de cobertura en `test:api` (`.gitlab-ci.yml`) migrado a `--collect:"XPlat Code Coverage"` para compatibilidad real con `coverlet.collector`.
- Alineación de `docker-compose.gitlab.yml` a `gitlab/gitlab-ce:19.2.1-ce.0`.

## [0.1.0] - 2026-11-12

### Añadido
- Estructura base de plantilla agnóstica para proyectos .NET y Angular / SPA.
- Pipeline multietapa de GitLab CI (`validar`, `test`, `paquete`, `desplegar`).
- Validaciones estáticas de GitFlow (`gitflow.yml`): ramas, issues obligatorios, metadatos y commits descriptivos.
- Detección de secretos con Gitleaks en formato SARIF (`gitleaks.yml`).
- Scripts de despliegue atómico con rollback defensivo y liveness probes para IIS (`desplegar.ps1`).
- Scripts de automatización para siembra de etiquetas y proyectos (`seed-labels.sh`, `nuevo-proyecto.sh`).
- Manifiesto Docker Compose para laboratorio local de GitLab CE y Runner.

