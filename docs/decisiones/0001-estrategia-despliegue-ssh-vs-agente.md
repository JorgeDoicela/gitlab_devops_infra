# ADR 0001: Despliegue por SSH desde Runners Linux hacia Servidores Windows

- **Estado:** Aceptado.
- **Contexto:** Para actualizar aplicaciones .NET y Angular en servidores IIS, existen dos alternativas: instalar un agente de GitLab Runner en cada servidor de despliegue, o utilizar runners efímeros de Linux que se conecten por SSH/SCP hacia el servidor destino.

## Decision
Se adopta el despliegue mediante OpenSSH desde runners de Linux utilizando cuentas de servicio restringidas (`svc-deploy`) y claves criptográficas Ed25519.

## Justificacion
1. **Seguridad y Aislamiento:** Instalar un agente de GitLab Runner dentro del servidor web de producción expone dicho servidor a la ejecución de código arbitrario proveniente del CI. Al usar SSH, el servidor destino permanece pasivo y el usuario de despliegue sólo tiene permisos para copiar archivos en las carpetas de su propia aplicación.
2. **Idempotencia:** La lógica de reemplazo de binarios, reciclado de pool, comprobación de salud y rollback reside en un script versionado (`desplegar.ps1`), desacoplado del motor de CI.

