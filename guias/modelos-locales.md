# Tareas para modelos locales (`local`: Strata o llama.cpp de Labcron)

Un modelo local en una tarjeta de consumo **ejecuta bien y planea mal**. Lee rápido, pero escribe y razona unas 8
veces más lento, y si tiene que decidir cómo hacer una edición se queda pensando o da vueltas. Por eso Claude no le
pasa un objetivo: le pasa una **receta** que ya diseñó y probó, y el modelo solo la ejecuta.

## Lo medido (RTX 5060 8 GB, Strata Qwen4-35B-A3B Compact)

| | |
|---|---|
| Lectura del prompt | ~200 t/s (10 k tokens en 51 s; 41 k en 3,4 min) |
| Escritura y razonamiento | ~25-28 t/s, sin importar el nivel |
| Instrucciones de OpenCode antes de empezar | ~12,8 k tokens (~65 s de lectura sin caché) |
| Expertos del modelo en la tarjeta | 7,5 % (el resto en RAM: por eso escribe lento) |

| La misma tarea (borrar 109 líneas en un archivo de 300) | Resultado |
|---|---|
| Objetivo libre, razonamiento `medium` | No terminó: un paso pensó 18 982 tokens (12 min); luego dio vueltas con `git status` |
| Receta de 2 comandos `sed` + lint, razonamiento `low` | Hecha en **54 s**, idéntica a lo esperado, 256 tokens de razonamiento |
| Receta «aplica este parche y corre las pruebas» (6 archivos) | Hecha, igual al parche, pruebas en verde |

## Cómo escribir la receta

1. **Claude diseña el cambio y lo prueba antes**, en una copia: el comando o el parche tiene que dejar el resultado
   esperado. Si no lo probaste, no es una receta.
2. **Cambios de código → parche.** Haz el cambio, `git diff > docs/agentes/tareas/<ID>.patch`, deja el código como
   estaba y comprueba `git apply --check`. El paso es `git apply docs/agentes/tareas/<ID>.patch`.
3. **Borrar o mover líneas → un `sed`** con números de línea del archivo original, todo en una pasada
   (`sed -i '1d;22,31d;169,277d' archivo`): así los números no se corren entre pasos.
4. **Un comando por paso**, copiado tal cual en un bloque `bash`, y el resultado que debe ver
   («si no imprime nada, está bien»; «la última línea debe ser …»).
5. **Prohibido explorar:** «No abras, leas ni explores ningún archivo. No corras `git status`. No pienses
   alternativas: solo ejecuta.» Sin esto relee el reporte y el estado una y otra vez.
6. **Verificación concreta y corta** (el lint del archivo o la suite que ya sabes que termina en minutos) y un
   reporte de una línea. Termina con «Luego termina. No hagas nada más.»
7. **Razonamiento `low`** (`LOCAL_RAZONAMIENTO`). Con una receta no hace falta más, y `medium`/`high` gastan minutos
   por paso sin mejorar el resultado.
8. **Una tarea a la vez.** Strata atiende una conversación (`--parallel 1`): dos tareas, el chat de Strata o el router
   usándolo a la vez le borran la caché y cada paso vuelve a leer todo.

Plantilla: [plantillas/tarea-local.md](../plantillas/tarea-local.md).

## Qué no darle

- Diseñar o decidir (qué borrar, cómo resolver un error, qué archivos tocar): eso es de Claude o de otro agente.
- Reescribir mucho texto exacto a mano: dale el parche o el `sed`.
- Documentos largos para «leer y resumir» sin tope: la lectura es rápida, pero cada vuelta del agente relee el
  contexto y el razonamiento se acumula.

## Protecciones de la skill

- El vigilante sigue el avance real de Strata (`/metrics`: tokens generados), también mientras razona.
- `LOCAL_SALIDA_MAX` (12 000 por defecto) acota cada paso: Strata razona como mucho el 75 % (~9 000 tokens, ~5 min).
- `LOCAL_CIRCULO` (3 por defecto) corta al agente si repite la misma herramienta con la misma entrada 3 veces.
- `LOCAL_VIGILAR_MAX_MIN` (120) es el tope total.

Si la receta falla, no la repitas con más razonamiento: corrígela (comando, número de línea, parche) o pasa la
tarea a otro agente.
