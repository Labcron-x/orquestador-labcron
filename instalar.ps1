# Instalador de Labcron para Windows: deja instalado y al día todo lo que usa el orquestador.
#
#   irm https://raw.githubusercontent.com/Labcron-x/orquestador-labcron/main/instalar.ps1 | iex
#   (o doble clic en Instalar-Labcron.cmd)
#
# Sin opciones: instala los programas que faltan. Se puede correr las veces que haga falta.
#   -Revisar     solo muestra qué falta (✗) y qué tiene versión nueva (↑); no instala ni cambia nada.
#   -Actualizar  solo actualiza lo que ya está instalado (es lo que abre el panel al elegir "Actualizar").
#   -Reparar      instala lo que falta y reinstala el router desde cero conservando tu cuenta, tus keys y tu base.
#   -Desinstalar  pide confirmación, respalda tu cuenta, tus keys y tu base, y quita Labcron.
# Nunca pide contraseñas ni keys: las cuentas y las keys se cargan en el panel y en cada programa.
param(
  [switch]$Revisar,
  [switch]$Actualizar,
  [switch]$Reparar,
  [switch]$Desinstalar
)

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$script:Modo = 'instalar'
if ($Reparar) { $script:Modo = 'reparar' }
if ($Actualizar) { $script:Modo = 'actualizar' }
if ($Revisar) { $script:Modo = 'revisar' }
$script:Instala = $script:Modo -in @('instalar', 'reparar')
$script:Resultados = New-Object System.Collections.ArrayList
$script:Paso = 0
$script:Total = 11
if ($script:Modo -eq 'actualizar') { $script:Total = 8 }

$Casa = $env:USERPROFILE
$Orq = Join-Path $Casa '.claude\skills\orquestar-agentes'
$CodexBase = Join-Path $Casa '.codex'
if ($env:CODEX_HOME) { $CodexBase = $env:CODEX_HOME }
$OrqCodex = Join-Path $CodexBase 'skills\orquestar-codex'
$Router = Join-Path $Casa 'labcron-llmapi'
if ($env:LABCRON_LLM_DIR) { $Router = $env:LABCRON_LLM_DIR }
$Lanzador = Join-Path $Orq 'scripts\lanzador.ps1'
$Icono = Join-Path $Orq 'assets\labcron.ico'
$RepoOrq = 'https://github.com/Labcron-x/orquestador-labcron.git'
$RepoOrqCodex = 'https://github.com/Labcron-x/orquestar-codex.git'
$CliNpm = @(
  @{ Nombre = 'Codex'; Comando = 'codex'; Paquete = '@openai/codex'; Instalar = $true },
  @{ Nombre = 'OpenCode'; Comando = 'opencode'; Paquete = 'opencode-ai'; Instalar = $false },
  @{ Nombre = 'Gemini CLI'; Comando = 'gemini'; Paquete = '@google/gemini-cli'; Instalar = $false }
)

$log = Join-Path $env:TEMP 'labcron-instalar.log'

# ── Salida ─────────────────────────────────────────────────────────────
function Write-Paso {
  param([string]$Titulo)
  $script:Paso++
  Write-Host ''
  Write-Host ('Paso {0} de {1}: {2}' -f $script:Paso, $script:Total, $Titulo) -ForegroundColor Cyan
}

# Estados: ok (✓), hecho (✓ tras instalar o actualizar), nuevo (↑), falta (✗), no (—), panel (→).
function Add-Resultado {
  param([string]$Nombre, [string]$Estado, [string]$Nota = '')
  $simbolo = @{ ok = '✓'; hecho = '✓'; nuevo = '↑'; falta = '✗'; no = '—'; panel = '→' }[$Estado]
  $color = @{ ok = 'Green'; hecho = 'Green'; nuevo = 'Yellow'; falta = 'Red'; no = 'DarkGray'; panel = 'Cyan' }[$Estado]
  $texto = $Nombre
  if ($Nota) { $texto = $Nombre + ': ' + $Nota }
  Write-Host ('  {0} {1}' -f $simbolo, $texto) -ForegroundColor $color
  [void]$script:Resultados.Add([pscustomobject]@{ Nombre = $Nombre; Estado = $Estado; Nota = $Nota })
}

function Write-Progreso {
  param([string]$Texto)
  Write-Host ('  ↓ ' + $Texto) -ForegroundColor Yellow
}

# ── Utilidades ─────────────────────────────────────────────────────────
function Test-Comando {
  param([string]$Nombre)
  return [bool](Get-Command $Nombre -ErrorAction SilentlyContinue)
}

# Recarga PATH desde el registro para ver lo que acaba de instalar winget o npm.
function Update-Ruta {
  $partes = @()
  foreach ($origen in @('Machine', 'User')) {
    $valor = [Environment]::GetEnvironmentVariable('Path', $origen)
    if ($valor) { $partes += $valor.Split(';') }
  }
  $partes += $env:Path.Split(';')
  $env:Path = (($partes | Where-Object { $_ } | Select-Object -Unique) -join ';')
}

function Invoke-Winget {
  param([string]$Accion, [string]$Id)
  & winget $Accion --id $Id -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
  Update-Ruta
}

# Git Bash: el bin\bash.exe de Git for Windows. Nunca System32\bash.exe, que es WSL.
function Get-GitBash {
  $candidatos = @()
  $git = Get-Command git -ErrorAction SilentlyContinue
  if ($git) {
    $dir = Split-Path $git.Source -Parent
    for ($i = 0; $i -lt 4; $i++) {
      $candidatos += (Join-Path $dir 'bin\bash.exe')
      $dir = Split-Path $dir -Parent
      if (-not $dir) { break }
    }
  }
  $candidatos += (Join-Path $env:ProgramFiles 'Git\bin\bash.exe')
  if (${env:ProgramFiles(x86)}) { $candidatos += (Join-Path ${env:ProgramFiles(x86)} 'Git\bin\bash.exe') }
  foreach ($c in $candidatos) {
    if ((Test-Path $c) -and ($c -notmatch '\\System32\\')) { return $c }
  }
  return $null
}

function Invoke-Bash {
  param([string]$Script, [string[]]$Argumentos = @())
  $script:SalidaBash = @()
  try {
    $bash = Get-GitBash
    if (-not $bash) { return $false }
    $script:SalidaBash = @(& $bash ($Script.Replace('\', '/')) @Argumentos 2>&1 | ForEach-Object {
      $linea = [string]$_
      if ($linea -cmatch '^PROGRESO (\d{1,3}) (.+)$') {
        Write-Progress -Activity 'Router Labcron LLM' -Status $Matches[2] -PercentComplete ([int]$Matches[1])
      } else {
        Write-Host $linea
        $linea -replace '\x1b\[[0-9;]*m', ''
      }
    })
    return ($LASTEXITCODE -eq 0)
  } finally {
    Write-Progress -Activity 'Router Labcron LLM' -Completed
  }
}

function Get-RutaDesinstalar {
  param([string]$Ruta)
  if ([string]::IsNullOrWhiteSpace($Ruta)) { throw 'Ruta vacía.' }
  $absoluta = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Ruta).TrimEnd('\', '/')
  $raiz = [IO.Path]::GetPathRoot($absoluta + '\').TrimEnd('\', '/')
  $perfil = [IO.Path]::GetFullPath($Casa).TrimEnd('\', '/')
  if (-not $absoluta -or $absoluta -eq $raiz -or
      ($perfil + '\').StartsWith($absoluta + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw "Ruta insegura: $Ruta"
  }
  # Una unión o un enlace en una carpeta antecesora puede apuntar a datos ajenos.
  $padre = Split-Path $absoluta -Parent
  while ($padre -and $padre.TrimEnd('\', '/') -ne $raiz) {
    $item = Get-Item -LiteralPath $padre -Force -ErrorAction SilentlyContinue
    if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
      throw "La ruta atraviesa un enlace: $padre"
    }
    $padre = Split-Path $padre -Parent
  }
  return $absoluta
}

function Remove-RutaDesinstalar {
  param([string]$Ruta, [switch]$Carpeta)
  $Ruta = Get-RutaDesinstalar $Ruta
  try { $item = Get-Item -LiteralPath $Ruta -Force -ErrorAction Stop }
  catch [System.Management.Automation.ItemNotFoundException] { return 'ya no existe' }
  if ([bool]$item.PSIsContainer -ne [bool]$Carpeta) { throw "Tipo de archivo inesperado: $Ruta" }
  if ($Carpeta -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    [IO.Directory]::Delete($Ruta)
  } else {
    Remove-Item -LiteralPath $Ruta -Recurse:$Carpeta -Force -ErrorAction Stop
  }
  return 'borrado'
}

function Invoke-Desinstalar {
  Write-Host 'Se respaldan la cuenta, las keys, la base del router, la configuración personal y las consultas disponibles en tu carpeta de usuario.'
  Write-Host 'Se quitan el router, los modelos y el motor local, el Node portátil de Labcron, sus comandos, sus skills y sus accesos. Se conservan Git, Node.js y los agentes.'
  if ((Read-Host 'Escribe SI para desinstalar') -cne 'SI') {
    Write-Host 'Desinstalación cancelada.'
    return 0
  }

  $respaldo = ''
  $manual = @()
  $config = Join-Path $Casa '.config\orquestar-agentes'
  $labcronSh = Join-Path $Orq 'scripts\labcron-llm.sh'
  $ok = $false
  $usoBash = $false
  if ((Get-GitBash) -and (Test-Path -LiteralPath $labcronSh -PathType Leaf)) {
    # Setup trae el subcomando para poder quitar instalaciones de versiones anteriores.
    if (-not (Select-String -LiteralPath $labcronSh -Pattern '^\s*desinstalar\)' -Quiet)) {
      $labcronSh = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'scripts\labcron-llm.sh' } else { '' }
    }
    if ($labcronSh -and (Test-Path -LiteralPath $labcronSh -PathType Leaf) -and
        (Select-String -LiteralPath $labcronSh -Pattern '^\s*desinstalar\)' -Quiet)) {
      $usoBash = $true
      $perfilAnterior = $env:LABCRON_PERFIL_DESINSTALAR
      try {
        $env:LABCRON_PERFIL_DESINSTALAR = $Casa
        $ok = Invoke-Bash $labcronSh @('desinstalar')
      } finally { $env:LABCRON_PERFIL_DESINSTALAR = $perfilAnterior }
      $respaldo = $script:SalidaBash | Where-Object { $_ -clike 'Respaldo: *' } | Select-Object -Last 1
      $manual = @($script:SalidaBash | Where-Object { $_ -clike 'quítalo a mano: *' })
      if (-not $respaldo) { $ok = $false }
      if (-not $ok) { Add-Resultado 'Desinstalación con Git Bash' 'falta' 'revisa el resultado del subcomando' }
    }
  }
  if (-not $usoBash) {
    Write-Host 'No está disponible el subcomando en Git Bash. Se aplica la limpieza mínima en PowerShell.'
    $pendientes = [ordered]@{
      '.labcron' = 'motor local, modelos y consultas'
      '.labcron-node' = 'Node portátil del router'
      '.config\opencode\opencode.json' = 'provider.labcron, MCP y reglas permission.bash agregadas'
      '.config\opencode\opencode.jsonc' = 'provider.labcron, MCP y reglas permission.bash agregadas'
      '.config\opencode\skills\documentos\SKILL.md' = 'skill documentos'
      '.gemini\settings.json' = 'MCP agregados por el orquestador'
      '.gemini\config\mcp_config.json' = 'MCP agregados por el orquestador'
      '.gemini\antigravity-cli\settings.json' = 'reglas permissions.allow y permissions.deny agregadas'
      '.gemini\config\skills\documentos\SKILL.md' = 'skill documentos'
      '.claude.json' = 'MCP chrome-devtools'
      '.claude\CLAUDE.md' = 'línea de orquestar-agentes'
      '.claude\skills\crear-noticias' = 'skill con marca .origen-orquestador'
      '.claude\skills\disenar-posts' = 'skill con marca .origen-orquestador'
      '.claude\skills\disenar-videos' = 'skill con marca .origen-orquestador'
    }
    foreach ($relativa in $pendientes.Keys) {
      $ruta = Join-Path $Casa $relativa
      if (Test-Path -LiteralPath $ruta) { $manual += "quítalo a mano: $ruta → $($pendientes[$relativa])" }
    }
    $toml = Join-Path $CodexBase 'config.toml'
    if (Test-Path -LiteralPath $toml) { $manual += "quítalo a mano: $toml → MCP agregados por el orquestador" }
    $manual += 'quítalo a mano: prefijo global de npm → claude-labcron y claude-labcron.cmd, si apuntan a la skill'
    try {
      $rutaRouter = Get-RutaDesinstalar $Router
      foreach ($protegida in @((Join-Path $Casa 'proyectos'), (Join-Path $Casa '.claude'),
                              (Join-Path $Casa '.config'), (Join-Path $Casa '.gemini'),
                              (Join-Path $Casa '.codex'), (Join-Path $Casa '.labcron'),
                              (Join-Path $Casa '.labcron-node'), $CodexBase)) {
        $limite = [IO.Path]::GetFullPath($protegida).TrimEnd('\', '/') + '\'
        if (($rutaRouter + '\').StartsWith($limite, [StringComparison]::OrdinalIgnoreCase) -or
            $limite.StartsWith($rutaRouter + '\', [StringComparison]::OrdinalIgnoreCase)) {
          throw "Ruta del router insegura: $rutaRouter"
        }
      }
      $item = Get-Item -LiteralPath $rutaRouter -Force -ErrorAction SilentlyContinue
      if ($item -and (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
          -not (Test-Path -LiteralPath (Join-Path $rutaRouter '.git')) -or
          -not (Test-Path -LiteralPath (Join-Path $rutaRouter 'package.json') -PathType Leaf))) {
        throw "No pude identificar el router en $rutaRouter. Comprueba que sea su carpeta y que tenga .git y package.json."
      }
      foreach ($conexion in @(Get-NetTCPConnection -LocalPort 3001 -State Listen -ErrorAction SilentlyContinue)) {
        $proceso = Get-Process -Id $conexion.OwningProcess -ErrorAction SilentlyContinue
        if ($proceso -and $proceso.ProcessName -eq 'node') {
          Stop-Process -InputObject $proceso -Force -ErrorAction Stop
          if (-not $proceso.WaitForExit(5000)) { throw 'No pude detener Node en el puerto 3001.' }
        }
      }
      $carpetaRespaldo = Join-Path $Casa ('Labcron-respaldo-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
      New-Item -ItemType Directory -Path $carpetaRespaldo -ErrorAction Stop | Out-Null
      New-Item -ItemType Directory -Path (Join-Path $carpetaRespaldo 'router') -ErrorAction Stop | Out-Null
      $copias = [ordered]@{
        'router\.env' = Join-Path $rutaRouter '.env'
        'router\data' = Join-Path $rutaRouter 'server\data'
        'config' = Join-Path $config 'config'
        'consultas' = Join-Path $Casa '.labcron\consultas'
      }
      if ($env:ORQ_CONFIG -and $env:ORQ_CONFIG -ne $copias['config']) {
        $copias['config-predeterminada'] = $copias['config']
        $copias['config'] = $env:ORQ_CONFIG
      }
      foreach ($destino in $copias.Keys) {
        if (Test-Path -LiteralPath $copias[$destino] -ErrorAction Stop) {
          Copy-Item -LiteralPath $copias[$destino] -Destination (Join-Path $carpetaRespaldo $destino) -Recurse -Force -ErrorAction Stop
        }
      }
      $respaldo = "Respaldo: $carpetaRespaldo"
      Write-Host 'Para restaurar, vuelve a instalar y deja el router apagado. Copia router/.env y router/data a ~/labcron-llmapi/.env y ~/labcron-llmapi/server/data, respectivamente, y arranca el router.'
      Write-Host 'Guarda .env y data juntos: .env contiene la clave que descifra las keys de la base.'
      Add-Resultado 'Router Labcron LLM' 'hecho' (Remove-RutaDesinstalar $rutaRouter -Carpeta)
      $ok = $true
    } catch {
      Add-Resultado 'Router Labcron LLM o respaldo' 'falta' $_.Exception.Message
    }
  }

  if ($ok) {
    $carpetas = [ordered]@{ 'Skill orquestar-agentes' = $Orq; 'Skill orq-code' = $OrqCodex; 'Configuración personal' = $config }
    $archivos = [ordered]@{ 'Registro del instalador' = $log }
    foreach ($ubicacion in @('Desktop', 'Programs')) {
      $destino = [Environment]::GetFolderPath($ubicacion)
      if ($destino) { $archivos["Labcron.lnk ($ubicacion)"] = Join-Path $destino 'Labcron.lnk' }
    }
    foreach ($nombre in @($carpetas.Keys) + @($archivos.Keys)) {
      try {
        if ($carpetas.Contains($nombre)) { $estado = Remove-RutaDesinstalar $carpetas[$nombre] -Carpeta }
        else { $estado = Remove-RutaDesinstalar $archivos[$nombre] }
        Add-Resultado $nombre 'hecho' $estado
      } catch { Add-Resultado $nombre 'falta' $_.Exception.Message }
    }
  } else {
    Add-Resultado 'Limpieza de accesos, skills y configuración personal' 'falta' 'requiere completar el respaldo y la limpieza del router'
  }

  Write-Host ''
  Write-Host 'Resumen de desinstalación' -ForegroundColor Cyan
  foreach ($linea in $script:SalidaBash) {
    if ($linea -match '^[✓✗] ') { Write-Host "  $linea" }
  }
  foreach ($resultado in $script:Resultados) {
    $simbolo = if ($resultado.Estado -eq 'falta') { '✗' } else { '✓' }
    Write-Host ('  {0} {1}: {2}' -f $simbolo, $resultado.Nombre, $resultado.Nota)
  }
  if ($respaldo) { Write-Host $respaldo }
  else { Write-Host '✗ Sin respaldo completo.' }
  foreach ($linea in $manual) { Write-Host $linea }
  if (-not $ok -or ($script:Resultados | Where-Object { $_.Estado -eq 'falta' })) { return 1 }
  return 0
}

function Get-MotivoBash {
  $motivo = ''
  $errorGenerico = ''
  $bloqueNpm = $false
  foreach ($linea in $script:SalidaBash) {
    $linea = $linea.Trim()
    if ($linea -cmatch '^npm error(?:\s|$)') {
      if (-not $bloqueNpm -and $linea -notmatch '^npm error\s+(A complete log|Log files were not written)\b') {
        $motivo = $linea
      }
      $bloqueNpm = $true
      continue
    }
    $bloqueNpm = $false
    # instalar.sh imprime este recordatorio también después de un error del router.
    if ($linea -ceq 'Falta solo iniciar sesión una vez en cada CLI que vayas a usar (en tu terminal):') { continue }
    if ($linea -cmatch '^(Falta |No pude|Falló|El puerto|fatal:|La compilación)') { $motivo = $linea }
    elseif ($linea -cmatch '^ERROR') { $errorGenerico = $linea }
  }
  if (-not $motivo) { $motivo = $errorGenerico }
  return $motivo.Substring(0, [Math]::Min(160, $motivo.Length))
}

# Paquetes npm globales con versión nueva (npm outdated -g). Devuelve un objeto con una propiedad por paquete.
function Get-NpmViejos {
  if (-not (Test-Comando 'npm')) { return $null }
  $json = ((& npm outdated -g --json 2>$null) | Out-String).Trim()
  if (-not $json) { return $null }
  try { return ($json | ConvertFrom-Json) } catch { return $null }
}

# Cuántos commits le faltan a un repo respecto de su rama remota. -1 si no se puede saber.
function Get-Atraso {
  param([string]$Ruta)
  if (-not (Test-Path (Join-Path $Ruta '.git'))) { return -1 }
  & git -C $Ruta fetch -q 2>$null | Out-Null
  $n = ((& git -C $Ruta rev-list --count 'HEAD..@{u}' 2>$null) | Out-String).Trim()
  if ($LASTEXITCODE -ne 0 -or -not $n) { return -1 }
  return [int]$n
}

# Clona si falta y respalda la copia completa si no se puede actualizar.
function Sync-Repo {
  param([string]$Nombre, [string]$Ruta, [string]$Url)
  $existe = Test-Path -LiteralPath $Ruta
  if (-not $existe -and -not $script:Instala) {
    if ($script:Modo -eq 'revisar') { Add-Resultado $Nombre 'falta' 'lo instala este instalador' } else { Add-Resultado $Nombre 'no' 'no instalada' }
    return $false
  }
  $reintento = 'git clone ' + $Url + ' "' + $Ruta + '"'
  if (-not (Test-Comando 'git')) { Add-Resultado $Nombre 'falta' 'primero hace falta Git'; return $false }

  $respaldo = $null
  if ($existe) {
    $vieja = -not (Test-Path -LiteralPath (Join-Path $Ruta '.git'))
    if (-not $vieja) {
      $origin = ((& git -C $Ruta remote get-url origin 2>$null) | Out-String).Trim()
      $vieja = $LASTEXITCODE -ne 0 -or ($origin -replace '\.git$') -ne ($Url -replace '\.git$')
    }
    if (-not $vieja) {
      $cambios = & git --no-optional-locks -C $Ruta status --porcelain --untracked-files=no 2>$null
      $vieja = $LASTEXITCODE -ne 0 -or [bool]$cambios
    }
    if (-not $vieja) {
      if ($script:Modo -eq 'revisar') {
        # Usa las referencias locales para no modificar el repositorio en la revisión.
        $distancia = ((& git -C $Ruta rev-list --left-right --count 'HEAD...@{u}' 2>$null) | Out-String).Trim()
        if ($LASTEXITCODE -eq 0) {
          $adelanto, $atraso = $distancia -split '\s+'
          if ([int]$adelanto -eq 0 -or [int]$atraso -eq 0) {
            if ([int]$atraso -gt 0) { Add-Resultado $Nombre 'nuevo' ('{0} cambios nuevos' -f $atraso) }
            else { Add-Resultado $Nombre 'ok' 'al día' }
            return $true
          }
        }
      } else {
        $revisiones = & git -C $Ruta rev-parse HEAD '@{u}' 2>$null
        if ($LASTEXITCODE -eq 0) {
          & git -C $Ruta pull -q --ff-only | Out-Host
          if ($LASTEXITCODE -eq 0) {
            $atraso = & git -C $Ruta rev-list --count ($revisiones[0] + '..HEAD')
            if ($atraso -eq '0') { Add-Resultado $Nombre 'ok' 'al día' }
            elseif ($atraso) { Add-Resultado $Nombre 'hecho' ('actualizada ({0} cambios)' -f $atraso) }
            else { Add-Resultado $Nombre 'hecho' 'actualizada' }
            return $true
          }
        }
      }
    }
    if ($script:Modo -eq 'revisar') {
      Add-Resultado $Nombre 'nuevo' 'copia vieja: el instalador la reemplaza'
      return $false
    }

    $reintento = if ($PSCommandPath) { '& "' + $PSCommandPath + '"' }
      else { "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Labcron-x/orquestador-labcron/main/instalar.ps1)))" }
    if ($script:Modo -eq 'actualizar') { $reintento += ' -Actualizar' }
    if ($script:Modo -eq 'reparar') { $reintento += ' -Reparar' }
    $dirRespaldos = Join-Path $Casa '.labcron-respaldos'
    $respaldo = Join-Path $dirRespaldos ('{0}-{1}' -f (Split-Path $Ruta -Leaf), (Get-Date -Format 'yyyyMMdd-HHmmss'))
    try {
      New-Item -ItemType Directory -Path $dirRespaldos -Force -ErrorAction Stop | Out-Null
      [IO.Directory]::Move($Ruta, $respaldo)
    } catch {
      Add-Resultado $Nombre 'falta' ('no se pudo mover al respaldo: ' + $_.Exception.Message + '; reintenta: ' + $reintento)
      return $false
    }
  }

  try {
    Write-Progreso ('clonando ' + $Url)
    New-Item -ItemType Directory -Path (Split-Path $Ruta -Parent) -Force -ErrorAction Stop | Out-Null
    & git clone -q $Url $Ruta | Out-Host
    if ($LASTEXITCODE -ne 0) { throw ('git clone falló (código {0})' -f $LASTEXITCODE) }
  } catch {
    $motivo = $_.Exception.Message
    if ($respaldo) {
      try { [IO.Directory]::Move($respaldo, $Ruta) }
      catch { $motivo += '; no se pudo devolver la copia, sigue en ' + $respaldo + ': ' + $_.Exception.Message }
    }
    Add-Resultado $Nombre 'falta' ($motivo + '; reintenta: ' + $reintento)
    return $false
  }
  if ($respaldo) { Add-Resultado $Nombre 'hecho' "reemplazada: la copia anterior no se podía actualizar (respaldo en $respaldo)" }
  else { Add-Resultado $Nombre 'hecho' 'instalada' }
  return $true
}

# Programa que se instala con winget solo si falta en modo instalar.
function Sync-Winget {
  param([string]$Nombre, [string]$Id, [scriptblock]$Presente)
  if (-not (& $Presente)) {
    if ($script:Modo -eq 'actualizar') { Add-Resultado $Nombre 'no' 'no instalado'; return }
    if ($script:Modo -eq 'revisar') { Add-Resultado $Nombre 'falta' ('se instala con: winget install --id ' + $Id + ' -e'); return }
    if (-not (Test-Comando 'winget')) { Add-Resultado $Nombre 'falta' 'primero hace falta winget (paso 1)'; return }
    Write-Progreso ('instalando ' + $Nombre + ' con winget...')
    Invoke-Winget 'install' $Id
    if (& $Presente) { Add-Resultado $Nombre 'hecho' 'instalado' } else { Add-Resultado $Nombre 'falta' ('no se pudo instalar; reintenta: winget install --id ' + $Id + ' -e') }
    return
  }
  Add-Resultado $Nombre 'ok' 'ya instalado; no se toca'
}

# ── Pasos ──────────────────────────────────────────────────────────────
if ($Desinstalar) {
  $script:SalidaBash = @()
  exit (Invoke-Desinstalar)
}
$env:LABCRON_SIN_PANEL = '1'
try { Start-Transcript -Path $log -Append -Force | Out-Null } catch {}

if ($script:Modo -ne 'actualizar') {
  Write-Paso 'winget (Instalador de aplicación)'
  if (Test-Comando 'winget') {
    Add-Resultado 'winget' 'ok'
  } else {
    Add-Resultado 'winget' 'falta' 'instala "Instalador de aplicación" desde Microsoft Store y vuelve a correr este instalador'
    if ($script:Instala) { try { Start-Process 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1' } catch {} }
  }
}

Write-Paso 'Git for Windows (incluye Git Bash)'
Sync-Winget 'Git for Windows' 'Git.Git' { (Test-Comando 'git') -and [bool](Get-GitBash) }

Write-Paso 'Node.js LTS (para los programas que se instalan con npm)'
$versionNode = ''
$script:NodeMayor = $null
if (Test-Comando 'node') { $versionNode = ((& node -v 2>$null) | Out-String).Trim() }
if ($versionNode -match '^v?([0-9]+)\.') { $script:NodeMayor = [int]$Matches[1] }
$nodeAntiguo = ($null -ne $script:NodeMayor) -and ($script:NodeMayor -lt 20)
if ($nodeAntiguo) {
  Add-Resultado 'Node.js' 'falta' ('tienes Node {0}; Codex, OpenCode y Gemini CLI necesitan 20 o más. No lo cambiamos para no afectar tus proyectos: actualízalo tú y vuelve a correr el instalador' -f $versionNode)
} else {
  Sync-Winget 'Node.js' 'OpenJS.NodeJS.LTS' { Test-Comando 'node' }
}

Write-Paso 'Claude Code'
if (-not (Test-Comando 'claude')) {
  if ($script:Modo -eq 'actualizar') { Add-Resultado 'Claude Code' 'no' 'no instalado' }
  elseif ($script:Modo -eq 'revisar') { Add-Resultado 'Claude Code' 'falta' 'se instala con: irm https://claude.ai/install.ps1 | iex' }
  else {
    Write-Progreso 'instalando con el instalador oficial...'
    try {
      [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
      Invoke-Expression (Invoke-RestMethod 'https://claude.ai/install.ps1')
    } catch { Write-Host ('  ' + $_.Exception.Message) }
    Update-Ruta
    $local = Join-Path $Casa '.local\bin'
    if ((-not (Test-Comando 'claude')) -and (Test-Path (Join-Path $local 'claude.exe'))) { $env:Path = $local + ';' + $env:Path }
    if (Test-Comando 'claude') { Add-Resultado 'Claude Code' 'hecho' 'instalado' } else { Add-Resultado 'Claude Code' 'falta' 'no se pudo instalar; reintenta: irm https://claude.ai/install.ps1 | iex' }
  }
} elseif ($script:Instala) {
  Add-Resultado 'Claude Code' 'ok' 'ya instalado'
} elseif ($script:Modo -eq 'revisar') {
  Add-Resultado 'Claude Code' 'ok' 'se actualiza con: claude update'
} else {
  Write-Progreso 'claude update'
  & claude update
  if ($LASTEXITCODE -eq 0) { Add-Resultado 'Claude Code' 'ok' 'al día' } else { Add-Resultado 'Claude Code' 'falta' 'claude update falló; reintenta: claude update' }
}

Write-Paso 'Codex, OpenCode y Gemini CLI (npm)'
$viejos = $null
if (-not $script:Instala) { $viejos = Get-NpmViejos }
foreach ($cli in $CliNpm) {
  $nombre = $cli.Nombre
  if (-not (Test-Comando $cli.Comando)) {
    if ($nodeAntiguo) { Add-Resultado $nombre 'falta' 'necesita Node 20 o más (ver paso de Node)'; continue }
    if ($script:Modo -eq 'actualizar') { Add-Resultado $nombre 'no' 'no instalado'; continue }
    if (-not $cli.Instalar) { Add-Resultado $nombre 'no' 'lo instala el orquestador (paso 6)'; continue }
    if ($script:Modo -eq 'revisar') { Add-Resultado $nombre 'falta' ('se instala con: npm i -g ' + $cli.Paquete); continue }
    if (-not (Test-Comando 'npm')) { Add-Resultado $nombre 'falta' 'primero hace falta Node.js'; continue }
    Write-Progreso ('npm i -g ' + $cli.Paquete)
    & npm i -g $cli.Paquete --loglevel=error
    Update-Ruta
    if (Test-Comando $cli.Comando) { Add-Resultado $nombre 'hecho' 'instalado' } else { Add-Resultado $nombre 'falta' ('no se pudo instalar; reintenta: npm i -g ' + $cli.Paquete) }
    continue
  }
  if ($script:Instala) { Add-Resultado $nombre 'ok' 'ya instalado'; continue }
  $info = $null
  if ($viejos) { $info = $viejos.PSObject.Properties[$cli.Paquete] }
  if (-not $info) { Add-Resultado $nombre 'ok' 'al día'; continue }
  $version = '{0} → {1}' -f $info.Value.current, $info.Value.latest
  if ($script:Modo -eq 'revisar') { Add-Resultado $nombre 'nuevo' $version; continue }
  if ($nodeAntiguo) { Add-Resultado $nombre 'falta' 'necesita Node 20 o más (ver paso de Node)'; continue }
  Write-Progreso ('npm i -g ' + $cli.Paquete + '@latest')
  & npm i -g ($cli.Paquete + '@latest') --loglevel=error
  if ($LASTEXITCODE -eq 0) { Add-Resultado $nombre 'hecho' ('actualizado ' + $version) } else { Add-Resultado $nombre 'falta' ('reintenta: npm i -g ' + $cli.Paquete + '@latest') }
}

Write-Paso 'Orquestador (skill de Claude)'
$hayOrq = Sync-Repo 'Skill orquestador' $Orq $RepoOrq
$falloConfigOrq = $false
if ($hayOrq -and ($script:Modo -ne 'revisar')) {
  if ($script:Instala) {
    Write-Progreso 'bash instalar.sh: agentes, MCP y router Labcron LLM (unos minutos)...'
    $repararAnterior = $env:LABCRON_LLM_REPARAR
    try {
      if ($script:Modo -eq 'reparar') { $env:LABCRON_LLM_REPARAR = '1' }
      $ok = Invoke-Bash (Join-Path $Orq 'instalar.sh') @('--agentes', 'opencode gemini-cli codex')
    } finally {
      $env:LABCRON_LLM_REPARAR = $repararAnterior
    }
    if ($ok) { Add-Resultado 'Configuración del orquestador' 'hecho' }
    else {
      $falloConfigOrq = $true
      $comando = 'bash ~/.claude/skills/orquestar-agentes/instalar.sh --agentes "opencode gemini-cli codex"'
      $motivo = Get-MotivoBash
      $nota = if ($motivo) { "$motivo · reintenta: $comando" } else { "reintenta en Git Bash: $comando" }
      Add-Resultado 'Configuración del orquestador' 'falta' $nota
    }
  } else {
    $ok = Invoke-Bash (Join-Path $Orq 'scripts\actualizar.sh')
    if ($ok) { Add-Resultado 'Configuración del orquestador' 'hecho' 'MCP al día' } else { Add-Resultado 'Configuración del orquestador' 'falta' 'reintenta en Git Bash: bash ~/.claude/skills/orquestar-agentes/scripts/actualizar.sh' }
  }
}

Write-Paso 'orq-code (skill orquestar-codex)'
$hayOrqCodex = Sync-Repo 'Skill orq-code' $OrqCodex $RepoOrqCodex
if ($hayOrqCodex -and $script:Instala) {
  $ok = Invoke-Bash (Join-Path $OrqCodex 'instalar.sh')
  if ($ok) { Add-Resultado 'Configuración de orq-code' 'hecho' }
  else {
    $comando = 'bash ~/.codex/skills/orquestar-codex/instalar.sh'
    $motivo = Get-MotivoBash
    $nota = if ($motivo) { "$motivo · reintenta: $comando" } else { "reintenta en Git Bash: $comando" }
    Add-Resultado 'Configuración de orq-code' 'falta' $nota
  }
}

Write-Paso 'Router Labcron LLM'
$labcronSh = Join-Path $Orq 'scripts\labcron-llm.sh'
if (-not (Test-Path (Join-Path $Router '.git'))) {
  if ($script:Modo -eq 'actualizar') { Add-Resultado 'Router Labcron LLM' 'no' 'no instalado' }
  elseif ($script:Instala -and $falloConfigOrq) { Add-Resultado 'Router Labcron LLM' 'falta' 'no se instaló porque falló la configuración del orquestador (ver arriba)' }
  else { Add-Resultado 'Router Labcron LLM' 'falta' 'lo instala el orquestador (paso 6)' }
} else {
  $atraso = Get-Atraso $Router
  if ($atraso -le 0) {
    $marca = Join-Path $Router 'node_modules\.labcron-compilado'
    $headRouter = & git -C $Router rev-parse HEAD 2>$null
    $compilado = ($LASTEXITCODE -eq 0 -and
      (Test-Path -LiteralPath $marca -PathType Leaf) -and
      $headRouter -ceq ([string](Get-Content -LiteralPath $marca -Raw -ErrorAction SilentlyContinue)).TrimEnd([char[]]"`r`n") -and
      (Test-Path -LiteralPath (Join-Path $Router 'server\dist\index.js') -PathType Leaf) -and
      (Test-Path -LiteralPath (Join-Path $Router 'client\dist\index.html') -PathType Leaf))
    if ($compilado) { Add-Resultado 'Router Labcron LLM' 'ok' 'al día' }
    elseif ($script:Modo -eq 'actualizar' -and $hayOrq) {
      Write-Progreso 'labcron-llm.sh actualizar: el código está al día pero falta compilarlo; compila y reinicia el router...'
      $ok = Invoke-Bash $labcronSh @('actualizar')
      if ($ok) { Add-Resultado 'Router Labcron LLM' 'hecho' 'recompilado y reiniciado' }
      else {
        $comando = 'bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh actualizar'
        $motivo = Get-MotivoBash
        $nota = if ($motivo) { "$motivo · reintenta: $comando" } else { "reintenta en Git Bash: $comando" }
        Add-Resultado 'Router Labcron LLM' 'falta' $nota
      }
    }
    else { Add-Resultado 'Router Labcron LLM' 'falta' 'no quedó compilado · usa Reparar' }
  }
  elseif ($script:Modo -eq 'revisar') { Add-Resultado 'Router Labcron LLM' 'nuevo' ('{0} cambios nuevos' -f $atraso) }
  elseif (-not $hayOrq) { Add-Resultado 'Router Labcron LLM' 'falta' 'primero repara la skill del orquestador (ver arriba)' }
  else {
    Write-Progreso 'labcron-llm.sh actualizar: baja, compila y reinicia el router (unos minutos)...'
    $ok = Invoke-Bash $labcronSh @('actualizar')
    if ($ok) { Add-Resultado 'Router Labcron LLM' 'hecho' ('actualizado ({0} cambios)' -f $atraso) }
    else {
      $comando = 'bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh actualizar'
      $motivo = Get-MotivoBash
      $nota = if ($motivo) { "$motivo · reintenta: $comando" } else { "reintenta en Git Bash: $comando" }
      Add-Resultado 'Router Labcron LLM' 'falta' $nota
    }
  }
}

if ($script:Modo -ne 'actualizar') {
  Write-Paso 'Carpeta de proyectos'
  $proyectos = Join-Path $Casa 'proyectos'
  if (Test-Path $proyectos) { Add-Resultado 'Carpeta ~\proyectos' 'ok' }
  elseif ($script:Modo -eq 'revisar') { Add-Resultado 'Carpeta ~\proyectos' 'falta' 'la crea este instalador' }
  else {
    New-Item -ItemType Directory -Path $proyectos -Force | Out-Null
    Add-Resultado 'Carpeta ~\proyectos' 'hecho' 'creada; pon ahí tus proyectos'
  }

  Write-Paso 'Ícono "Labcron" (Escritorio y menú Inicio)'
  $accesos = @(
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Labcron.lnk'),
    (Join-Path ([Environment]::GetFolderPath('Programs')) 'Labcron.lnk')
  )
  if ($script:Modo -eq 'revisar') {
    if (($accesos | Where-Object { -not (Test-Path $_) }).Count -eq 0) { Add-Resultado 'Ícono Labcron' 'ok' }
    else { Add-Resultado 'Ícono Labcron' 'falta' 'lo crea este instalador' }
  } elseif (-not (Test-Path $Lanzador)) {
    Add-Resultado 'Ícono Labcron' 'falta' 'falta el orquestador (paso 6)'
  } else {
    try {
      $shell = New-Object -ComObject WScript.Shell
      foreach ($lnk in $accesos) {
        $acceso = $shell.CreateShortcut($lnk)
        $acceso.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $acceso.Arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $Lanzador + '"'
        $acceso.WorkingDirectory = $Casa
        if (Test-Path $Icono) { $acceso.IconLocation = $Icono + ',0' }
        $acceso.Description = 'Labcron: abre Claude, Codex y el router Labcron LLM'
        $acceso.Save()
      }
      Add-Resultado 'Ícono Labcron' 'hecho' 'en el Escritorio y en el menú Inicio'
    } catch {
      Add-Resultado 'Ícono Labcron' 'falta' ('no se pudo crear: ' + $_.Exception.Message)
    }
  }
}

# Clave unificada de Labcron LLM: si ya está lista (instalación anterior), no se vuelve a pedir.
$labcronKeyLista = $false
if (($script:Modo -ne 'actualizar') -and $hayOrq -and (Test-Path $labcronSh) -and (Get-GitBash)) {
  $null = Invoke-Bash $labcronSh @('lista')
  $codigoLista = $LASTEXITCODE
  if ($codigoLista -eq 0) { $labcronKeyLista = $true; Add-Resultado 'Clave de Labcron LLM' 'ok' 'lista' }
  elseif ($codigoLista -eq 1) { Add-Resultado 'Clave de Labcron LLM' 'panel' 'se guarda sola al entrar al panel' }
  elseif ($codigoLista -eq 2) { Add-Resultado 'Clave de Labcron LLM' 'falta' 'clave guardada; arranca el router con labcron-llm.sh iniciar' }
  elseif ($codigoLista -eq 3) { Add-Resultado 'Clave de Labcron LLM' 'panel' 'vuelve a guardarla desde el panel' }
  elseif ($codigoLista -eq 4) { Add-Resultado 'Clave de Labcron LLM' 'panel' 'agrega keys gratis de proveedores en el panel (Keys)' }
}

Write-Paso 'Resumen'
foreach ($r in $script:Resultados) {
  $simbolo = @{ ok = '✓'; hecho = '✓'; nuevo = '↑'; falta = '✗'; no = '—'; panel = '→' }[$r.Estado]
  $color = @{ ok = 'Green'; hecho = 'Green'; nuevo = 'Yellow'; falta = 'Red'; no = 'DarkGray'; panel = 'Cyan' }[$r.Estado]
  $texto = $r.Nombre
  if ($r.Estado -in @('falta', 'panel') -and $r.Nota) { $texto = $r.Nombre + ': ' + $r.Nota }
  Write-Host ('  {0} {1}' -f $simbolo, $texto) -ForegroundColor $color
}
$fallas = @($script:Resultados | Where-Object { $_.Estado -eq 'falta' }).Count
$nuevos = @($script:Resultados | Where-Object { $_.Estado -eq 'nuevo' }).Count

Write-Host ''
if ($script:Modo -eq 'revisar') {
  Write-Host 'Solo revisión: no se instaló ni se cambió nada.' -ForegroundColor Cyan
  if ($fallas -gt 0 -or $nuevos -gt 0) { Write-Host 'Para instalar lo que falta y actualizar todo, corre el instalador sin -Revisar.' }
} elseif ($script:Instala) {
  if ($labcronKeyLista) { Write-Host 'Labcron LLM ya tiene tu clave.' }
  Write-Host 'Se abre el panel Labcron: ahí ves lo que falta y lo completas con un clic (cuenta local, keys de proveedores, clave, sesión de Claude y de Codex).'
  Write-Host 'Después, el ícono Labcron del Escritorio vuelve a abrir el panel.'
  $pendientesPanel = @($script:Resultados | Where-Object { $_.Estado -eq 'panel' }).Count
  if ($pendientesPanel -gt 0) { Write-Host ('Se completan en el panel: {0}.' -f $pendientesPanel) -ForegroundColor Cyan }
  if (Test-Path $Lanzador) {
    try { Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $Lanzador + '"')) -WindowStyle Hidden } catch {}
  } else {
    $url = $env:LABCRON_URL
    if ([string]::IsNullOrWhiteSpace($url)) { $url = 'http://localhost:3001' }
    try { Start-Process ($url.TrimEnd('/') + '/inicio') } catch {}
  }
} else {
  Write-Host 'Actualización terminada. El panel se recarga solo cuando el router vuelve.' -ForegroundColor Cyan
}
if ($fallas -gt 0) { Write-Host ('Pendientes (✗): {0}. Corrige lo indicado y vuelve a correr el instalador.' -f $fallas) -ForegroundColor Red }
if ($script:Resultados | Where-Object { $_.Estado -eq 'falta' -and $_.Nombre -in @('Router Labcron LLM', 'Configuración del orquestador') }) {
  Write-Host 'Para reinstalar el router desde cero (conserva tu cuenta y tus keys): abre Labcron-Setup.exe y marca «Reparar», o corre Instalar-Labcron.cmd -Reparar'
}
Write-Host ('Registro: ' + $log) -ForegroundColor DarkGray

try { Stop-Transcript | Out-Null } catch {}
# Con -File, termina con el código; con irm | iex no se usa exit, para no cerrar la ventana de PowerShell.
if ($PSCommandPath) {
  if ($fallas -gt 0) { exit 1 } else { exit 0 }
}
