; ══════════════════════════════════════════════════════════════════════════
;  Inno Setup Script for Starting Point - Premium Educational Platform
; ══════════════════════════════════════════════════════════════════════════

#define MyAppName "Starting Point"
#define MyAppVersion "1.1.7"
#define MyAppPublisher "Ahmed Z. Kamal"
#define MyAppURL "https://startingpoint.com"
#define MyAppExeName "starting_point.exe"
#define MyAppIconName "logo.ico"

[Setup]
; AppId فريد لكل تطبيق لضمان التحديث الصحيح
AppId={{C7A58E1B-9FBD-4B2E-BA8C-D8F2A56B7D9C}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName={autopf}\{#MyAppName}
DisableProgramGroupPage=yes
; مسار الأيقونة (يجب أن يكون لديك ملف .ico)
SetupIconFile=..\..\assets\images\logo.ico
Compression=lzma
SolidCompression=yes
WizardStyle=modern
; لغة التثبيت (عربي وإنجليزي)
ShowLanguageDialog=yes

[Languages]
Name: "arabic"; MessagesFile: "compiler:Languages\Arabic.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; نقل جميع ملفات البناء من مجلد الـ Release
Source: "..\..\build\windows\x64\runner\Release\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; الأيقونة لاستخدامها في الاختصارات
Source: "..\..\assets\images\logo.ico"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\logo.ico"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon; IconFilename: "{app}\logo.ico"

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

[Registry]
; تسجيل البروتوكول للروابط العميقة (Deep Links)
Root: HKCU; Subkey: "Software\Classes\io.supabase.startingpoint"; ValueType: string; ValueName: ""; ValueData: "URL:Starting Point Protocol"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\io.supabase.startingpoint"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\io.supabase.startingpoint\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExeName}"" ""%1"""; Flags: uninsdeletekey
