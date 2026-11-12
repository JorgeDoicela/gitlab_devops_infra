#!/usr/bin/env bash
# Sincroniza la taxonomia oficial de etiquetas (labels) en GitLab via API.
# Funciona en GitLab CE, EE y GitLab.com (Sustituye a los Scoped Labels de GitLab Premium).
#
# Uso:
#   export GITLAB_TOKEN="glpat-..."       # Token con permisos 'api'
#   export GITLAB_URL="https://gitlab.com" # O la URL de tu instancia
#   export GITLAB_GRUPO="mi-grupo"        # Nombre o path del grupo/subgrupo
#   ./scripts/seed-labels.sh

set -euo pipefail

: "${GITLAB_URL:=https://gitlab.com}"
: "${GITLAB_GRUPO:?Debes exportar GITLAB_GRUPO (ej. mi-empresa o mi-usuario)}"
: "${GITLAB_TOKEN:?Debes exportar GITLAB_TOKEN con ambito api}"

command -v curl >/dev/null 2>&1 || {
    echo "ERROR: curl no se encuentra instalado en el sistema." >&2
    exit 127
}

grupo_enc="${GITLAB_GRUPO//\//%2F}"
api="$GITLAB_URL/api/v4/groups/$grupo_enc/labels"

fallos=0

crear_o_actualizar() {
    local nombre="$1" color="$2" desc="$3"
    local nombre_enc cuerpo http

    nombre_enc="${nombre//:/%3A}"
    cuerpo="$(mktemp)"

    http="$(curl --silent --show-error \
        --output "$cuerpo" --write-out '%{http_code}' \
        --request POST "$api" \
        --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        --data-urlencode "name=$nombre" \
        --data-urlencode "color=$color" \
        --data-urlencode "description=$desc")"

    case "$http" in
        201)
            printf '  [CREADO]      %s\n' "$nombre"
            ;;
        409)
            http="$(curl --silent --show-error \
                --output "$cuerpo" --write-out '%{http_code}' \
                --request PUT "$api/$nombre_enc" \
                --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
                --data-urlencode "new_name=$nombre" \
                --data-urlencode "color=$color" \
                --data-urlencode "description=$desc")"
            case "$http" in
                200) printf '  [ACTUALIZADO] %s\n' "$nombre" ;;
                *)
                    printf '  [ERROR %s]   al actualizar %s: %s\n' "$http" "$nombre" "$(cat "$cuerpo")" >&2
                    fallos=1
                    ;;
            esac
            ;;
        *)
            printf '  [ERROR %s]   al crear %s: %s\n' "$http" "$nombre" "$(cat "$cuerpo")" >&2
            fallos=1
            ;;
    esac

    rm -f "$cuerpo"
}

echo "Sincronizando etiquetas en $GITLAB_GRUPO ($GITLAB_URL)..."

echo "1. Tipo de Trabajo (type::*):"
crear_o_actualizar 'type::feature' '#2e8b57' 'Nuevas funcionalidades o requerimientos de negocio.'
crear_o_actualizar 'type::bug'     '#dc3545' 'Defectos funcionales o fallos en tiempo de ejecucion.'
crear_o_actualizar 'type::hotfix'  '#ff4500' 'Correccion critica urgente para produccion.'
crear_o_actualizar 'type::chore'   '#6c757d' 'Mantenimiento tecnico, CI/CD, dependencias o refactorizacion.'
crear_o_actualizar 'type::release' '#17a2b8' 'Preparacion y cierre de version estable.'

echo "2. Prioridad (priority::*):"
crear_o_actualizar 'priority::p1-critical' '#721c24' 'Incidente critico con afectacion total de servicio.'
crear_o_actualizar 'priority::p2-high'     '#c82333' 'Prioridad alta para el sprint o ciclo activo.'
crear_o_actualizar 'priority::p3-medium'   '#ffc107' 'Prioridad estandar de desarrollo.'
crear_o_actualizar 'priority::p4-low'      '#28a745' 'Mejora secundaria de bajo impacto.'

echo "3. Estado del Flujo (workflow::*):"
crear_o_actualizar 'workflow::backlog'           '#6c757d' 'Item pendiente de refinamiento o asignacion.'
crear_o_actualizar 'workflow::ready-to-dev'      '#007bff' 'Item priorizado y listo para iniciar desarrollo.'
crear_o_actualizar 'workflow::in-progress'       '#fd7e14' 'Desarrollo en curso activo.'
crear_o_actualizar 'workflow::ready-for-review'  '#ffc107' 'Desarrollo concluido, pendiente de code review.'
crear_o_actualizar 'workflow::in-review'         '#20c997' 'Code review en proceso.'
crear_o_actualizar 'workflow::done'              '#28a745' 'Merge completado y desplegado.'

echo "4. Indicadores de Bloqueo:"
crear_o_actualizar 'flag::blocked' '#e83e8c' 'Tarea bloqueada por dependencias externas.'

if [[ "$fallos" -ne 0 ]]; then
    echo "Sincronizacion concluida con advertencias o errores." >&2
    exit 1
fi

echo "Etiquetas configuradas exitosamente en el grupo."

