; Labcron Setup - Instalador que ejecuta instalar.ps1 y Instalar-Labcron.cmd
; Compilar: ISCC.exe /DAppVersion=1.6 instalador\Labcron-Setup.iss
; Resultado: instalador\Output\Labcron-Setup.exe
; Los releases los arma el workflow .github/workflows/instalador.yml al subir un tag instalador-vX.Y.

#ifndef AppVersion
  #define AppVersion "0.0"
#endif

[Setup]
AppName=Labcron
AppVersion={#AppVersion}
AppPublisher=Labcron
AppPublisherURL=https://github.com/Labcron-x/orquestador-labcron
VersionInfoVersion={#AppVersion}
VersionInfoProductVersion={#AppVersion}
VersionInfoDescription=Labcron Setup
CreateAppDir=no
Uninstallable=no
PrivilegesRequired=lowest
#if Ver >= EncodeVer(6,7,0)
; Inno 6.7+ activa RedirectionGuard y, con PrivilegesRequired=lowest, lo heredan los procesos de [Run]:
; Windows les bloquea atravesar junctions creadas sin privilegios (error 448, "UNKNOWN -4094" en Node).
; npm enlaza los workspaces del router con junctions (node_modules\labcron) y npm ci fallaba siempre.
RedirectionGuard=no
#endif
OutputDir=Output
OutputBaseFilename=Labcron-Setup
SetupIconFile=..\assets\labcron.ico
WizardStyle=modern
Compression=lzma2
SolidCompression=yes
ShowLanguageDialog=no
DisableWelcomePage=no
DisableReadyPage=yes
DisableFinishedPage=yes

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Messages]
es.WelcomeLabel2=Este asistente instala o actualiza Git, Node, Claude Code, Codex, las skills del orquestador y el router Labcron LLM.%n%nElige Reparar para reinstalar el router conservando tus datos o Desinstalar Labcron para quitarlos de la instalación y guardarlos en un respaldo.%n%nAl pulsar Siguiente se abre una ventana con el avance. Puedes volver a correrlo las veces que haga falta.

[Tasks]
Name: "normal"; Description: "Instalar o actualizar"; Flags: exclusive
Name: "reparar"; Description: "Reparar la instalación: reinstala el router desde cero (conserva tu cuenta, tus keys y tu base)"; Flags: exclusive unchecked
Name: "desinstalar"; Description: "Desinstalar Labcron: respalda tu cuenta, tus keys y tu base en tu carpeta de usuario y quita el router, las skills y el ícono (no quita Git, Node ni los agentes)"; Flags: exclusive unchecked

[Files]
Source: "..\instalar.ps1"; DestDir: "{tmp}"; Flags: ignoreversion deleteafterinstall
Source: "..\Instalar-Labcron.cmd"; DestDir: "{tmp}"; Flags: ignoreversion deleteafterinstall
Source: "..\scripts\labcron-llm.sh"; DestDir: "{tmp}\scripts"; Tasks: desinstalar; Flags: ignoreversion deleteafterinstall
Source: "..\scripts\comun.sh"; DestDir: "{tmp}\scripts"; Tasks: desinstalar; Flags: ignoreversion deleteafterinstall

[Run]
Filename: "{tmp}\Instalar-Labcron.cmd"; Parameters: "-Reparar"; Tasks: reparar; Flags: waituntilterminated; StatusMsg: "Reparando Labcron… sigue el avance en la ventana de consola"
Filename: "{tmp}\Instalar-Labcron.cmd"; Tasks: normal; Flags: waituntilterminated; StatusMsg: "Instalando Labcron… sigue el avance en la ventana de consola"
Filename: "{tmp}\Instalar-Labcron.cmd"; Parameters: "-Desinstalar"; Tasks: desinstalar; Flags: waituntilterminated; StatusMsg: "Desinstalando Labcron… confirma en la ventana de consola"
