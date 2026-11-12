#!/usr/bin/env bash
# Inicializa un nuevo repositorio de GitLab vacio con la plantilla base.
#
# Uso:
#   ./scripts/nuevo-proyecto.sh git@gitlab.com:mi-organizacion/mi-nuevo-repo.git "Mi Nuevo Proyecto"

set -euo pipefail

remoto="${1:-}"
nombre="${2:-}"

if [[ -z "$remoto" ]]; then
    echo "Uso: $0 <url-git-del-proyecto> [nombre-del-proyecto]" >&2
    echo "Ejemplo: $0 git@gitlab.com:mi-grupo/mi-app.git \"Mi Aplicacion\"" >&2
    exit 64
fi

for cmd in git mktemp; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: no se encontro el comando '$cmd'." >&2
        exit 127
    }
done

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
titulo="${nombre:-$(basename "$remoto" .git)}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "Clonando repositorio remoto vacio: $remoto"
git clone --quiet "$remoto" "$tmp/repo"
cd "$tmp/repo"

if git rev-parse --verify --quiet HEAD > /dev/null; then
    echo "ERROR: El repositorio remoto ya contiene commits previos." >&2
    exit 1
fi

git symbolic-ref HEAD refs/heads/main

echo "Copiando estructura base de la plantilla..."
cp -R "$raiz/.gitlab" .
cp -R "$raiz/deploy" .
cp -R "$raiz/scripts" .
cp "$raiz/.gitignore" .
cp "$raiz/.gitattributes" .
cp "$raiz/.gitlab-ci.yml" .
cp "$raiz/.gitleaks.toml" .
cp "$raiz/plantilla.version" .
cp "$raiz/CONTRIBUTING.md" .
cp "$raiz/CHANGELOG.md" .

cat > README.md <<EOF
# $titulo

Aplicacion desarrollada bajo arquitectura desacoplada (.NET API + Frontend Angular / SPA) con pipeline CI/CD profesional.

## Convencion de Ramas (GitFlow)

1. Crear issue en GitLab con etiquetas type::*, priority::*, workflow::*.
2. Crear rama: \`<tipo>/<id-issue>-slug\`.
3. Abrir Merge Request hacia \`develop\` con la clausula: \`Closes #<id-issue>\`.
4. El pipeline ejecutara automaticamente validacion de reglas, pruebas y empaquetado.

Para mas informacion, consulte [CONTRIBUTING.md](CONTRIBUTING.md).
EOF

git add -A
git commit --quiet -m "chore: inicializar estructura base del proyecto con plantilla CI/CD v1.0.0"
git push --quiet -u origin main

echo "Inicializacion completada. Rama main empujada satisfactoriamente a $remoto."

