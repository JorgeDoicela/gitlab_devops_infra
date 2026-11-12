# ADR 0003: Rollback Defensivo Automatico mediante Liveness Probes HTTP

- **Estado:** Aceptado.
- **Contexto:** En despliegues continuos desatendidos, una falla de inicialización en la API (ej. error en `Program.cs`, falta de una DLL dependiente o variable de configuración malformada) puede dejar el servicio fuera de línea sin que el pipeline se percate.

## Decision
Se exige que cada API implemente un endpoint liveness ligero (`GET /health/live`) anónimo, el cual es sondeado activamente por el script de despliegue antes de declarar el éxito.

## Justificacion
1. **Deteccion Inmediata:** Si tras 6 intentos (30 segundos) el endpoint no responde HTTP 200, el script aborta la operación y ejecuta un rollback atómico restaurando el snapshot previo.
2. **Cero Downtime Irrecuperable:** El servidor vuelve a su versión anterior estable de forma automática y el pipeline termina con código de salida `1` para alertar al equipo.

