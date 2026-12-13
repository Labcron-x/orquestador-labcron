#!/usr/bin/env bash
# Uso: limpiar.sh <ID>   Después de integrar: quita worktree, rama y registros. FORZAR=1 descarta sin integrar (lo archiva antes).
#      limpiar.sh --archivo   Lista el trabajo archivado (recuperar: git switch -c agente/<ID> <ref>).
set -u
if [ "${1:-}" = --archivo ]; then
  git for-each-ref refs/orquestar/archivo --sort=-committerdate --format='%(refname)  %(committerdate:relative)  %(subject)'
  exit 0
fi
source "$(dirname "$0")/comun.sh" "${1:?Uso: limpiar.sh <ID>}"
if ! git -C "$RAIZ" branch --merged HEAD --format='%(refname:short)' | grep -qx "agente/$ID" && [ "${FORZAR:-}" != 1 ]; then
  echo "agente/$ID no está integrada en $(git -C "$RAIZ" rev-parse --abbrev-ref HEAD). Usa FORZAR=1 para descartarla."
  exit 2
fi
# Antes de descartar trabajo sin integrar se guarda en un ref (ORQ_ARCHIVAR=0 lo apaga): commits y cambios sin commit.
if [ "${FORZAR:-}" = 1 ] && [ "${ORQ_ARCHIVAR:-1}" != 0 ] && punta=$(git -C "$RAIZ" rev-parse -q --verify "agente/$ID^{commit}"); then
  if [ -d "$WT" ] && [ -n "$(git -C "$WT" status --porcelain 2>/dev/null)" ]; then
    git -C "$WT" add -A >/dev/null 2>&1 && arbol=$(git -C "$WT" write-tree) \
      && punta=$(git -C "$WT" -c user.name=orquestar -c user.email=orquestar@local \
         commit-tree "$arbol" -p HEAD -m "archivo: cambios sin commit de $ID") || :
  fi
  if [ -n "$(git -C "$RAIZ" rev-list -1 "$punta" --not HEAD 2>/dev/null)" ]; then
    ref="refs/orquestar/archivo/$ID-$(date +%Y%m%d-%H%M%S)"
    git -C "$RAIZ" update-ref "$ref" "$punta" && echo "Archivado: $ref (recuperar: git switch -c agente/$ID $ref)"
  fi
fi
git -C "$RAIZ" worktree remove --force "$WT" 2>/dev/null
git -C "$RAIZ" worktree prune
git -C "$RAIZ" branch -D "agente/$ID" 2>/dev/null
# En Windows, git no borra los node_modules de pnpm (enlaces): se borran con rmdir.
# MSYS2_ARG_CONV_EXCL deja pasar /s /q tal cual y la ruta va entre comillas (puede tener espacios).
if [ -d "$WT" ]; then
  if command -v cygpath >/dev/null; then MSYS2_ARG_CONV_EXCL='*' cmd /c rmdir /s /q "$(cygpath -w "$WT")"; else rm -rf "$WT"; fi
fi
[ -d "$WT" ] && echo "AVISO: $WT sigue ahí (¿una terminal o editor abierto dentro?). Bórrala a mano."
rm -f "$LOG.jsonl" "$LOG.meta" "$LOG.setup.log"
echo "Limpio: $ID"
ls "$PADRE" | grep "^wt-$REPO-" || true
