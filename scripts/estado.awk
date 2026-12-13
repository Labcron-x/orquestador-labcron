# Resumen de docs/agentes/ESTADO.md para inicio.sh: siguiente paso, bloqueado y tablero abierto.
{ sub(/\r$/, "") }
/^## / {
  seccion = substr($0, 4)
  sub(/[[:blank:]]+$/, "", seccion)
  tabla = 0
  next
}
seccion == "Siguiente paso" {
  if (++lineas <= 25) print
}
seccion == "Tablero" && $0 !~ /\|/ { tabla = 0; next }
seccion == "Tablero" {
  fila = $0
  gsub(/\\\|/, "_", fila)
  sub(/^[[:blank:]]*\|?[[:blank:]]*/, "", fila)
  sub(/\|[[:blank:]]*$/, "", fila)
  if (fila ~ /^:?-+:?[[:blank:]]*(\|[[:blank:]]*:?-+:?[[:blank:]]*)*$/) {
    tabla = 1
  } else if (tabla) {
    sub(/^.*\|[[:blank:]]*/, "", fila)
    if (fila !~ /^Hecha/ && abiertas < 15) tablero[++abiertas] = $0
  }
}
seccion == "Bloqueado" && $0 ~ /^[[:blank:]]*[-*][[:blank:]]+[^<[:blank:]]/ {
  if (bloqueos < 5) bloqueado[++bloqueos] = $0
}
END {
  if (lineas > 25) printf "… (%d líneas más en docs/agentes/ESTADO.md)\n", lineas - 25
  if (abiertas) {
    print "Tablero abierto:"
    for (i = 1; i <= abiertas; i++) print tablero[i]
  } else {
    print "Tablero: nada abierto."
  }
  if (bloqueos) {
    print "Bloqueado:"
    for (i = 1; i <= bloqueos; i++) print bloqueado[i]
  }
}