#!/usr/bin/env bash
# Entrada única de la skill. Conserva los argumentos y el código del comando.
DIR_SCRIPTS=$(cd "$(dirname "$0")" && pwd)
case ${1:-} in
  inicio|actualizar|agentes|guardar|integrar|lanzar|reintentar|resumen|consumo|limpiar|consultar|fondo|esperar-fondo|esperar|esperar-gh|verificar|revisar|nueva-skill|instalar-skills|labcron-llm|claude-labcron)
    comando=$1; shift
    exec bash "$DIR_SCRIPTS/$comando.sh" "$@"
    ;;
  *) echo 'Uso: orq <comando> [args...]'
     echo 'Comandos: inicio actualizar agentes guardar integrar lanzar reintentar resumen consumo [días|todo] limpiar consultar fondo esperar-fondo esperar esperar-gh verificar revisar [--arreglar] nueva-skill instalar-skills labcron-llm'
     exit 2 ;;
esac
