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
es.WelcomeLabel2=Este asistente instala o actualiza Git, Node, Claude Code, Codex, las skills del orquestador y el router Labcron LLM.%n%nSi necesitas reinstalar el router desde cero conservando tus datos, marca Reparar.%n%nAl pulsar Siguiente se abre una ventana con el avance. Puedes volver a correrlo las veces que haga falta.

[Tasks]
Name: "reparar"; Description: "Reparar la instalación: reinstala el router desde cero (conserva tu cuenta, tus keys y tu base)"; Flags: unchecked

[Files]
Source: "..\instalar.ps1"; DestDir: "{tmp}"; Flags: ignoreversion deleteafterinstall
Source: "..\Instalar-Labcron.cmd"; DestDir: "{tmp}"; Flags: ignoreversion deleteafterinstall

[Run]
Filename: "{tmp}\Instalar-Labcron.cmd"; Parameters: "-Reparar"; Tasks: reparar; Flags: waituntilterminated; StatusMsg: "Reparando Labcron… sigue el avance en la ventana de consola"
Filename: "{tmp}\Instalar-Labcron.cmd"; Tasks: not reparar; Flags: waituntilterminated; StatusMsg: "Instalando Labcron… sigue el avance en la ventana de consola"
