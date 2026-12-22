# ADR 0005: Calidad de Codigo y Quality Gate con SonarQube Community Autohosteado

- **Estado:** Aceptado.
- **Contexto:** GitLab Community Edition (CE) no incluye análisis estático avanzado (SAST completo, detección de deuda técnica, duplicación y Quality Gates bloqueantes). SonarQube Community Edition es gratuito y autohosteable, pero carece de análisis multi-rama nativo y decoración automática de Merge Requests.

## Decision
Se integra SonarQube Community respaldado por PostgreSQL 16 dentro del manifiesto `docker-compose.gitlab.yml` (y soportando instancias externas dedicadas) junto al módulo `.gitlab/ci/sonarqube.yml`:
1. **Activación condicional por entorno:** El job solo se crea cuando existe `SONAR_HOST_URL` en las variables CI/CD de GitLab, permitiendo que proyectos sin SonarQube configurado sigan operando sin bloqueos.
2. **Política de disparo adaptada a Community Edition:**
   - **Merge Requests hacia la rama principal (`release/*`, `hotfix/*`):** Ejecución automática con espera activa del Quality Gate (`sonar.qualitygate.wait=true`). Bloquea el merge si no pasa (configurable en modo aviso con `SONAR_BLOQUEA="false"`).
   - **Rama `develop`:** Ejecución manual y no bloqueante para auditorías bajo demanda.
   - **Rama principal y tags:** No se ejecuta para evitar análisis redundantes tras el cierre del MR.
3. **Cobertura unificada:** El job `sonarqube:dotnet` genera cobertura OpenCover vía `coverlet.collector` e ingiere el reporte `lcov.info` producido por `test:web` cuando está disponible. Para proyectos sin backend .NET, `sonarqube:generico` ejecuta `sonarsource/sonar-scanner-cli`.

## Justificacion
1. **Prevención de colisiones en Community Edition:** Al limitar el análisis automático al embudo de `release/*` y `hotfix/*` con `resource_group: sonarqube`, se evita que múltiples ramas sobrescriban simultáneamente la línea base del mismo `projectKey`.
2. **Cero acoplamiento a infraestructura fija:** El mismo módulo `.gitlab/ci/sonarqube.yml` opera tanto contra el contenedor local (`http://sonarqube:9000` en `red_gitlab_dev`) como contra un servidor SonarQube dedicado en red interna.
3. **Aislamiento de persistencia:** SonarQube utiliza su propia instancia de PostgreSQL 16 (no soporta MySQL), completamente desacoplada de la base de datos de aplicación.
