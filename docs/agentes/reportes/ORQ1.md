# ORQ1 — Vigilante por agente

## Resumen

- El vigilante busca frases de cuota cada 15 s en los diagnósticos de texto plano y en los campos de error del CLI o del proveedor. La búsqueda empieza en el byte inicial del intento. Las respuestas del modelo y las salidas de herramientas quedan fuera del filtro, incluido el JSON multilínea de Gemini CLI. [Gemini CLI](https://github.com/google-gemini/gemini-cli/blob/main/docs/cli/headless.md) · [Antigravity CLI](https://prod-20260514t194816-dot-gweb-jetski.appspot.com/docs/cli/headless/)
- `cargar_agente` limpia los ganchos al cambiar de adaptador. Las revisiones de actividad usan por defecto dos intervalos de 300 s y conservan la firma y el formato de alerta del vigilante.
- `local` prescinde de la búsqueda de cuota y consulta `/metrics` desde el shell padre con un plazo de 5 s. Si el registro está quieto, una muestra activa con cambio en `prompt_read`, `generated` o `elapsed_s` cuenta como actividad. Una muestra repetida, `idle` o una consulta fallida no cuentan. El tope total es de 120 min y el razonamiento predeterminado es `low`.

## Archivos tocados

- `scripts/comun.sh` y `scripts/extraer.js` implementan los ganchos, el tope y el filtro de errores.
- `agentes/local.sh` comparte la resolución de la conexión de Strata y comprueba el avance.
- `scripts/pruebas.sh` cubre los eventos, el aislamiento entre adaptadores y Strata simulado. La prueba existente del instalador también evita escribir configuración en el perfil real.
- `SKILL.md`, `ORQUESTACION.md` y `config.ejemplo` documentan el comportamiento y los valores configurables.
- `docs/agentes/reportes/ORQ1.md` registra el resultado.

## Verificación

Ambos comandos terminaron con código 0. Las últimas líneas fueron las siguientes.

```text
$ bash scripts/verificar.sh
(shellcheck no instalado: se omite)
Verificación OK

$ bash scripts/pruebas.sh
Vigilante: cuota, bytes previos, actividad, tope y cambio de adaptador OK
Strata simulado: conexión, progreso, inactividad y razonamiento low OK
Gemini CLI: sesión=gemini-1; respuesta=Reporte Gemini completo
Cuota: formatos de error, herramientas y respuestas JSON OK
Instalador: --documentos sin LibreOffice y --libreoffice aparte OK (sin instalaciones reales)
Consumo: modelos de inicio y assistant conservados hasta result OK
Consumo: formatos, totales, caché, costos, bytes y resumen OK
Consumo: columnas alineadas y totales por ejecución sin duplicar modelos OK
Consumo: secciones vacías, timestamps por evento y límites de Codex OK
Registro: JSON válido, consulta, modelo, sin datos, off y errores silenciosos OK
Pruebas sin git OK
```

## Dudas y alcance

- El worktree no contiene `AGENTS.md` en la raíz. Se consultó `plantillas/AGENTS.md` y se siguieron los archivos permitidos y los comandos de ORQ1.
- La validación del avance usó métricas simuladas. Se omitieron la ejecución de agentes reales y las mediciones en una GPU, según el alcance de las pruebas.
