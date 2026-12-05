# Lo que abre el ícono "Labcron": arranca el router Labcron LLM si está apagado y abre el panel en /inicio
# como aplicación (Edge --app; si no hay Edge, el navegador predeterminado).
$ErrorActionPreference = 'SilentlyContinue'

$url = $env:LABCRON_URL
if ([string]::IsNullOrWhiteSpace($url)) { $url = 'http://localhost:3001' }
$url = $url.TrimEnd('/')

$casa    = $env:USERPROFILE
$skill   = Join-Path $casa '.claude\skills\orquestar-agentes'
$labcronSh = Join-Path $skill 'scripts\labcron-llm.sh'

function Test-Router {
  try {
    Invoke-WebRequest "$url/v1/models" -UseBasicParsing -TimeoutSec 3 | Out-Null
    return $true
  } catch {
    if ($_.Exception.Response -ne $null) { return $true }
    return $false
  }
}

function Get-GitBash {
  # El bin\bash.exe de Git for Windows; nunca System32\bash.exe, que es WSL.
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

function Get-Edge {
  $rutas = @(
    (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe')
  )
  foreach ($p in $rutas) {
    if ($p -and (Test-Path $p)) { return $p }
  }
  return $null
}

if (-not (Test-Router)) {
  $bash = Get-GitBash
  if ($bash -and (Test-Path $labcronSh)) {
    $sh = $labcronSh.Replace('\', '/')
    Start-Process -FilePath $bash -ArgumentList @($sh, 'iniciar') -WindowStyle Hidden
  }
  $limite = (Get-Date).AddSeconds(90)
  while ((Get-Date) -lt $limite) {
    if (Test-Router) { break }
    Start-Sleep -Seconds 2
  }
  if (-not (Test-Router)) {
    $dirLog = $env:LABCRON_LLM_DIR
    if ([string]::IsNullOrWhiteSpace($dirLog)) { $dirLog = Join-Path $casa 'labcron-llmapi' }
    $registro = Join-Path $dirLog 'labcron.log'
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show(
      ("No pude arrancar el router Labcron LLM.`n`nRevisa el registro:`n" + $registro),
      'Labcron', 'OK', 'Error')
    exit 1
  }
}

$destino = "$url/inicio"
$edge = Get-Edge
if ($edge) {
  Start-Process -FilePath $edge -ArgumentList ("--app=" + $destino)
} else {
  Start-Process $destino
}
exit 0
