# Guia de Contribucion y Gobernanza de Repositorio

Este repositorio sigue el modelo de trabajo GitFlow automatizado mediante reglas de GitLab CI/CD.

---

## 1. Convencion de Ramas

Toda rama de desarrollo debe originarse a partir de `develop` (o de `main` en el caso exclusivo de `hotfix/*`).

| Prefijo | Proposito | Destino del Merge Request | Formato de Rama |
|---|---|---|---|
| `feature/` | Nuevas funcionalidades | `develop` | `feature/<id-issue>-<slug>` |
| `bugfix/` | Correccion de errores en desarrollo | `develop` | `bugfix/<id-issue>-<slug>` |
| `chore/` | Tareas tecnicas o mantenimiento | `develop` | `chore/<id-issue>-<slug>` |
| `hotfix/` | Correccion urgente de produccion | `main` | `hotfix/<id-issue>-<slug>` |
| `release/` | Preparacion de release para produccion | `main` | `release/<mayor>.<menor>` |

*Ejemplo valido:* `feature/12-autenticacion-oauth`

---

## 2. Convencion de Commits

Los mensajes de commit son evaluados automaticamente por el pipeline:
- Longitud: Entre 10 y 72 caracteres.
- Redaccion: En modo imperativo o descriptivo fáctico.
- Prohibido: Mensajes no descriptivos como `wip`, `fix`, `cambios`, `test`, `update`.

---

## 3. Flujo Obligatorio de Merge Request

1. El Merge Request debe contener una clausula de vinculacion formal: `Closes #<id-issue>` o `Fixes #<id-issue>`.
2. El issue referenciado debe coincidir con el numero presente en el nombre de la rama.
3. El Merge Request debe tener asignado un **Milestone**.
4. El Merge Request debe contener exactamente una etiqueta de tipo coherente con la rama:
   - `type::feature`, `type::bug`, `type::chore`, `type::hotfix` o `type::release`.
5. Todos los jobs del pipeline deben finalizar en verde (`success`) para habilitar el botón de Merge.

