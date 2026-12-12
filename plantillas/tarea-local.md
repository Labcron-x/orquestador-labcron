# <ID> — <Título> (receta)

**Contexto:** <una o dos líneas: qué se cambia y por qué>. Los comandos ya están probados: solo hay que correrlos.
**Archivos permitidos:** <archivos que tocan los comandos>, `docs/agentes/reportes/<ID>.md`
**Agente / modelo:** local · strata/auto (o local/auto) · razonamiento low
**Modo:** escritura

## Reglas (obligatorias)

- No abras, leas ni explores ningún archivo. No corras `git status`. No pienses alternativas: solo ejecuta.
- Nunca uses `cd`; ya estás en la raíz del worktree. Un comando por llamada.
- Copia cada comando exactamente como está.

## Paso 1 — <qué hace>

```bash
git apply docs/agentes/tareas/<ID>.patch
```

<!-- o un sed probado sobre el archivo original: sed -i '<líneas>d' <archivo> -->

## Paso 2 — verificación

```bash
<lint o prueba concreta que termina en minutos>
```

<Qué debe ver: «si no imprime nada, está bien» o «la última línea debe ser …».>

## Paso 3 — reporte

Escribe `docs/agentes/reportes/<ID>.md` con: «Pasos 1 y 2 hechos» y la salida del paso 2 (o las últimas 3 líneas).
Luego termina. No hagas nada más.
