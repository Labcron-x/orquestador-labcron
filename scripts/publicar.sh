#!/usr/bin/env bash
# Publica una versión desde la rama configurada en docs/agentes/publicar.conf.
set -uo pipefail

script=$(cd "$(dirname "$0")" && pwd) || exit 3
reanudar=(bash "$script/publicar.sh" "$@")
uso='Uso: publicar.sh <versión> [--prueba] [--conservar <regex>] [--sin-docker] [--notas-auto] [--simular]'

requisito() { printf '%s\n' "$1" >&2; exit 3; }

fallo() {
  printf 'FALLÓ en %s: %s\nPara seguir:' "$1" "$2" >&2
  printf ' %q' "${reanudar[@]}" >&2
  printf '\n' >&2
  exit 1
}

mostrar() {
  printf 'SIMULAR:'
  printf ' %q' "$@"
  printf '\n'
}

cambiar() {
  if (( simular )); then mostrar "$@"; else "$@" >/dev/null 2>&1; fi
}

version=${1:-}
version=${version#v}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || requisito "$uso"
etiqueta=v$version
shift
prueba=0 sin_docker=0 notas_auto=0 simular=0 filtrar=0 conservar=''
while (( $# )); do
  case $1 in
    --prueba) prueba=1 ;;
    --sin-docker) sin_docker=1 ;;
    --notas-auto) notas_auto=1 ;;
    --simular) simular=1 ;;
    --conservar)
      (( $# >= 2 )) || requisito 'Falta la expresión de --conservar.'
      filtrar=1 conservar=$2
      [[ '' =~ $conservar ]] || [[ $? = 1 ]] || requisito 'Expresión inválida en --conservar.'
      shift
      ;;
    *) requisito "Opción desconocida: $1. $uso" ;;
  esac
  shift
done

GH=${GH:-gh}
export GH GIT_LITERAL_PATHSPECS=1 GIT_OPTIONAL_LOCKS=0
for bin in git "$GH" node; do
  command -v "$bin" >/dev/null || requisito "No encuentro $bin en el PATH."
done
raiz=$(git rev-parse --show-toplevel 2>/dev/null) || requisito 'Corre el script dentro de un repositorio Git.'
cd "$raiz" || requisito "No puedo abrir $raiz."

PUB_RAMA=main
PUB_ARCHIVOS_VERSION=()
PUB_NOTAS='docs/agentes/release-v{V}.md'
PUB_CI='' PUB_RELEASE='' PUB_DOCKER=''
PUB_MIN_ARCHIVOS=0 PUB_REINTENTOS=2
config=docs/agentes/publicar.conf
if [[ -e $config ]]; then
  # Se carga como Bash, igual que la configuración personal del orquestador.
  unset PUB_ARCHIVOS_VERSION
  source "$config" >/dev/null || requisito "No pude cargar $config."
fi
archivos_version=()
case $(declare -p PUB_ARCHIVOS_VERSION 2>/dev/null) in
  'declare -a '*) archivos_version=("${PUB_ARCHIVOS_VERSION[@]}") ;;
  *) read -r -a archivos_version <<< "${PUB_ARCHIVOS_VERSION:-}" ;;
esac
for numero in "$PUB_MIN_ARCHIVOS" "$PUB_REINTENTOS"; do
  [[ $numero =~ ^[0-9]+$ ]] || requisito 'PUB_MIN_ARCHIVOS y PUB_REINTENTOS deben ser enteros no negativos.'
done
min_archivos=$((10#$PUB_MIN_ARCHIVOS))
reintentos=$((10#$PUB_REINTENTOS))
if [[ -n $PUB_CI || -n $PUB_RELEASE || -n $PUB_DOCKER ]] && (( ! simular )); then
  command -v timeout >/dev/null || requisito 'Falta timeout para esperar los workflows.'
fi

notas=${PUB_NOTAS//\{V\}/$version}
notas=${notas#./}
for i in "${!archivos_version[@]}"; do archivos_version[i]=${archivos_version[i]#./}; done
rutas=("${archivos_version[@]}" "$notas")
for ruta in "${rutas[@]}"; do
  case /$ruta/ in
    *//*|*/./*|*/../*|*/.git/*|*\\*|*:*) requisito "Ruta inválida en $config: $ruta" ;;
  esac
  tramo=$ruta
  while :; do
    [[ ! -L $tramo ]] || requisito "Los archivos de publicación deben estar en el repositorio: $ruta."
    [[ $tramo = */* ]] || break
    tramo=${tramo%/*}
  done
done

"$GH" auth status >/dev/null 2>&1 || requisito 'Abre sesión con gh auth login.'
repo=$("$GH" repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null) && [[ -n $repo ]] \
  || requisito 'No pude identificar el repositorio con gh repo view.'
rama=$(git symbolic-ref --quiet --short HEAD 2>/dev/null) && [[ $rama = "$PUB_RAMA" ]] \
  || requisito "Publica desde la rama $PUB_RAMA."
sha=$(git rev-parse --verify HEAD 2>/dev/null) || requisito "La rama $PUB_RAMA necesita un commit."

# En simulación, ls-remote consulta origin sin escribir referencias ni objetos locales.
if (( ! simular )); then
  git fetch origin >/dev/null 2>&1 || requisito 'Falló git fetch origin.'
fi
ref_rama=refs/heads/$PUB_RAMA ref_tag=refs/tags/$etiqueta
refs=$(git ls-remote origin "$ref_rama" "$ref_tag" "$ref_tag^{}" 2>/dev/null) \
  || requisito 'No pude consultar las referencias de origin.'
sha_rama='' sha_tag='' sha_annotado=''
while IFS=$'\t' read -r hash ref; do
  case $ref in
    "$ref_rama") sha_rama=$hash ;;
    "$ref_tag") sha_tag=$hash ;;
    "$ref_tag^{}") sha_annotado=$hash ;;
  esac
done <<< "$refs"
sha_tag=${sha_annotado:-$sha_tag}
[[ -n $sha_rama ]] || requisito "No existe origin/$PUB_RAMA."
git merge-base --is-ancestor "$sha_rama" "$sha" 2>/dev/null \
  || requisito "$PUB_RAMA está detrás de origin/$PUB_RAMA, divergió o falta descargar el commit remoto."

cambios_permitidos() {
  local entrada ruta permitida
  while IFS= read -r -d '' entrada; do
    ruta=${entrada:3}
    for permitida in "${rutas[@]}"; do
      [[ $ruta = "$permitida" ]] && continue 2
    done
    printf 'Cambio fuera de los archivos de publicación: %q\n' "$ruta" >&2
    return 1
  done
}
git status --porcelain=v1 -z --untracked-files=all --no-renames | cambios_permitidos \
  || requisito 'Deja limpio el árbol de trabajo salvo la versión y las notas.'

generar_notas() {
  source "$script/comun.sh" "" || requisito 'No pude cargar la configuración de agentes.'
  local agente candidato anterior rango asuntos ejemplo ruta_anterior borrador
  local -a prioridad
  read -r -a prioridad <<< "${ORQ_PRIORIDAD:-${ORQ_CONSULTA:-opencode}}"
  agente=''
  for candidato in "${prioridad[@]}"; do
    if (cargar_agente "$candidato") >/dev/null 2>&1; then agente=$candidato; break; fi
  done
  [[ -n $agente ]] || requisito 'No hay un agente instalado en ORQ_PRIORIDAD para generar las notas.'
  anterior=$(git describe --tags --abbrev=0 --match 'v*' --exclude "$etiqueta" HEAD 2>/dev/null) || anterior=''
  rango=HEAD ejemplo=''
  if [[ -n $anterior ]]; then
    rango=$anterior..HEAD
    ruta_anterior=${PUB_NOTAS//\{V\}/${anterior#v}}
    if [[ $ruta_anterior != "$notas" ]]; then
      ejemplo=$(git show "$anterior:$ruta_anterior" 2>/dev/null) || ejemplo=''
      if [[ -z $ejemplo && -f $ruta_anterior ]]; then ejemplo=$(cat -- "$ruta_anterior"); fi
    fi
  fi
  asuntos=$(git log "$rango" --format='%s' 2>/dev/null) || fallo notas 'no pude leer los asuntos de los commits.'
  local pregunta="Redacta las notas de $etiqueta en Markdown, en el mismo idioma o idiomas y con el mismo formato que el ejemplo; si no hay ejemplo, en español. Devuelve solo las notas.

Asuntos de los commits:
$asuntos

Ejemplo de formato de las notas anteriores (si existe):
$ejemplo"
  if (( simular )); then
    mostrar bash "$script/consultar.sh" "$agente" "$pregunta"
    mostrar 'escribir notas' "$notas"
    return
  fi
  borrador=$(bash "$script/consultar.sh" "$agente" "$pregunta" 2>/dev/null) && [[ $borrador =~ [^[:space:]] ]] \
    || fallo notas "la consulta a $agente no devolvió notas."
  mkdir -p -- "$(dirname "$notas")" && (set -C; printf '%s\n' "$borrador" > "$notas") \
    || fallo notas "no pude crear $notas."
  printf 'Notas en %s: revísalas y vuelve a correr el mismo comando\n' "$notas"
  exit 2
}

if [[ ! -f $notas ]]; then
  (( notas_auto )) || requisito "Falta el archivo de notas: $notas."
  generar_notas
  exit 0
fi
[[ -r $notas ]] || requisito "No puedo leer las notas: $notas."

actualizar_version() {
  node - "$version" "$simular" "${archivos_version[@]}" <<'NODE'
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const [version, simular, ...archivos] = process.argv.slice(2);
const objeto = valor => valor && typeof valor === 'object' && !Array.isArray(valor);
const cambios = archivos.flatMap(archivo => {
  const original = fs.readFileSync(archivo, 'utf8');
  const datos = JSON.parse(original);
  if (!objeto(datos)) throw new Error(`JSON inválido: ${archivo}`);
  let cambio = datos.version !== version;
  datos.version = version;
  if (path.basename(archivo) === 'package-lock.json') {
    datos.packages ??= {};
    if (!objeto(datos.packages)) throw new Error(`packages inválido: ${archivo}`);
    datos.packages[''] ??= {};
    if (!objeto(datos.packages[''])) throw new Error(`Paquete raíz inválido: ${archivo}`);
    cambio ||= datos.packages[''].version !== version;
    datos.packages[''].version = version;
  }
  return cambio ? [[archivo, JSON.stringify(datos, null, 2) + '\n']] : [];
});
for (const [archivo, contenido] of cambios) {
  if (simular === '0') fs.writeFileSync(archivo, contenido);
}
if (cambios.length) console.log('cambios');
NODE
}

sha_plan=$sha
if [[ -z $sha_tag ]]; then
  cambio_version=''
  if (( ${#archivos_version[@]} )); then
    cambio_version=$(actualizar_version 2>/dev/null) || fallo versión 'revisa los archivos JSON de PUB_ARCHIVOS_VERSION.'
    if (( simular )) && [[ -n $cambio_version ]]; then
      mostrar 'actualizar versión' "$version" "${archivos_version[@]}"
    fi
  fi
  cambios=$(git status --porcelain=v1 --untracked-files=all --no-renames -- "${rutas[@]}" 2>/dev/null) \
    || fallo commit 'no pude comprobar los cambios de la versión y las notas.'
  if [[ -n $cambios || -n $cambio_version ]]; then
    cambiar git add -- "${rutas[@]}" || fallo commit 'no pude preparar los archivos de publicación.'
    if (( simular )); then
      cambios=1
    else
      cambios=0
      git diff --cached --quiet -- "${rutas[@]}" || cambios=$?
      (( cambios <= 1 )) || fallo commit 'no pude comparar los cambios preparados.'
    fi
    if (( cambios )); then
      cambiar git commit --only -m "release: $etiqueta (versión y notas)" -- "${rutas[@]}" \
        || fallo commit 'no pude guardar los archivos de publicación.'
      if (( simular )); then
        sha_plan='<sha-del-commit>'
      else
        sha=$(git rev-parse --verify HEAD 2>/dev/null) || fallo commit 'no pude leer el commit de publicación.'
        sha_plan=$sha
      fi
    fi
  fi
  if [[ $sha_plan != "$sha_rama" ]]; then
    cambiar git push origin "$PUB_RAMA" || fallo push "no pude subir $PUB_RAMA a origin."
  fi
else
  # En una reanudación, la etiqueta fija el commit aunque la rama haya avanzado.
  sha=$sha_tag sha_plan=$sha_tag
fi

if [[ -n $PUB_CI ]]; then
  if (( simular )); then
    printf 'Se esperaría %s para %s.\n' "$PUB_CI" "$sha_plan"
  else
    bash "$script/esperar-gh.sh" "$repo" "$PUB_CI" "$sha" 600 1800 >/dev/null 2>&1 \
      || fallo CI "$PUB_CI no terminó con éxito para $sha."
  fi
fi

opciones=()
if (( prueba )); then opciones=(--prerelease --latest=false); fi
if [[ -z $sha_tag ]]; then
  crear=("$GH" release create "$etiqueta" --repo "$repo" --target "$sha_plan" --title "$etiqueta" --notes-file "$notas")
  if [[ -z $PUB_RELEASE ]]; then
    cambiar "${crear[@]}" "${opciones[@]}" || fallo release "no pude crear $etiqueta."
  else
    sha_local=''
    if sha_local=$(git rev-parse --verify "$ref_tag^{commit}" 2>/dev/null); then
      [[ $sha_local = "$sha_plan" ]] || fallo etiqueta "la etiqueta local $etiqueta apunta a otro commit."
    fi
    # Un intento anterior pudo crear el borrador y fallar antes de subir la etiqueta.
    if borrador=$("$GH" release view "$etiqueta" --repo "$repo" --json isDraft,targetCommitish,isPrerelease \
      --jq '"\(.isDraft) \(.targetCommitish) \(.isPrerelease)"' 2>&1); then
      [[ $borrador = "true $sha_plan "* ]] || fallo release "no encontré un borrador de $etiqueta para el commit previsto."
      if (( prueba )) && [[ $borrador != *' true' ]]; then
        fallo release "el borrador de $etiqueta se creó como versión estable."
      fi
    else
      [[ $borrador = *'release not found'* ]] || fallo release "no pude consultar el borrador de $etiqueta."
      cambiar "${crear[@]}" --draft "${opciones[@]}" || fallo release "no pude crear el borrador de $etiqueta."
    fi
    if [[ -z $sha_local ]]; then
      cambiar git tag "$etiqueta" "$sha_plan" || fallo etiqueta "no pude crear $etiqueta."
    fi
    cambiar git push origin "$ref_tag" || fallo etiqueta "no pude subir $etiqueta a origin."
  fi
fi

buscar_run() {
  "$GH" run list --repo "$repo" --workflow "$1" --branch "$etiqueta" --commit "$sha" --limit 1 \
    --json databaseId --jq '.[0].databaseId // empty' 2>/dev/null
}

esperar_run() {
  local id limite=$((SECONDS + $2))
  while :; do
    id=$(buscar_run "$1") || return 1
    if [[ -n $id ]]; then printf '%s\n' "$id"; return; fi
    (( SECONDS < limite && ! simular )) || return 1
    sleep 10
  done
}

estado_run() {
  "$GH" run view "$1" --repo "$repo" --json status,conclusion,attempt \
    --jq '"\(.status) \(.conclusion // "-") \(.attempt)"' 2>/dev/null
}

resultado_run() {
  local id=$1 restante=$2 resultado
  resultado=$(estado_run "$id") || return 1
  if [[ $resultado != 'completed '* ]]; then
    (( restante > 0 )) || return 1
    timeout "$restante" "$GH" run watch "$id" --repo "$repo" --interval 20 >/dev/null 2>&1 || :
    resultado=$(estado_run "$id") || return 1
  fi
  [[ $resultado = 'completed '* ]] || return 1
  printf '%s\n' "$resultado"
}

docker=''
if [[ -n $PUB_DOCKER ]] && (( sin_docker )); then
  if [[ -z $sha_tag ]] && (( simular )); then
    mostrar "$GH" run cancel '<id-docker>' --repo "$repo"
  elif id_docker=$(esperar_run "$PUB_DOCKER" 180); then
    estado=$(estado_run "$id_docker") || fallo Docker "no pude consultar la ejecución $id_docker."
    if [[ $estado != 'completed '* ]]; then
      cambiar "$GH" run cancel "$id_docker" --repo "$repo" || fallo Docker "no pude cancelar la ejecución $id_docker."
      docker='cancelación solicitada'
    fi
  elif (( ! simular )); then
    fallo Docker "$PUB_DOCKER no apareció para $etiqueta."
  fi
fi

if [[ -n $PUB_RELEASE ]]; then
  if (( simular )); then
    printf 'Se esperaría %s para %s.\n' "$PUB_RELEASE" "$etiqueta"
    if [[ -n $sha_tag ]] && id=$(buscar_run "$PUB_RELEASE") && [[ -n $id ]]; then
      estado=$(estado_run "$id") || fallo instaladores "no pude consultar la ejecución $id."
      case $estado in
        'completed failure '*|'completed cancelled '*)
          if (( reintentos )); then mostrar "$GH" run rerun "$id" --failed --repo "$repo"; fi ;;
      esac
    fi
  else
    for (( vuelta=0; ; vuelta++ )); do
      inicio=$SECONDS
      bash "$script/esperar-gh.sh" "$repo" "$PUB_RELEASE" "$sha" 600 3600 >/dev/null 2>&1 || :
      # El ayudante filtra por SHA. Confirma la ejecución de la etiqueta si ese SHA tiene varias.
      id=$(esperar_run "$PUB_RELEASE" "$((600 - (SECONDS - inicio)))") \
        || fallo instaladores "$PUB_RELEASE no apareció para $etiqueta."
      estado=$(resultado_run "$id" "$((3600 - (SECONDS - inicio)))") \
        || fallo instaladores "la ejecución $id no terminó dentro del plazo o no pude consultar su estado."
      read -r _ resultado intento <<< "$estado"
      [[ $resultado = success ]] && break
      case $resultado in
        failure|cancelled) (( vuelta < reintentos )) || fallo instaladores "ejecución $id: $resultado, sin reintentos restantes." ;;
        *) fallo instaladores "ejecución $id: $resultado." ;;
      esac
      [[ $intento =~ ^[0-9]+$ ]] || fallo instaladores "no pude leer el intento de la ejecución $id."
      cambiar "$GH" run rerun "$id" --failed --repo "$repo" || fallo instaladores "no pude reintentar la ejecución $id."
      limite=$((SECONDS + 180))
      while :; do
        estado=$(estado_run "$id") || estado=''
        actual=${estado##* }
        if [[ $actual =~ ^[0-9]+$ ]] && (( actual > intento )); then break; fi
        (( SECONDS < limite )) || fallo instaladores "no apareció un nuevo intento de la ejecución $id."
        sleep 5
      done
    done
  fi
fi

leer_release() {
  release=$("$GH" release view "$etiqueta" --repo "$repo" --json isDraft,isPrerelease,assets,url 2>/dev/null) || return 1
  local datos
  datos=$(node -e '
    const {isDraft, isPrerelease, assets, url} = JSON.parse(require("node:fs").readFileSync(0, "utf8"));
    if (typeof isDraft !== "boolean" || typeof isPrerelease !== "boolean" || !Array.isArray(assets) ||
        !assets.every(asset => typeof asset.name === "string") || !/^https?:\/\/\S+$/.test(url)) process.exit(1);
    console.log(isDraft, isPrerelease, assets.length, url);
  ' <<< "$release" 2>/dev/null) || return 1
  read -r borrador pre cantidad url <<< "$datos"
}

listar_archivos() {
  node -e '
    const {assets} = JSON.parse(require("node:fs").readFileSync(0, "utf8"));
    for (const archivo of assets) process.stdout.write(archivo.name + "\0");
  ' <<< "$release"
}

hay_release=0
if (( ! simular )) || [[ -n $sha_tag ]]; then
  leer_release || fallo verificación "no pude leer la release de $etiqueta."
  hay_release=1
  if (( prueba )) && [[ $borrador = false && $pre = false ]]; then
    fallo verificación "$etiqueta ya se publicó como versión estable."
  fi
fi
if (( filtrar && hay_release )); then
  while IFS= read -r -d '' archivo; do
    [[ $archivo =~ $conservar ]] && continue
    cambiar "$GH" release delete-asset "$etiqueta" --repo "$repo" --yes -- "$archivo" \
      || fallo archivos "no pude borrar $archivo."
  done < <(listar_archivos)
  if [[ $borrador = true ]]; then
    if [[ $pre = true ]]; then opciones=(--prerelease --latest=false); fi
    cambiar "$GH" release edit "$etiqueta" --repo "$repo" --draft=false "${opciones[@]}" \
      || fallo release "no pude publicar el borrador de $etiqueta."
  fi
  if (( ! simular )); then
    leer_release || fallo verificación "no pude volver a leer la release de $etiqueta."
    while IFS= read -r -d '' archivo; do
      [[ $archivo =~ $conservar ]] || fallo verificación "la release todavía contiene $archivo."
    done < <(listar_archivos)
  fi
elif (( filtrar && simular )); then
  printf 'Se aplicarían los filtros a los archivos disponibles después de crear %s.\n' "$etiqueta"
fi

if (( simular )); then
  printf 'SIMULACIÓN %s completada.\n' "$etiqueta"
  exit 0
fi

if [[ -n $PUB_DOCKER ]] && (( ! sin_docker )); then
  inicio=$SECONDS
  id_docker=$(esperar_run "$PUB_DOCKER" 600) || fallo Docker "$PUB_DOCKER no apareció para $etiqueta."
  estado=$(resultado_run "$id_docker" "$((3600 - (SECONDS - inicio)))") \
    || fallo Docker "la ejecución $id_docker no terminó dentro del plazo o no pude consultar su estado."
  read -r _ docker _ <<< "$estado"
  [[ $docker = success ]] || fallo Docker "ejecución $id_docker: $docker."
fi

[[ $borrador = false ]] || fallo verificación "$etiqueta sigue como borrador."
if (( prueba )); then [[ $pre = true ]] || fallo verificación "$etiqueta no quedó como prerelease."; fi
if (( ! filtrar && cantidad < min_archivos )); then
  fallo verificación "hay $cantidad archivos y se esperaban al menos $min_archivos."
fi
if [[ $pre = true ]]; then
  estado=prerelease
else
  ultima=$("$GH" release view --repo "$repo" --json tagName --jq .tagName 2>/dev/null) || ultima=''
  estado='versión estable'
  if [[ $ultima = "$etiqueta" ]]; then estado='última versión'; fi
fi
unidad=archivos
if (( cantidad == 1 )); then unidad=archivo; fi
printf 'PUBLICADA %s · %s %s · %s\n' "$etiqueta" "$cantidad" "$unidad" "$estado"
if [[ -n $docker ]]; then printf 'Docker: %s\n' "$docker"; fi
printf '%s\n' "$url"
