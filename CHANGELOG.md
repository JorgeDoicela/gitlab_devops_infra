# Changelog

Todos los cambios notables en este proyecto seran documentados en este archivo.
El formato se basa en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/)
y este proyecto adhiere a [Semantic Versioning](https://semver.org/lang/es/).

## [0.1.0] - 2026-11-12

### Añadido
- Estructura base de plantilla agnóstica para proyectos .NET y Angular / SPA.
- Pipeline multietapa de GitLab CI (`validar`, `test`, `paquete`, `desplegar`).
- Validaciones estáticas de GitFlow (`gitflow.yml`): ramas, issues obligatorios, metadatos y commits descriptivos.
- Detección de secretos con Gitleaks en formato SARIF (`gitleaks.yml`).
- Scripts de despliegue atómico con rollback defensivo y liveness probes para IIS (`desplegar.ps1`).
- Scripts de automatización para siembra de etiquetas y proyectos (`seed-labels.sh`, `nuevo-proyecto.sh`).
- Manifiesto Docker Compose para laboratorio local de GitLab CE y Runner.

