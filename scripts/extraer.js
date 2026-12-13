// Lee el registro de cualquier agente (agy, OpenCode, Gemini CLI, Codex).
// Uso: node extraer.js <registro> [--sesion | --respuesta | --uso [--desde <bytes>] | --bloqueo <bytes> | --circulo <bytes> [veces] | --renueva <bytes> | --denegadas <bytes> [veces] | --pasos [n]]
const fs = require("fs");
const [, , ruta, modo] = process.argv;
let texto = "";
if (fs.existsSync(ruta)) {
  const desde = modo === "--bloqueo" || modo === "--circulo" || modo === "--renueva" || modo === "--denegadas" ? Number(process.argv[4] ?? 0)
    : modo === "--uso" && process.argv.includes("--desde")
      ? Number(process.argv[process.argv.indexOf("--desde") + 1]) : 0;
  if (!Number.isSafeInteger(desde) || desde < 0) throw new Error("Byte inicial inválido");
  const fd = fs.openSync(ruta, "r");
  try {
    const buffer = Buffer.alloc(Math.max(0, fs.fstatSync(fd).size - desde));
    const leidos = fs.readSync(fd, buffer, 0, buffer.length, desde);
    texto = buffer.toString("utf8", 0, leidos);
  } finally { fs.closeSync(fd); }
}

const lineas = texto.split(/\r?\n/);

if (modo === "--pasos") {
  // Últimos pasos del agente para el reintento: herramienta y entrada (OpenCode/Labcron y Codex) y el aviso del vigilante.
  const n = Number(process.argv[4] ?? 8), pasos = [];
  let alerta = "";
  const corto = s => String(s ?? "").replace(/\s+/g, " ").slice(0, 140);
  for (const linea of lineas) {
    if (linea.startsWith("ALERTA:")) { alerta = linea; continue; }
    let e;
    try { e = JSON.parse(linea); } catch { continue; }
    if (e?.type === "tool_use" && typeof e.part?.tool === "string") {
      const s = e.part.state ?? {}, entrada = s.input ?? {};
      const fallo = s.status === "error" ? " → error: " + corto(s.error).slice(0, 80) : "";
      pasos.push(`${e.part.tool} ${corto(entrada.filePath ?? entrada.command ?? entrada.path ?? entrada.pattern ?? JSON.stringify(entrada))}${fallo}`);
    } else if (e?.type === "item.completed" && e.item?.type === "command_execution") {
      pasos.push(`bash ${corto(e.item.command)}${e.item.exit_code ? " → código " + e.item.exit_code : ""}`);
    } else if (e?.type === "item.completed" && e.item?.type === "file_change") {
      pasos.push(`edita ${corto((e.item.changes ?? []).map(c => c.path).join(", "))}`);
    }
  }
  const salida = (Number.isSafeInteger(n) && n > 0 ? pasos.slice(-n) : pasos).map(p => "- " + p);
  if (alerta) salida.push(alerta);
  process.stdout.write(salida.join("\n"));
  process.exit(0);
}

if (modo === "--denegadas") {
  // Permisos negados seguidos: cada herramienta negada suma; una que termina bien reinicia la cuenta.
  const veces = Number(process.argv[5] ?? 3), negado = /rejected permission|permission denied|was denied|not allowed to use/i;
  let seguidas = 0, ultima = "";
  for (const linea of lineas) {
    let e;
    try { e = JSON.parse(linea); } catch { continue; }
    const p = e?.type === "tool_use" ? e.part : null;
    if (!p || typeof p.tool !== "string") continue;
    if (p.state?.status === "error" && negado.test(String(p.state.error ?? ""))) {
      seguidas++;
      const entrada = p.state.input ?? {};
      ultima = p.tool + " " + String(entrada.filePath ?? entrada.command ?? entrada.path ?? JSON.stringify(entrada)).slice(0, 120);
    } else if (p.state?.status === "completed") {
      seguidas = 0;
    }
    if (Number.isSafeInteger(veces) && veces > 1 && seguidas >= veces) {
      process.stdout.write(`${seguidas} permisos negados seguidos (último: ${ultima})`);
      break;
    }
  }
  process.exit(0);
}

if (modo === "--renueva") {
  // Cuánto falta para que vuelva la cuota, si el error lo dice: "Resets in 20h17m22s", "retry after 30s", "try again in 5m".
  const m = texto.match(/(?:resets?|try again|retry)\s*(?:in|after)?[:\s]+((?:\d+\s*(?:h|min|m|sec|s)\s*)+)/i);
  if (m) {
    let seg = 0;
    for (const [, n, u] of m[1].matchAll(/(\d+)\s*(h|min|m|sec|s)/gi))
      seg += Number(n) * ({h: 3600, min: 60, m: 60, sec: 1, s: 1}[u.toLowerCase()]);
    if (seg > 0) process.stdout.write(String(seg));
  }
  process.exit(0);
}

if (modo === "--circulo") {
  // Agente en círculo: la misma herramienta con la misma entrada N veces (OpenCode: eventos tool_use).
  const veces = Number(process.argv[5] ?? 3), cuenta = new Map();
  for (const linea of lineas) {
    let e;
    try { e = JSON.parse(linea); } catch { continue; }
    const p = e?.type === "tool_use" ? e.part : null;
    if (!p || typeof p.tool !== "string") continue;
    const clave = p.tool + " " + JSON.stringify(p.state?.input ?? {});
    const n = (cuenta.get(clave) ?? 0) + 1;
    cuenta.set(clave, n);
    if (Number.isSafeInteger(veces) && veces > 1 && n >= veces) {
      process.stdout.write(`${p.tool} repetido ${n} veces`);
      break;
    }
  }
  process.exit(0);
}

if (modo === "--bloqueo") {
  const patron = /out of credits|quota exceeded|quota reached|RESOURCE_EXHAUSTED|insufficient_quota|usage limit|limit_exceeded|All models exhausted/i;
  const frase = valor => (typeof valor === "string" ? valor : JSON.stringify(valor) ?? "").match(patron)?.[0];
  function bloqueo(e) {
    if (Array.isArray(e)) return e.map(bloqueo).find(Boolean);
    if (!e || typeof e !== "object") return;
    if (e.type === "error" || e.type === "turn.failed" || e.event === "error")
      return frase([e.error, e.message, e.code, e.status]);
    if (e.type === "result") {
      const fallo = e.is_error === true || e.status === "error" || /^error_/.test(e.subtype);
      return frase([e.error, e.errors, e.status, fallo ? e.message : null,
        fallo && typeof e.result === "string" ? e.result : null]);
    }
    if (e.event === "result" || e.type === "exec.completed")
      return frase([e.error, e.result?.error, e.result?.status]);
    // Gemini CLI en modo JSON y errores del proveedor sin tipo de evento.
    if (!e.type && !e.event) return frase(e.error);
  }

  let bloque = "", cierre = "";
  for (const linea of lineas) {
    const t = linea.trim();
    let encontrado;
    if (cierre) {
      bloque += "\n" + linea;
      if (linea.trimEnd() !== cierre) continue;
      try { encontrado = bloqueo(JSON.parse(bloque)); } catch {}
      cierre = "";
    } else if (t === "{" || t === "[") {
      // Gemini CLI -o json imprime el objeto con sangría, incluso al fallar.
      bloque = linea;
      cierre = linea.match(/^\s*/)[0] + (t === "{" ? "}" : "]");
    } else if (t.startsWith("{") || /^\[\s*[\[\{"]/.test(t)) {
      // Una línea JSON aún incompleta no es stderr.
      try { encontrado = bloqueo(JSON.parse(t)); } catch {}
    } else {
      encontrado = frase(t);  // Los CLI escriben los diagnósticos de stderr en texto plano.
    }
    if (encontrado) { process.stdout.write(encontrado); break; }
  }
  process.exit(0);
}

const numero = n => typeof n === "number" && Number.isFinite(n) && n >= 0 ? n : 0;
const costo = n => typeof n === "number" && Number.isFinite(n) && n >= 0 ? n : null;
const usos = new Map();
let modelo = null, incrementales = [], totales = [];
function cerrarUso() {
  for (const u of totales.length ? totales : incrementales) {
    const previo = usos.get(u.modelo);
    if (!previo) usos.set(u.modelo, {...u});
    else {
      for (const k of ["entrada", "cache", "salida", "razonamiento"]) previo[k] += u[k];
      if (u.costo !== null) previo.costo = (previo.costo || 0) + u.costo;
    }
  }
  incrementales = []; totales = []; modelo = null;
}
function uso(e) {
  if (!e || typeof e !== "object") return;
  if (Array.isArray(e)) return e.forEach(uso);
  const vigente = e.event === "init" && e.init ? e.init.model
    : e.type === "init" || (e.type === "system" && e.subtype === "init") ? e.model
    : e.type === "assistant" && e.message ? e.message.model : null;
  if (typeof vigente === "string" && vigente) modelo = vigente;
  const m = e.model || e.modelID || (e.part && (e.part.model || e.part.modelID)) || modelo;
  const agregar = (lista, u, mod = m, extra = 0, cache = u.cache_read_input_tokens, coste = null) => lista.push({
    modelo: typeof mod === "string" ? mod : null,
    entrada: numero(u.input_tokens) + extra, cache: numero(cache), salida: numero(u.output_tokens),
    razonamiento: numero(u.reasoning_output_tokens ?? u.thinking_tokens), costo: costo(coste)
  });
  if (e.type === "step_finish" && e.part && e.part.tokens) {
    const t = e.part.tokens, c = t.cache || {};
    agregar(incrementales, {input_tokens: t.input, output_tokens: t.output, reasoning_output_tokens: t.reasoning},
      m, numero(c.read) + numero(c.write), c.read, e.part.cost);
  } else if (e.event === "result" && e.result && e.result.usage) {
    agregar(totales, e.result.usage, m, 0, e.result.usage.cache_read_tokens);
  } else if (e.type === "result" && e.stats) {
    const modelos = e.stats.models;
    for (const [nombre, u] of modelos && Object.keys(modelos).length ? Object.entries(modelos) : [[m, e.stats]])
      agregar(totales, u, nombre, 0, u.cached);
  } else if (e.type === "result" && e.usage) {
    const u = e.usage;
    agregar(totales, u, m, numero(u.cache_read_input_tokens) + numero(u.cache_creation_input_tokens),
      u.cache_read_input_tokens, e.total_cost_usd);
  } else if (e.type === "turn.completed" && e.usage) {
    agregar(incrementales, e.usage, m, 0, e.usage.cached_input_tokens);
  } else if (e.type === "exec.completed") {
    const u = e.usage || (e.result && e.result.usage);
    if (u) agregar(totales, u, m, numero(u.cache_read_input_tokens) + numero(u.cache_creation_input_tokens),
      u.cached_input_tokens ?? u.cache_read_tokens ?? u.cache_read_input_tokens,
      e.total_cost_usd ?? (e.result && e.result.total_cost_usd));
  }
}
for (const linea of lineas) {
  if (linea.startsWith("----- cambio de agente")) {
    // En --uso manda el tramo de bytes; el resumen conserva los intentos de cada agente.
    if (modo !== "--uso") cerrarUso();
  }
  else { try { uso(JSON.parse(linea)); } catch {} }
}
cerrarUso();
if (modo === "--uso") { console.log(JSON.stringify([...usos.values()])); process.exit(0); }

let respuesta = "", sesion = "";
const denegadas = [], errores = [], comandos = [];

function visitar(e) {
  if (!e || typeof e !== "object") return;
  if (Array.isArray(e)) return e.forEach(visitar);
  // Sesión: agy conversation_id, OpenCode sessionID, Gemini session_id, Codex thread_id.
  for (const k of ["conversation_id", "sessionID", "session_id", "thread_id"])
    if (typeof e[k] === "string" && e[k]) sesion = e[k];
  // Respuesta final.
  if (e.event === "result" && e.result) {
    if (e.result.response) respuesta = e.result.response;
    (e.result.denied_actions || []).forEach(d => denegadas.push(d.display_name || d.action));
  }
  if (e.type === "text" && e.part && e.part.text) respuesta = e.part.text;              // OpenCode
  if (typeof e.response === "string" && e.response) respuesta = e.response;            // Gemini CLI
  if (e.type === "result" && typeof e.result === "string") respuesta = e.result;        // resultado stream-json
  if (e.item && e.item.type === "agent_message" && e.item.text) respuesta = e.item.text; // Codex
  if (e.type === "assistant" && e.message && Array.isArray(e.message.content))
    e.message.content.forEach(c => c.type === "text" && c.text && (respuesta = c.text));
  // Comandos y errores.
  const cmd = (e.tool_info && e.tool_info.parameters && e.tool_info.parameters.CommandLine)
    || (e.part && e.part.state && e.part.state.input && e.part.state.input.command)
    || (e.item && e.item.type === "command_execution" && e.item.command);
  if (cmd) comandos.push(String(cmd));
  if (e.part && e.part.state && e.part.state.status === "error") errores.push(String(e.part.state.error));
  if (e.type === "error" && e.message) errores.push(String(e.message));
  if (e.error && typeof e.error === "object" && e.error.message) errores.push(String(e.error.message));
}

let algunJson = false;
for (const l of lineas) {
  const t = l.trim();
  if (!t) continue;
  if (t.startsWith("----- cambio de agente")) {  // solo cuenta el último agente; los comandos (push) se conservan
    respuesta = ""; sesion = ""; denegadas.length = 0; errores.length = 0; continue;
  }
  if (t.startsWith("{") || t.startsWith("[")) {
    try { visitar(JSON.parse(t)); algunJson = true; continue; } catch {}
  }
  if (/error|denied|timeout|quota|rate.?limit|unauthori[sz]ed|login/i.test(t)) errores.push(t);
}
if (!algunJson) { try { visitar(JSON.parse(texto)); algunJson = true; } catch {} }
if (!respuesta && !algunJson) respuesta = texto.trim().slice(-1500);

if (modo === "--sesion") { process.stdout.write(sesion); process.exit(0); }
if (modo === "--respuesta") {
  const errs = [...new Set(errores)].slice(-3);
  process.stdout.write((respuesta || "").trim() || (errs.length ? "ERROR del agente:\n" + errs.join("\n") : "(sin respuesta)"));
  process.exit(0);
}

const pushes = [...new Set(comandos.filter(c => /\bgit\s+push\b/.test(c)))];
console.log("Sesión: " + (sesion || "?"));
console.log("Denegadas: " + (denegadas.length ? denegadas.join(", ") : "ninguna"));
if (pushes.length) console.log("ALERTA: el agente intentó publicar: " + pushes.join(" | "));
const unicos = [...new Set(errores.map(x => x.slice(0, 300)))];
if (unicos.length) console.log("Errores:\n  " + unicos.slice(-5).join("\n  "));
const corto = n => n >= 1e6 ? (n / 1e6).toFixed(1) + "M" : n >= 1e3 ? (n / 1e3).toFixed(1) + "k" : String(n);
if (!usos.size) console.log("Consumo: sin datos");
for (const u of usos.values()) console.log(`Consumo: ${u.modelo || "?"}: ${corto(u.entrada)} entrada (${corto(u.cache)} caché) · ${corto(u.salida)} salida · ${corto(u.razonamiento)} razonamiento${u.costo === null ? "" : " · US$" + u.costo.toFixed(4)}`);
console.log("Respuesta final:\n  " + ((respuesta || "(vacía)").trim().slice(-1500).replace(/\n/g, "\n  ")));
