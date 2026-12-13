#!/usr/bin/env bash
# Pruebas sin git, instalaciones ni agentes reales. Uso: bash scripts/pruebas.sh
set -eu
DIR_SKILL=$(cd "$(dirname "$0")/.." && pwd)
TMP_PRUEBA=$(mktemp -d)
ORQ_AGOTADOS=$(mktemp -d); export ORQ_AGOTADOS
export DIR_SKILL TMP_PRUEBA
trap 'rm -rf "$ORQ_AGOTADOS"; rm -f "$TMP_PRUEBA/args" "$TMP_PRUEBA/stdin" "$TMP_PRUEBA/registro" "$TMP_PRUEBA/tarea" "$TMP_PRUEBA/config" "$TMP_PRUEBA/instalacion"; rmdir "$TMP_PRUEBA"' EXIT

capturar() {
  printf '%s\n' "$@" > "$TMP_PRUEBA/args"
  cat > "$TMP_PRUEBA/stdin"
}
agy() { capturar "$@"; }
opencode() { capturar "$@"; }
gemini() { capturar "$@"; }
export -f capturar agy opencode gemini

for a in agy opencode gemini-cli; do
  (
    export AGY=agy AGY_FLAGS=--inseguro OPENCODE_FLAGS=--inseguro
    export GEMINI_CLI_APROBACION=yolo
    source "$DIR_SKILL/agentes/$a.sh"
    for MODO in lectura escritura; do
      export MODO
      for funcion in agente_lanzar agente_reintentar; do
        "$funcion" 'prompt con espacios' 'modelo-de-prueba' 'sesion de prueba'
        node - "$a" "$MODO" "$funcion" "$TMP_PRUEBA" "$DIR_SKILL" <<'NODE'
const fs = require('fs'), assert = require('assert');
const [a, modo, funcion, tmp, skill] = process.argv.slice(2);
const args = fs.readFileSync(tmp + '/args', 'utf8').trimEnd().split('\n');
const stdin = fs.readFileSync(tmp + '/stdin', 'utf8');
const lectura = modo === 'lectura';
const flag = {agy: '--mode', opencode: '--agent', 'gemini-cli': '--approval-mode'}[a];
const defecto = {agy: 'accept-edits', opencode: 'build', 'gemini-cli': 'yolo'}[a];
assert.strictEqual(args[args.indexOf(flag) + 1], lectura ? 'plan' : defecto);
if (a === 'agy' || a === 'opencode') assert.strictEqual(args.includes('--inseguro'), !lectura);
assert.strictEqual(stdin, '');
assert(args.includes('prompt con espacios'));
if (funcion === 'agente_reintentar' && ['agy', 'opencode'].includes(a)) assert(args.includes('sesion de prueba'));
if (a === 'opencode') assert.strictEqual(args[args.indexOf('-m') + 1], 'modelo-de-prueba');
NODE
      done
    done
    echo "$a: lanzar/reintentar, lectura/escritura y stdin OK"
  )
done

(
  source "$DIR_SKILL/agentes/opencode.sh"
  agente_lanzar 'p' 'opencode/big-pickle@high'
  mapfile -t args < "$TMP_PRUEBA/args"
  printf '%s\n' "${args[@]}" | grep -qx -- '--variant' && printf '%s\n' "${args[@]}" | grep -qx 'high' \
    && printf '%s\n' "${args[@]}" | grep -qx 'opencode/big-pickle' && ! printf '%s\n' "${args[@]}" | grep -q '@' \
    || { echo "opencode modelo@variante: FALLA"; exit 1; }
  echo "opencode: modelo@variante -> --variant OK"
)

(
  ORQ_CONFIG=/dev/null source "$DIR_SKILL/scripts/comun.sh" ""
  unset ORQ_WT_PADRE
  [ "$(padre_worktrees /c/proyectos/mi-app)" = /c/proyectos ]
  [ "$(padre_worktrees "$HOME/.claude/skills/orquestar-agentes")" = "$HOME/.local/share/orquestar-agentes/worktrees" ]
  [ "$(ORQ_WT_PADRE=/tmp/wts padre_worktrees /c/proyectos/mi-app)" = /tmp/wts ]
  echo 'Worktrees: junto al repo, fuera de la carpeta de skills y ORQ_WT_PADRE OK'
)

(
  ORQ_CONFIG=/dev/null source "$DIR_SKILL/scripts/comun.sh" ""
  RAIZ=$TMP_PRUEBA TAREA=tarea
  for ID in REV-1 INV-1 CX-1; do
    : > "$RAIZ/$TAREA"
    unset MODO ORQ_MODO
    determinar_modo
    if [ "$ID" = CX-1 ]; then [ "$MODO" = escritura ]; else [ "$MODO" = lectura ]; fi
  done
  printf '**Modo:** lectura\r\n' > "$RAIZ/$TAREA"
  unset MODO
  determinar_modo; [ "$MODO" = lectura ]
  ORQ_MODO=escritura determinar_modo; [ "$MODO" = escritura ]
  ORQ_MODO=lectura determinar_modo; [ "$MODO" = lectura ]
  : > "$RAIZ/$TAREA"
  determinar_modo; [ "$MODO" = lectura ] # Conserva el modo guardado aunque cambie la tarea.
  [ "$(normalizar_agente oc)" = opencode ] && [ "$(normalizar_agente gcli)" = gemini-cli ]
  [ "$(normalizar_agente freellm)" = labcron ] && [ "$(normalizar_agente antigravity)" = agy ]
  if ORQ_MODO=invalido determinar_modo >/dev/null; then exit 1; fi
  echo 'Detección, prioridad, persistencia de modo y alias OK'
)

(
  ORQ_CONFIG=/dev/null source "$DIR_SKILL/scripts/comun.sh" ""
  unset VIGILAR_CUOTA VIGILAR_MAX_MIN
  registro=$TMP_PRUEBA/registro
  ORQ_VIGILAR_SEG=15 ORQ_VIGILAR_CICLOS=10
  sleep() { revisiones=$((revisiones + 1)); SECONDS=$((SECONDS + $1)); }
  kill() { [ "$revisiones" -lt 5 ]; }
  detener_agente() { :; }
  sin_corte() {
    revisiones=0
    vigilar_agente "$BASHPID" "$registro" "${1:-0}"
    if grep -q '^ALERTA:' "$registro"; then exit 1; fi
  }
  corte() {
    revisiones=0
    if vigilar_agente "$BASHPID" "$registro" >/dev/null; then exit 1; fi
    grep -Fxq "ALERTA: agente colgado ($1). Detenido por el vigilante." "$registro"
  }

  printf '%s\n' '{"type":"tool_use","part":{"state":{"output":"limit_exceeded"}}}' > "$registro"
  sin_corte
  printf '%s\n' '{"type":"error","error":{"data":{"message":"quota exceeded"}}}' > "$registro"
  corte 'bloqueo conocido: quota exceeded'
  printf '%s\n' 'RESOURCE_EXHAUSTED' > "$registro"
  corte 'bloqueo conocido: RESOURCE_EXHAUSTED'
  printf '%s\n' 'RESOURCE_EXHAUSTED' > "$registro"
  VIGILAR_CUOTA=0 sin_corte
  sin_corte "$(wc -c < "$registro")"

  : > "$registro"
  ORQ_VIGILAR_SEG=1 ORQ_VIGILAR_CICLOS=2
  agente_vivo() { return 0; }
  sin_corte
  agente_vivo() { return 1; }
  corte 'sin actividad en el registro por 2 s'
  : > "$registro"
  agente_vivo() { return 0; }
  ORQ_VIGILAR_SEG=60 VIGILAR_MAX_MIN=1 corte 'tiempo máximo (1 min)'
  : > "$registro"
  VIGILAR_MAX_MIN=0 corte 'tiempo máximo (0 min)'

  # Permisos negados: 3 seguidos cortan; una herramienta exitosa en medio reinicia la cuenta.
  neg='{"type":"tool_use","part":{"tool":"read","state":{"status":"error","input":{"filePath":"C:\\fuera\\a.py"},"error":"The user rejected permission to use this specific tool call."}}}'
  ok='{"type":"tool_use","part":{"tool":"read","state":{"status":"completed","input":{"filePath":"a.py"}}}}'
  printf '%s\n%s\n%s\n%s\n' "$neg" "$neg" "$ok" "$neg" > "$registro"
  [ -z "$(node "$DIR_SCRIPTS/extraer.js" "$registro" --denegadas 0 3)" ]
  printf '%s\n%s\n' "$neg" "$neg" >> "$registro"
  [ "$(node "$DIR_SCRIPTS/extraer.js" "$registro" --denegadas 0 3)" = '3 permisos negados seguidos (último: read C:\fuera\a.py)' ]
  ORQ_VIGILAR_SEG=60 corte '3 permisos negados seguidos (último: read C:\fuera\a.py); relánzalo con otra instrucción o adjunta lo que necesita'
  ORQ_VIGILAR_SEG=60 VIGILAR_DENEGADAS=0 VIGILAR_MAX_MIN=0 corte 'tiempo máximo (0 min)'
  : > "$registro"

  # En círculo: la misma herramienta con la misma entrada 3 veces corta; 2 no.
  : > "$registro"
  linea='{"type":"tool_use","part":{"tool":"bash","state":{"input":{"command":"git status --porcelain"}}}}'
  printf '%s\n%s\n' "$linea" "$linea" >> "$registro"
  [ -z "$(node "$DIR_SCRIPTS/extraer.js" "$registro" --circulo 0 3)" ]
  printf '%s\n' "$linea" >> "$registro"
  [ "$(node "$DIR_SCRIPTS/extraer.js" "$registro" --circulo 0 3)" = 'bash repetido 3 veces' ]
  ORQ_VIGILAR_SEG=60 VIGILAR_CIRCULO=3 corte 'en círculo: bash repetido 3 veces'
  : > "$registro"

  LOCAL_VIGILAR_MAX_MIN=90
  cargar_agente local
  [ "$VIGILAR_CUOTA" = 0 ]
  [ "$VIGILAR_MAX_MIN" = 90 ]
  [ "$VIGILAR_CIRCULO" = 3 ]
  declare -F agente_vivo >/dev/null
  cargar_agente opencode
  [ -z "${VIGILAR_CUOTA+x}${VIGILAR_MAX_MIN+x}${VIGILAR_CIRCULO+x}" ]
  if declare -F agente_vivo >/dev/null; then exit 1; fi
  echo 'Vigilante: cuota, bytes previos, actividad, tope y cambio de adaptador OK'
)

(
  ORQ_CONFIG=/dev/null source "$DIR_SKILL/scripts/comun.sh" ""
  unset LOCAL_VIGILAR_MAX_MIN LOCAL_RAZONAMIENTO STRATA_KEY STRATA_URL STRATA_BASE_URL
  cargar_agente local
  [ "$VIGILAR_MAX_MIN" = 120 ]
  strata_arranque() {
    case $1 in port) echo 4321 ;; api_key) echo clave-ficticia ;; esac
  }
  curl() {
    [ "$5" = 'Authorization: Bearer clave-ficticia' ] || return 1
    case $6 in
      "$url_prueba/metrics") [ "$3" = 5 ] && printf '%s\n' "$metricas_prueba" ;;
      "$url_prueba/v1/models") printf '%s\n' '{"data":[{"id":"modelo-local"}]}' ;;
      *) return 1 ;;
    esac
  }
  url_prueba=http://127.0.0.1:4321
  metricas_prueba='{"live":{"state":"prompt","prompt_read":10,"generated":0,"elapsed_s":1}}'
  agente_vivo
  if agente_vivo; then exit 1; fi
  url_prueba=http://127.0.0.1:1234
  STRATA_URL=$url_prueba/v1/ STRATA_KEY=clave-ficticia
  metricas_prueba='{"live":{"state":"prompt","prompt_read":11,"generated":0,"elapsed_s":1}}'
  agente_vivo
  metricas_prueba='{"live":{"state":"thinking","prompt_read":11,"generated":0,"elapsed_s":2}}'
  agente_vivo
  metricas_prueba='{"live":{"state":"generating","prompt_read":11,"generated":1,"elapsed_s":2}}'
  agente_vivo
  # Así lo informa Strata real mientras piensa: prompt_read en null y generated avanzando.
  metricas_prueba='{"live":{"state":"generating","phase":"thinking","prompt_read":null,"generated":54,"elapsed_s":3}}'
  agente_vivo
  metricas_prueba='{"live":{"state":"generating","phase":"thinking","prompt_read":null,"generated":132,"elapsed_s":6}}'
  agente_vivo
  if agente_vivo; then exit 1; fi
  metricas_prueba='{"live":{"state":"idle","prompt_read":0,"generated":0,"elapsed_s":0}}'
  if agente_vivo; then exit 1; fi
  metricas_prueba='más tarde'
  if agente_vivo; then exit 1; fi
  if STRATA_URL=http://127.0.0.1:1235 agente_vivo; then exit 1; fi
  local_listo strata/auto
  node -e 'const a = require("assert"), c = JSON.parse(process.env.OPENCODE_CONFIG_CONTENT);
    a.deepStrictEqual(c.provider.strata.models["modelo-local"].options,
      {reasoningEffort: "low", temperature: 1, top_p: 0.95, top_k: 20, presence_penalty: 0});
    a.deepStrictEqual(c.provider.strata.models["modelo-local"].limit, {context: 131072, output: 12000});'
  echo 'Strata simulado: conexión, progreso, inactividad y razonamiento low OK'
)

(
  export ORQ_CONFIG=/dev/null HOME="$TMP_PRUEBA"
  export LLAMACPP_KEY=clave-ficticia LLAMACPP_URL=http://llamacpp.invalid
  unset LOCAL_CONTEXTO_MIN OPENCODE_CONFIG_CONTENT
  source "$DIR_SKILL/scripts/comun.sh" ""
  cargar_agente local
  id=org/repo-GGUF:Q4_0
  curl() {
    [ "$6" = 'Authorization: Bearer clave-ficticia' ] || return 1
    case $7 in
      "$LLAMACPP_URL/health") echo '{"status":"ok"}' ;;
      "$LLAMACPP_URL/models")
        printf '{"data":[{"id":"otro-modelo","status":{"value":"loaded","args":["--ctx-size","65536"]}},{"id":"%s","status":{"value":"unloaded","args":%s},"context_length":1048576}]}\n' "$id" "$args_modelo" ;;
      "$LLAMACPP_URL/props")
        [ "$8" = -G ] && [ "$9" = --data-urlencode ] && [ "${10}" = "model=$id" ] || return 1
        [ -n "$props" ] || return 22
        printf '%s\n' "$props" ;;
      *) return 1 ;;
    esac
  }
  comprobar_limite() {
    node -e 'const a = require("assert"), c = JSON.parse(process.env.OPENCODE_CONFIG_CONTENT);
      a.deepStrictEqual(c.provider.llamacpp.models[process.argv[1]].limit,
        {context: 32768, output: 8192});' "$id"
  }

  props=''
  for opcion in --ctx-size -c; do
    args_modelo='["llama-server","'"$opcion"'","32768"]'
    local_listo "llamacpp/$id"
    comprobar_limite
  done

  args_modelo='["llama-server","--ctx-size","16384"]'
  props='{"default_generation_settings":{"n_ctx":32768}}'
  local_listo "llamacpp/$id"
  comprobar_limite

  unset OPENCODE_CONFIG_CONTENT
  props=''
  estado=0
  salida=$(local_listo "llamacpp/$id" 2>&1) || estado=$?
  [ "$estado" = 7 ]
  [[ "$salida" = 'llama.cpp tiene 16384 tokens de contexto; el agente local necesita al menos 32768.'* ]]

  args_modelo='["llama-server","--alias","org/repo-GGUF:Q4_0"]'
  estado=0
  local_listo "llamacpp/$id" >"$TMP_PRUEBA/registro" 2>&1 || estado=$?
  [ "$estado" = 7 ]
  [ "$(< "$TMP_PRUEBA/registro")" = "No pude leer el contexto de llama.cpp para $id. Revisa Labcron → Modelos Locales › llama.cpp." ]
  [ -z "${OPENCODE_CONFIG_CONTENT+x}" ]
  echo 'llama.cpp simulado: contexto desde props y desde /models OK'
)

node - "$DIR_SKILL" "$TMP_PRUEBA" <<'NODE'
const fs = require('fs'), assert = require('assert'), {execFileSync} = require('child_process');
const [skill, tmp] = process.argv.slice(2), registro = tmp + '/registro';
const extraer = modo => execFileSync(process.execPath, [skill + '/scripts/extraer.js', registro, ...modo ? [modo] : []], {encoding: 'utf8'});
const escribir = eventos => fs.writeFileSync(registro, eventos.map(e => JSON.stringify(e)).join('\n') + '\n');
escribir([{type: 'result', session_id: 'gemini-1', result: 'Reporte Gemini completo'}]);
assert.strictEqual(extraer('--sesion'), 'gemini-1');
assert.strictEqual(extraer('--respuesta'), 'Reporte Gemini completo');
assert(!extraer().includes('Errores:'));
console.log('Gemini CLI: sesión=gemini-1; respuesta=Reporte Gemini completo');

escribir([{type: 'tool_use', part: {state: {status: 'error', error: 'limit_exceeded'}}},
  {type: 'item.completed', item: {type: 'command_execution', aggregated_output: 'quota exceeded'}},
  {type: 'tool_result', error: {message: 'RESOURCE_EXHAUSTED'}},
  {type: 'function_call_output', output: 'out of credits'},
  {type: 'item.completed', item: {type: 'agent_message', text: 'usage limit'}},
  {type: 'result', result: 'quota reached', is_error: false},
  {event: 'step_update', step_update: {step_type: 'tool', tool_info: {output: 'quota reached'}}},
  {event: 'result', result: {response: 'limit_exceeded'}}]);
assert.strictEqual(extraer('--bloqueo'), '');
for (const evento of [{type: 'error', message: 'insufficient_quota'},
  {type: 'turn.failed', error: {message: 'insufficient_quota'}},
  {type: 'exec.completed', result: {status: 'insufficient_quota'}},
  {type: 'result', status: 'error', error: {message: 'insufficient_quota'}},
  {type: 'result', is_error: true, result: 'insufficient_quota'},
  {event: 'result', result: {status: 'ERROR', error: 'insufficient_quota'}}]) {
  escribir([evento]);
  assert.strictEqual(extraer('--bloqueo'), 'insufficient_quota');
}
fs.writeFileSync(registro, 'Aviso\n' + JSON.stringify({response: 'quota reached'}, null, 2) + '\n');
assert.strictEqual(extraer('--bloqueo'), '');
fs.appendFileSync(registro, JSON.stringify({error: {status: 'RESOURCE_EXHAUSTED'}}, null, 2) + '\n');
assert.strictEqual(extraer('--bloqueo'), 'RESOURCE_EXHAUSTED');
console.log('Cuota: formatos de error, herramientas y respuestas JSON OK');
NODE

# El instalador se prueba con funciones exportadas: no instala ni configura nada real.
: > "$TMP_PRUEBA/config"
for opciones in '' '--documentos' '--libreoffice'; do
  : > "$TMP_PRUEBA/instalacion"
  "$BASH" -c '
    codex() { :; }; setx() { :; }
    mkdir() { return 1; }  # La prueba no escribe configuración en el perfil real.
    command() {
      if [ "${1:-}" = -v ] && [ "${2:-}" = opencode ]; then return 1; fi
      builtin command "$@"
    }
    npm() { echo "npm $*" >> "$TMP_PRUEBA/instalacion"; }
    python() { echo "python $*" >> "$TMP_PRUEBA/instalacion"; }
    winget() { echo "winget $*" >> "$TMP_PRUEBA/instalacion"; }
    node() { echo "node $*" >> "$TMP_PRUEBA/instalacion"; }
    bash() { :; }
    ORQ_CONFIG=$TMP_PRUEBA/config source "$0" --agentes "opencode codex" "$@"
  ' "$DIR_SKILL/instalar.sh" ${opciones} >/dev/null
  node - "$TMP_PRUEBA" "$opciones" <<'NODE'
const fs = require('fs'), assert = require('assert');
const [tmp, opciones] = process.argv.slice(2), log = fs.readFileSync(tmp + '/instalacion', 'utf8');
const documentos = opciones !== '';
assert(log.includes('npm i -g opencode-ai'));
assert.strictEqual(log.includes('-m pip install'), documentos);
assert.strictEqual(log.includes('JohnMacFarlane.Pandoc'), documentos);
assert.strictEqual(log.includes('TheDocumentFoundation.LibreOffice'), opciones === '--libreoffice');
const config = log.split('\n').find(l => l.includes('configurar-agentes.js'));
assert(config);
assert.strictEqual(config.includes('--documentos'), documentos);
NODE
done
echo 'Instalador: --documentos sin LibreOffice y --libreoffice aparte OK (sin instalaciones reales)'
node - "$DIR_SKILL" "$TMP_PRUEBA" <<'NODE'
const fs = require('fs'), assert = require('assert'), path = require('path'), {execFileSync} = require('child_process');
const [skill, tmp] = process.argv.slice(2), registro = path.join(tmp, 'registro');
const ejecutar = (script, args = [], env = process.env) => execFileSync(process.execPath,
  [path.join(skill, 'scripts', script), ...args], {encoding: 'utf8', env});
const escribir = eventos => fs.writeFileSync(registro, eventos.map(e => JSON.stringify(e)).join('\n') + '\n');
const extraer = (...args) => JSON.parse(ejecutar('extraer.js', [registro, '--uso', ...args]));
const fila = (modelo, entrada, cache, salida, razonamiento = 0, costo = null) => ({modelo, entrada, cache, salida, razonamiento, costo});
const paso = {type: 'step_finish', model: 'oc', part: {tokens: {input: 100, output: 20, reasoning: 3, cache: {read: 40, write: 10}}, cost: 0.125}};
escribir([paso, paso]);
assert.deepStrictEqual(extraer(), [fila('oc', 300, 80, 40, 6, 0.25)]);
const agy = [{event: 'init', init: {model: 'gemini-3.8-flash-medium'}},
  {event: 'step_update', step_update: {usage: {input_tokens: 999}}},
  {event: 'result', result: {usage: {input_tokens: 120, output_tokens: 12, thinking_tokens: 8, cache_read_tokens: 50, total_tokens: 140}}}];
escribir([paso, ...agy]);
assert.deepStrictEqual(extraer(), [fila('gemini-3.8-flash-medium', 120, 50, 12, 8)]);
fs.writeFileSync(registro, JSON.stringify(paso) + '\n----- cambio de agente\n' + agy.map(e => JSON.stringify(e)).join('\n') + '\n');
assert.deepStrictEqual(extraer(), [fila('gemini-3.8-flash-medium', 120, 50, 12, 8)]);
const resumenMixto = ejecutar('extraer.js', [registro]);
assert(resumenMixto.includes('Consumo: oc: 150 entrada'));
assert(resumenMixto.includes('Consumo: gemini-3.8-flash-medium: 120 entrada'));
const stats = {input_tokens: 100, cached: 30, output_tokens: 10, input: 70, total_tokens: 110};
escribir([{type: 'result', stats: {...stats, models: {uno: stats, dos: {...stats, input_tokens: 200}}}}]);
assert.deepStrictEqual(extraer(), [fila('uno', 100, 30, 10), fila('dos', 200, 30, 10)]);
escribir([{type: 'result', stats}]);
assert.deepStrictEqual(extraer(), [fila(null, 100, 30, 10)]);
const claude = {type: 'result', usage: {input_tokens: 80, output_tokens: 20, cache_read_input_tokens: 30, cache_creation_input_tokens: 10}};
escribir([claude]);
assert.deepStrictEqual(extraer(), [fila(null, 120, 30, 20)]);
for (const inicio of [{type: 'init', model: 'gemini-inicio'},
  {type: 'assistant', message: {model: 'opencode-respuesta'}}]) {
  const modelo = inicio.model || inicio.message.model;
  escribir([inicio, {type: 'text', part: {text: 'paso intermedio'}}, claude]);
  assert.deepStrictEqual(extraer(), [fila(modelo, 120, 30, 20)]);
  assert(ejecutar('extraer.js', [registro]).includes('Consumo: ' + modelo + ':'));
  escribir([inicio, {type: 'result', stats}]);
  assert.deepStrictEqual(extraer(), [fila(modelo, 100, 30, 10)]);
  escribir([inicio, {type: 'result', stats: {models: {explicito: stats}}}]);
  assert.deepStrictEqual(extraer(), [fila('explicito', 100, 30, 10)]);
}
escribir([{type: 'system', subtype: 'init', model: 'anterior'},
  {type: 'assistant', message: {model: 'vigente'}}, claude]);
assert.deepStrictEqual(extraer(), [fila('vigente', 120, 30, 20)]);
console.log('Consumo: modelos de inicio y assistant conservados hasta result OK');
escribir([{...claude, model: 'oc', total_cost_usd: 0.0123}]);
assert.deepStrictEqual(extraer(), [fila('oc', 120, 30, 20, 0, 0.0123)]);
const turno = {type: 'turn.completed', usage: {input_tokens: 100, cached_input_tokens: 40, output_tokens: 10, reasoning_output_tokens: 5}};
escribir([turno, turno]);
assert.deepStrictEqual(extraer(), [fila(null, 200, 80, 20, 10)]);
for (const evento of [{type: 'exec.completed', usage: turno.usage},
  {type: 'exec.completed', result: {status: 'succeeded', usage: turno.usage}}]) {
  escribir([evento]); assert.deepStrictEqual(extraer(), [fila(null, 100, 40, 10, 5)]);
}
escribir([{type: 'exec.completed', result: {status: 'succeeded'}}]);
assert.deepStrictEqual(extraer(), []);
escribir([{response: 'á漢'}, paso]);
const desde = fs.statSync(registro).size;
fs.appendFileSync(registro, '----- cambio de agente\n' + JSON.stringify(turno) + '\nrota\n');
assert.deepStrictEqual(extraer('--desde', String(desde)), [fila(null, 100, 40, 10, 5)]);
assert.deepStrictEqual(extraer(), [fila('oc', 150, 40, 20, 3, 0.125), fila(null, 100, 40, 10, 5)]);
const resumen = ejecutar('extraer.js', [registro]);
assert(resumen.indexOf('Consumo: oc:') < resumen.indexOf('Respuesta final:'));
escribir([]); assert(ejecutar('extraer.js', [registro]).includes('Consumo: sin datos'));
console.log('Consumo: formatos, totales, caché, costos, bytes y resumen OK');

const home = path.join(tmp, 'codex'), sesiones = path.join(home, 'sessions', '2026', '11');
fs.mkdirSync(sesiones, {recursive: true});
const evento = (input, cache, output, razonamiento, timestamp = new Date().toISOString()) => ({type: 'event_msg', timestamp, payload: {type: 'token_count', info: {
  total_token_usage: {input_tokens: input, cached_input_tokens: cache, output_tokens: output, reasoning_output_tokens: razonamiento},
  last_token_usage: {input_tokens: 99999}}}});
const limite = {type: 'event_msg', timestamp: new Date().toISOString(), payload: {type: 'token_count', info: null,
  rate_limits: {plan_type: 'team', primary: {used_percent: 13, window_minutes: 300, resets_at: 1796051100},
    secondary: {used_percent: 6, window_minutes: 10080, resets_at: 1796051100}}}};
const eventos = [{type: 'turn_context', payload: {model: 'gpt-uno'}}, evento(1000, 400, 100, 50),
  {type: 'turn_context', payload: {model: 'gpt-dos'}}, evento(1500, 600, 160, 70), evento(1500, 600, 160, 70), limite];
const sesion = path.join(sesiones, 'rollout-prueba.jsonl');
fs.writeFileSync(sesion, eventos.map(e => JSON.stringify(e)).join('\n') + '\nrota\nnull\n');
const log = path.join(tmp, 'consumo.jsonl'), env = {...process.env, CODEX_HOME: home, ORQ_CONSUMO: log};
const fecha = new Date().toISOString();
const entradas = [{fecha, repo: 'repo', id: 'A', tipo: 'lanzar', agente: 'agy', codigo: 0, seg: 60, ...fila('flash', 1234, 1000, 100)},
  {fecha, repo: 'repo', id: 'B', tipo: 'lanzar', agente: 'agy', codigo: 17, seg: 30, ...fila('flash', 266, 100, 30)},
  {fecha, repo: 'repo', id: 'C', tipo: 'lanzar', agente: 'agy', codigo: 0, seg: 30, ...fila('otro', 100, 0, 10, 0, 0.0123)},
  {fecha: '2000-01-01', agente: 'antiguo', codigo: 0, seg: 0, ...fila('viejo', 10, 0, 0)}];
const gemini = {fecha, repo: 'repo', id: 'G', tipo: 'lanzar', agente: 'gemini-cli', codigo: 17, seg: 90};
for (const intento of [gemini, {...gemini, fecha: new Date(Date.now() - 1000).toISOString()},
  {...gemini, repo: 'otro'}, {...gemini, id: 'H'}, {...gemini, tipo: 'reintentar'}])
  entradas.push({...intento, ...fila('uno', 1000, 400, 100, 20, 0.01)});
entradas.push({...gemini, ...fila('dos', 500, 200, 50, 10, 0.02)});
fs.writeFileSync(log, entradas.map(e => JSON.stringify(e)).join('\n') + '\nrota\n');
const salida = ejecutar('consumo.js', [], env);
const filaSalida = (texto, ...inicio) => texto.split('\n').map(l => l.trim().split(/\s+/))
  .find(f => inicio.every((valor, i) => f[i] === valor));
assert.deepStrictEqual(filaSalida(salida, 'agy', 'flash'), ['agy', 'flash', '2', '1', '1.5k', '1.1k', '130', '0', '—', '1.5']);
assert.deepStrictEqual(filaSalida(salida, 'agy', 'TOTAL'), ['agy', 'TOTAL', '3', '1', '1.6k', '1.1k', '140', '0', '0.0123', '2.0']);
assert.deepStrictEqual(filaSalida(salida, 'gemini-cli', 'uno'), ['gemini-cli', 'uno', '5', '5', '5.0k', '2.0k', '500', '100', '0.0500', '7.5']);
assert.deepStrictEqual(filaSalida(salida, 'gemini-cli', 'dos'), ['gemini-cli', 'dos', '1', '1', '500', '200', '50', '10', '0.0200', '1.5']);
assert.deepStrictEqual(filaSalida(salida, 'gemini-cli', 'TOTAL'), ['gemini-cli', 'TOTAL', '5', '5', '5.5k', '2.2k', '550', '110', '0.0700', '7.5']);
assert.deepStrictEqual(filaSalida(salida, 'gpt-uno'), ['gpt-uno', '1', '1.0k', '400', '100', '50']);
assert.deepStrictEqual(filaSalida(salida, 'gpt-dos'), ['gpt-dos', '1', '500', '200', '60', '20']);
assert(!salida.includes('|'));
const cabecera = salida.split('\n').find(l => l.startsWith('Agente '));
const flash = salida.split('\n').find(l => /^agy\s+flash\s/.test(l));
assert.strictEqual(cabecera.indexOf('Modelo'), flash.indexOf('flash'));
assert.strictEqual(cabecera.indexOf('Entrada') + 'Entrada'.length, flash.indexOf('1.5k') + '1.5k'.length);
console.log('Consumo: columnas alineadas y totales por ejecución sin duplicar modelos OK');
assert(salida.includes('Límite de ChatGPT (plan team): 13 % de la ventana de 5 h (se renueva '));
assert(salida.includes('6 % semanal (se renueva '));
assert(salida.includes('todas las sesiones de Codex de esta PC'));
assert(!salida.includes('antiguo'));
assert(filaSalida(ejecutar('consumo.js', ['todo'], env), 'antiguo', 'viejo'));
assert.deepStrictEqual(filaSalida(ejecutar('consumo.js', ['todo'], env), 'gpt-dos'), ['gpt-dos', '1', '500', '200', '60', '20']);
const soloCodex = ejecutar('consumo.js', [], {...env, ORQ_CONSUMO: 'off'});
assert(soloCodex.includes('Agentes: sin registros en este periodo.'));
assert(!soloCodex.includes('Ejec.'));
assert(filaSalida(soloCodex, 'gpt-uno'));
// El timestamp del evento manda incluso si la fecha del archivo es antigua.
fs.utimesSync(sesion, new Date('2000-01-01'), new Date('2000-01-01'));
assert(filaSalida(ejecutar('consumo.js', ['1'], env), 'gpt-uno'));
const larga = [{type: 'turn_context', payload: {model: 'gpt-uno'}}, evento(1000, 400, 100, 50, '2000-01-01T00:00:00Z'),
  {type: 'turn_context', payload: {model: 'gpt-dos'}}, evento(1500, 600, 160, 70), evento(1500, 600, 160, 70), limite];
fs.writeFileSync(sesion, larga.map(e => JSON.stringify(e)).join('\n'));
const filtrada = ejecutar('consumo.js', [], env);
assert(!filaSalida(filtrada, 'gpt-uno'));
assert.deepStrictEqual(filaSalida(filtrada, 'gpt-dos'), ['gpt-dos', '1', '500', '200', '60', '20']);
assert.deepStrictEqual(filaSalida(ejecutar('consumo.js', ['todo'], env), 'gpt-uno'), ['gpt-uno', '1', '1.0k', '400', '100', '50']);
fs.writeFileSync(sesion, JSON.stringify(evento(1000, 400, 100, 50, '2000-01-01T00:00:00Z')) + '\n');
const soloAgentes = ejecutar('consumo.js', [], env);
assert(soloAgentes.includes('Codex: sin registros en este periodo.'));
assert(!soloAgentes.includes('Sesiones'));
assert(filaSalida(soloAgentes, 'agy', 'flash'));
assert.strictEqual(ejecutar('consumo.js', [], {...env, ORQ_CONSUMO: 'off'}).trim(), 'Sin registros de consumo en este periodo.');
fs.writeFileSync(sesion, JSON.stringify(limite) + '\n');
const soloLimites = ejecutar('consumo.js', [], {...env, ORQ_CONSUMO: 'off'});
assert(soloLimites.includes('Agentes: sin registros en este periodo.'));
assert(soloLimites.includes('Codex: sin registros en este periodo.'));
assert(soloLimites.includes('Límite de ChatGPT (plan team)'));
assert(!soloLimites.includes('Sesiones'));
assert(!soloLimites.includes('Ejec.'));
assert.strictEqual(ejecutar('consumo.js', [], {...env, CODEX_HOME: path.join(tmp, 'ausente'), ORQ_CONSUMO: path.join(tmp, 'ausente.jsonl')}).trim(),
  'Sin registros de consumo en este periodo.');
// Solo se quitan los archivos ficticios creados por esta prueba, dentro del temporal.
fs.unlinkSync(sesion);
for (const dir of [sesiones, path.dirname(sesiones), path.join(home, 'sessions'), home]) fs.rmdirSync(dir);
fs.unlinkSync(log);
console.log('Consumo: secciones vacías, timestamps por evento y límites de Codex OK');
NODE

(
  ORQ_CONFIG=/dev/null source "$DIR_SKILL/scripts/comun.sh" ""
  LOG="$TMP_PRUEBA/registro" AGENTE=prueba MODELO_DEF=defecto MODO=escritura
  unset ID REPO WT
  ORQ_CONSULTA_NOMBRE='consulta "con comillas"'
  ORQ_CONSUMO="$TMP_PRUEBA/consumo.jsonl"
  printf '%s\n' '{"type":"turn.completed","usage":{"input_tokens":100,"output_tokens":10}}' > "$LOG.jsonl"
  registrar_consumo lanzar '' 17 60 0
  registrar_consumo nuevo pedido 0 30 0
  registrar_consumo reintentar pedido 0 5 "$(wc -c < "$LOG.jsonl")"
  node - "$ORQ_CONSUMO" <<'NODE'
const fs = require('fs'), assert = require('assert');
const filas = fs.readFileSync(process.argv[2], 'utf8').trim().split('\n').map(JSON.parse);
assert.strictEqual(filas.length, 3);
assert.strictEqual(filas[0].modelo, 'defecto');
assert.strictEqual(filas[0].id, 'consulta "con comillas"');
assert.strictEqual(filas[0].repo, 'consulta');
assert.strictEqual(filas[0].codigo, 17);
assert.strictEqual(filas[0].seg, 60);
assert.strictEqual(filas[1].modelo, 'pedido');
assert.strictEqual(filas[2].sin_datos, true);
assert.strictEqual(filas[2].entrada, 0);
assert(Number.isFinite(Date.parse(filas[0].fecha)));
NODE
  agente_lanzar() { printf '%s\n' '{"type":"turn.completed","usage":{"input_tokens":7,"output_tokens":2}}'; return 17; }
  vigilar_agente() { return 0; }
  ORQ_CONSUMO=off
  if salida=$(ejecutar_agente lanzar prueba ''); then :; else exit 1; fi
  [[ "$salida" = 'Código de salida: 17 · '* ]]
  ORQ_CONSUMO="$TMP_PRUEBA/consumo.jsonl/no-es-carpeta"
  if fallida=$(ejecutar_agente lanzar prueba ''); then :; else exit 1; fi
  [ "$salida" = "$fallida" ]
  node - "$TMP_PRUEBA/consumo.jsonl" <<'NODE'
const fs = require('fs'), assert = require('assert');
assert.strictEqual(fs.readFileSync(process.argv[2], 'utf8').trim().split('\n').length, 3);
NODE
  ORQ_CONSUMO="$TMP_PRUEBA/consumo.jsonl"
  if salida=$(ejecutar_agente lanzar prueba ''); then :; else exit 1; fi
  node - "$ORQ_CONSUMO" <<'NODE'
const fs = require('fs'), assert = require('assert');
const filas = fs.readFileSync(process.argv[2], 'utf8').trim().split('\n').map(JSON.parse);
assert.strictEqual(filas.length, 4);
assert.strictEqual(filas[3].codigo, 17);
assert.strictEqual(filas[3].entrada, 7);
NODE
  unset ORQ_CONSULTA_NOMBRE
  MODELO_DEF=''
  printf '%s\n' '{"type":"result","stats":{"models":{"uno":{"input_tokens":1},"dos":{"input_tokens":2}}}}' > "$LOG.jsonl"
  registrar_consumo nuevo pedido 0 1 0
  : > "$LOG.jsonl"
  registrar_consumo lanzar '' 0 1 0
  node - "$ORQ_CONSUMO" "$TMP_PRUEBA" <<'NODE'
const fs = require('fs'), path = require('path'), assert = require('assert');
const filas = fs.readFileSync(process.argv[2], 'utf8').trim().split('\n').map(JSON.parse);
assert.deepStrictEqual(filas.slice(4, 6).map(u => u.modelo), ['uno', 'dos']);
assert.strictEqual(filas[6].modelo, 'predeterminado');
assert.strictEqual(filas[6].id, path.basename(process.argv[3]));
NODE
  rm -f "$TMP_PRUEBA/consumo.jsonl" "$LOG.jsonl"
  echo 'Registro: JSON válido, consulta, modelo, sin datos, off y errores silenciosos OK'
)

(
  dir=$(mktemp -d)
  date +%s > "$dir/.labcron-actualizando"
  salida=$(LABCRON_LLM_DIR="$dir" LABCRON_URL=http://127.0.0.1:59997 LABCRON_ESPERA_CANDADO_SEG=1 LABCRON_ESPERA_CANDADO_PASO=1 \
    ORQ_CONFIG=/dev/null bash "$DIR_SKILL/scripts/labcron-llm.sh" iniciar 2>&1) && { echo "candado fresco: no debía encender"; exit 1; }
  grep -q 'se está actualizando' <<<"$salida" || { echo "candado fresco: falta el aviso: $salida"; exit 1; }
  echo $(( $(date +%s) - 4000 )) > "$dir/.labcron-actualizando"
  salida=$(LABCRON_LLM_DIR="$dir" LABCRON_URL=http://127.0.0.1:59997 LABCRON_ESPERA_CANDADO_SEG=1 \
    ORQ_CONFIG=/dev/null bash "$DIR_SKILL/scripts/labcron-llm.sh" iniciar 2>&1) || true
  grep -q 'se está actualizando' <<<"$salida" && { echo "candado viejo: no debía esperar"; exit 1; }
  rm -rf "$dir"
  echo 'Labcron: iniciar espera a una actualización en curso e ignora un candado viejo OK'
)

(
  ORQ_CONFIG=/dev/null source "$DIR_SKILL/scripts/comun.sh" ""
  r="$TMP_PRUEBA/registro"
  printf '%s\n' '{"type":"error","error":"Individual quota reached. Resets in 20h17m22s."}' > "$r"
  [ "$(node "$DIR_SCRIPTS/extraer.js" "$r" --renueva 0)" = 73042 ]
  printf '%s\n' 'Quota exceeded, retry after 30s' > "$r"
  [ "$(node "$DIR_SCRIPTS/extraer.js" "$r" --renueva 0)" = 30 ]
  printf '%s\n' 'Quota exceeded' > "$r"
  [ -z "$(node "$DIR_SCRIPTS/extraer.js" "$r" --renueva 0)" ]
  rm -f "$r"
  marcar_agotado agy 3600
  agotado_hasta agy >/dev/null
  ! agotado_hasta codex >/dev/null
  marcar_agotado codex 0
  ! agotado_hasta codex >/dev/null
  [ ! -f "$DIR_AGOTADOS/codex" ]
  marcar_agotado opencode
  (( $(agotado_hasta opencode) - $(date +%s) > 1700 ))
  ORQ_PRIORIDAD="agy gemini-cli opencode labcron" ORQ_DESACTIVADOS="gemini-cli"
  cargar_agente() { case $1 in labcron) return 0 ;; *) return 3 ;; esac; }
  [ "$(relevo_agente agy)" = labcron ]
  [ "$(texto_espera $(( $(date +%s) + 7260 )))" = '2 h 1 min' ]
  rm -f "$DIR_AGOTADOS"/*
  echo 'Cuota: renovación leída del error, agente agotado recordado y relevo OK'
)

(
  export DIR_SCRIPTS="$DIR_SKILL/scripts"
  r="$TMP_PRUEBA/registro"
  {
    printf '%s\n' '{"type":"tool_use","part":{"tool":"read","state":{"status":"completed","input":{"filePath":"src/a.ts"}}}}'
    printf '%s\n' '{"type":"tool_use","part":{"tool":"bash","state":{"status":"error","input":{"command":"npm   test"},"error":"exit 1"}}}'
    printf '%s\n' '{"type":"item.completed","item":{"type":"command_execution","command":"git status","exit_code":0}}'
    printf '%s\n' '{"type":"item.completed","item":{"type":"file_change","changes":[{"path":"b.ts"}]}}'
    printf '%s\n' 'ALERTA: agente colgado (sin actividad). Detenido por el vigilante.'
  } > "$r"
  esperado=$'- bash npm test → error: exit 1\n- bash git status\n- edita b.ts\nALERTA: agente colgado (sin actividad). Detenido por el vigilante.'
  [ "$(node "$DIR_SCRIPTS/extraer.js" "$r" --pasos 3)" = "$esperado" ]
  [ "$(node "$DIR_SCRIPTS/extraer.js" "$r" --pasos 8 | head -1)" = '- read src/a.ts' ]
  [ -z "$(node "$DIR_SCRIPTS/extraer.js" "$TMP_PRUEBA/no-existe" --pasos 8)" ]
  rm -f "$r"
  echo 'Pistas: últimos pasos y aviso del vigilante para el reintento OK'
)
(
  DIR_SCRIPTS="$DIR_SKILL/scripts"
  e="$TMP_PRUEBA/ESTADO.md"
  cp "$DIR_SKILL/plantillas/ESTADO.md" "$e"
  salida=$(awk -f "$DIR_SCRIPTS/estado.awk" "$e")
  ! grep -q '^Bloqueado:' <<< "$salida"
  grep -q '^Tablero: nada abierto.' <<< "$salida"
  printf '%s\n' '| T1 | Algo | labcron | - | En curso |' '' > "$e.tabla"
  awk -v fila="$(head -1 "$e.tabla")" '{ print } /^\|---/ { print fila }' "$e" > "$e.2" && mv "$e.2" "$e"
  sed -i 's|^- <qué espera y de quién; borra esta línea si no hay nada>$|- Clave de la API: la pasa el usuario|' "$e"
  salida=$(awk -f "$DIR_SCRIPTS/estado.awk" "$e")
  grep -qx 'Bloqueado:' <<< "$salida"
  grep -qx -- '- Clave de la API: la pasa el usuario' <<< "$salida"
  grep -qx '| T1 | Algo | labcron | - | En curso |' <<< "$salida"
  grep -q '<concreto' <<< "$salida"
  rm -f "$e" "$e.tabla"
  echo 'Estado: plantilla con decisiones, errores y bloqueado; inicio muestra lo bloqueado OK'
)
(
  export DIR_SCRIPTS="$DIR_SKILL/scripts"
  repo="$TMP_PRUEBA/repo-archivo"
  export ORQ_WT_PADRE="$TMP_PRUEBA/wts" ORQ_CONFIG=/dev/null
  git init -q -b main "$repo" && cd "$repo"
  git -c user.name=t -c user.email=t@t commit -q --allow-empty -m base
  # Con trabajo sin integrar: se archiva (commit + cambio sin commit) y se puede recuperar.
  git worktree add -q "$ORQ_WT_PADRE/wt-repo-archivo-T1" -b agente/T1
  ( cd "$ORQ_WT_PADRE/wt-repo-archivo-T1" && echo uno > a.txt && git add a.txt \
      && git -c user.name=t -c user.email=t@t commit -q -m "T1 parte" && echo dos > b.txt )
  salida=$(FORZAR=1 bash "$DIR_SCRIPTS/limpiar.sh" T1)
  grep -q '^Archivado: refs/orquestar/archivo/T1-' <<< "$salida"
  ref=$(git for-each-ref refs/orquestar/archivo --format='%(refname)')
  [ "$(git show "$ref:b.txt")" = dos ] && [ "$(git show "$ref:a.txt")" = uno ]
  ! git rev-parse -q --verify agente/T1 >/dev/null
  bash "$DIR_SCRIPTS/limpiar.sh" --archivo | grep -q 'archivo: cambios sin commit de T1'
  # Sin nada propio: no se archiva.
  git worktree add -q "$ORQ_WT_PADRE/wt-repo-archivo-T2" -b agente/T2
  ! FORZAR=1 bash "$DIR_SCRIPTS/limpiar.sh" T2 | grep -q '^Archivado'
  [ "$(git for-each-ref refs/orquestar/archivo | wc -l)" -eq 1 ]
  cd / && rm -rf "$repo" "$ORQ_WT_PADRE"
  echo 'Limpiar: archiva el trabajo sin integrar antes de descartarlo OK'
)
(
  export DIR_SCRIPTS="$DIR_SKILL/scripts"
  d="$TMP_PRUEBA/revisar"; mkdir -p "$d/llm/node_modules" "$d/fuera"
  git init -q -b main "$d/llm" && git -C "$d/llm" -c user.name=t -c user.email=t@t commit -q --allow-empty -m base
  echo viejo > "$d/llm/node_modules/.labcron-compilado"
  echo $(( $(date +%s) - 4000 )) > "$d/llm/.labcron-actualizando"
  export ORQ_CONFIG="$d/config" LABCRON_LLM_DIR="$d/llm" LABCRON_URL=http://127.0.0.1:9 ORQ_PRIORIDAD="" ORQ_AGOTADOS="$d/agotados"
  cd "$d/fuera"
  salida=$(bash "$DIR_SCRIPTS/revisar.sh") && exit 1
  grep -q '✘  Configuración' <<< "$salida"
  grep -q '✘  Candado de actualización .*orq revisar --arreglar' <<< "$salida"
  grep -q '✘  Router compilado .*≠ código' <<< "$salida"
  grep -q '!  Router encendido .*apagado y sin compilar' <<< "$salida"
  grep -qx 'Fallas: 3' <<< "$salida"
  tsv=$(bash "$DIR_SCRIPTS/revisar.sh" --tsv) && exit 1
  [ "$(head -1 <<< "$tsv")" = "$(printf '✘\tConfiguración\tfalta %s\t1' "$d/config")" ]
  grep -q "$(printf '^✘\tRouter compilado\t.*≠ código.*\t0$')" <<< "$tsv"
  ! grep -q 'Fallas:\|Revisión de\|orq revisar --arreglar' <<< "$tsv"
  salida=$(bash "$DIR_SCRIPTS/revisar.sh" --arreglar) && exit 1
  [ -f "$d/config" ] && [ ! -f "$d/llm/.labcron-actualizando" ]
  grep -q '✔  Configuración .*arreglado' <<< "$salida"
  grep -qx 'Fallas: 1' <<< "$salida"
  git -C "$d/llm" rev-parse HEAD > "$d/llm/node_modules/.labcron-compilado"
  salida=$(bash "$DIR_SCRIPTS/revisar.sh")
  grep -q '✔  Router compilado .*al día' <<< "$salida"
  grep -qx 'Sin fallas.' <<< "$salida"
  cd / && rm -rf "$d"
  echo 'Revisar: tabla de comprobaciones y arreglos seguros OK'
)

(
  base=$(mktemp -d); export LABCRON_LLM_DIR="$base/llm" LABCRON_URL=http://127.0.0.1:59996 ORQ_CONFIG=/dev/null
  preparar() {  # versión que funciona: v1
    rm -rf "$base/llm" && mkdir -p "$base/llm/server/data" "$base/llm/client" "$base/llm/node_modules/dep"
    git -C "$base/llm" init -q -b main && git -C "$base/llm" -c user.name=t -c user.email=t@t commit -q --allow-empty -m v2
    mkdir -p "$base/llm/server/dist" "$base/llm/client/dist"
    echo v1 > "$base/llm/server/dist/index.js"; echo v1 > "$base/llm/client/dist/index.html"
    echo v1 > "$base/llm/node_modules/dep/x"; echo v1commit > "$base/llm/node_modules/.labcron-compilado"
    echo base-v1 > "$base/llm/server/data/freeapi.db"
  }
  LABCRON_LLM_SOLO_FUNCIONES=1 source "$DIR_SKILL/scripts/labcron-llm.sh"
  buscar_node() { return 0; }; poner_al_dia() { return 0; }; detener() { return 0; }; vivo() { return 1; }
  recompilar_si_cambio_node() { return 0; }; panel_ok() { return 0; }
  node_cualquiera() { node "$@"; }
  compila_bien() { mkdir -p "$DIR/node_modules/dep" "$DIR/server/dist"; echo v2 > "$DIR/server/dist/index.js"; echo v2 > "$DIR/node_modules/dep/x"; }
  ultimo() { ls -1 "$RECIBOS"/*.json | sort | tail -1; }
  campo() { node -e 'console.log(JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))[process.argv[2]])' "$(ultimo)" "$1"; }

  # 1. La compilación falla: vuelve a v1 (compilado y dependencias) y el recibo dice revertida.
  preparar; arranques=0
  compilar() { mkdir -p "$DIR/node_modules"; echo roto > "$DIR/server/dist/index.js"; return 1; }
  iniciar() { arranques=$((arranques + 1)); return 0; }
  actualizar_router >/dev/null && exit 1
  [ "$(cat "$DIR/server/dist/index.js")" = v1 ] && [ "$(cat "$DIR/node_modules/dep/x")" = v1 ]
  [ "$(cat "$DIR/node_modules/.labcron-compilado")" = v1commit ] && [ ! -e "$RESPALDO" ] && [ "$arranques" = 1 ]
  [ "$(campo resultado)" = revertida ] && [ "$(campo etapa)" = compilar ] && [ "$(campo desde)" = v1commi ]

  # 2. Compila pero no arranca: vuelve a v1 y también a la base de antes.
  preparar; arranques=0
  compilar() { compila_bien; echo base-migrada > "$DIR/server/data/freeapi.db"; }
  iniciar() { arranques=$((arranques + 1)); [ "$(cat "$DIR/server/dist/index.js")" = v1 ]; }
  actualizar_router >/dev/null && exit 1
  [ "$(cat "$DIR/server/dist/index.js")" = v1 ] && [ "$(cat "$DIR/server/data/freeapi.db")" = base-v1 ] && [ "$arranques" = 2 ]
  [ "$(campo resultado)" = revertida ] && [ "$(campo etapa)" = arrancar ] && [ ! -e "$RESPALDO" ]

  # 3. Todo bien: queda v2, el respaldo se borra entero y el recibo dice correcta.
  preparar; compilar() { compila_bien; }; iniciar() { return 0; }
  actualizar_router >/dev/null
  [ "$(cat "$DIR/server/dist/index.js")" = v2 ] && [ ! -e "$RESPALDO" ]
  [ "$(campo resultado)" = correcta ] && [ "$(campo fin)" != null ]

  # 4. Corte a mitad (PC apagada durante la compilación): reanudar_si_cortada vuelve a v1 y marca el recibo.
  preparar; recibo en_curso compilar; respaldar
  echo mitad > "$DIR/server/dist/index.js"; mkdir -p "$DIR/node_modules"
  rm -f "$CANDADO"
  reanudar_si_cortada >/dev/null
  [ "$(cat "$DIR/server/dist/index.js")" = v1 ] && [ "$(cat "$DIR/node_modules/dep/x")" = v1 ] && [ ! -e "$RESPALDO" ]
  [ "$(campo resultado)" = interrumpida ]
  # Con una actualización en curso (candado fresco) no toca nada.
  preparar; respaldar; date +%s > "$CANDADO"
  reanudar_si_cortada >/dev/null
  [ -f "$RESPALDO/.completo" ] && rm -rf "$RESPALDO" "$CANDADO"

  # 5. Sin versión buena previa no hay respaldo; y se guardan solo los últimos 20 recibos.
  preparar; rm -f "$DIR/node_modules/.labcron-compilado"; respaldar; [ ! -e "$RESPALDO" ]
  for i in $(seq 1 25); do RECIBO="$RECIBOS/2026010$((i / 10))-0000$((i % 10))$i.json" recibo correcta; done
  [ "$(ls -1 "$RECIBOS"/*.json | wc -l)" -le 20 ]
  rm -rf "$base"
  echo 'Labcron: actualizar vuelve atrás si falla, limpia si sale bien, recupera un corte y deja recibo OK'
)
echo 'Pruebas sin git OK'
