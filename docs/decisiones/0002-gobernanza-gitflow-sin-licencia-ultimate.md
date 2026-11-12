# ADR 0002: Gobernanza GitFlow y Deteccion de Secretos sin Licencia Comercial

- **Estado:** Aceptado.
- **Contexto:** Las características avanzadas de GitLab (Push Rules, Scoped Labels estrictos y Secret Detection automático) requieren licencias comerciales Premium o Ultimate.

## Decision
Se implementa una suite de validaciones autónomas en contenedores ligeros Alpine y Gitleaks que se ejecutan en la fase `validar` de cada Merge Request.

## Justificacion
1. **Reglas de GitFlow:** El script `gitflow.yml` evalúa nombres de ramas, sintaxis descriptiva de commits y obligatoriedad de issues vinculados (`Closes #<id>`), impidiendo el merge si alguna regla no se cumple.
2. **Escaneo de Credenciales:** `gitleaks.yml` analiza el historial completo de commits del MR y exporta el reporte en estándar SARIF, bloqueando el pipeline si se detectan tokens o claves privadas.
3. **Ahorro de Costos y Portabilidad:** Este enfoque garantiza calidad de código Enterprise en cualquier instancia gratuita de GitLab CE o GitLab.com.

