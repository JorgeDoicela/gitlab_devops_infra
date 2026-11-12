# ADR 0004: Separacion de Esquemas y Entornos Compartidos en IIS

- **Estado:** Aceptado.
- **Contexto:** En servidores departamentales de desarrollo y staging, los costos y recursos no justifican aprovisionar un servidor dedicado por cada microservicio o aplicación web.

## Decision
1. **Entornos Compartidos en IIS:** Las aplicaciones se agregan como directorios virtuales y aplicaciones IIS (`/app<App>`, `/api<App>`) dentro de un mismo sitio por entorno (puerto 8080 para desarrollo, 8081 para staging).
2. **Esquema Inmutable desde el Pipeline:** El pipeline de CI/CD **nunca ejecuta migraciones automáticas sobre bases de datos**. Los cambios de esquema se gestionan mediante scripts SQL versionados y auditados manualmente por el equipo de infraestructura para prevenir corrupción o pérdida de datos.

