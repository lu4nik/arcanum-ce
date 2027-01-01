; Installer of the lu4nik/arcanum-ce engine, the Ukrainian translation and the
; HD pack. Build with Inno Setup 7:  ISCC.exe arcanum-setup.iss
;
; It carries none of them: the newest releases are taken from GitHub and checked
; against the SHA-256 GitHub gives for each file. Archives lying next to the
; installer are used instead when their sums match.
;
; Everything it needs later is in <game>\arcanum-setup:
;   files.txt     files it put into the game folder
;   backup\       what these files replaced, put back on uninstall
;   versions.ini  what is installed

#define MyVersion "1.0"

[Setup]
#ifdef Test
; ISCC /DTest: no administrator rights, its own entry among the programs.
AppId=arcanum-setup-test
PrivilegesRequired=lowest
#else
AppId={{6E0E6C0B-7C0D-4B57-9B1B-6C0D5B6E5A11}
PrivilegesRequired=admin
#endif
AppName=Arcanum: lu4nik/arcanum-ce
AppVersion={#MyVersion}
AppPublisher=lu4nik
AppPublisherURL=https://github.com/lu4nik/arcanum-ce
DefaultDirName={code:FindGame}
AppendDefaultDirName=no
DirExistsWarning=no
EnableDirDoesntExistWarning=yes
DisableDirPage=no
DisableWelcomePage=no
DisableProgramGroupPage=yes
DisableReadyPage=no
UninstallFilesDir={app}\arcanum-setup
UninstallDisplayName=Arcanum: lu4nik/arcanum-ce
UninstallDisplayIcon={app}\arcanum-ce.exe
ArchiveExtraction=full
WizardStyle=modern dynamic
OutputDir=out
OutputBaseFilename=arcanum-setup-{#MyVersion}
ShowLanguageDialog=auto
SetupLogging=yes
UninstallLogging=yes
CloseApplications=no
MinVersion=10.0

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "uk"; MessagesFile: "compiler:Languages\Ukrainian.isl"

[Messages]
en.WizardSelectDir=Where is the game?
uk.WizardSelectDir=Де лежить гра?
en.SelectDirDesc=Arcanum must already be installed here.
uk.SelectDirDesc=Arcanum має вже бути встановлено в цій теці.
en.SelectDirLabel3=Choose the folder with arcanum1.dat, the one with your GOG or Steam game.
uk.SelectDirLabel3=Виберіть теку з arcanum1.dat: це тека вашої гри з GOG або Steam.

[CustomMessages]
en.Intro=This will set up the lu4nik/arcanum-ce engine, and if you wish the Ukrainian translation and HD graphics, in your own copy of Arcanum.%n%nThe newest versions are downloaded from GitHub. Your saves and settings are kept, and replaced files are put back when you uninstall.%n%nA free fan project made with AI (Claude by Anthropic).
uk.Intro=Програма поставить у вашу копію Arcanum рушій lu4nik/arcanum-ce, а за бажання ще й український переклад та HD-графіку.%n%nОстанні версії завантажаться з GitHub. Збереження й налаштування лишаться, а замінені файли повернуться на місце після видалення.%n%nЦе безкоштовний фанатський проєкт, зроблений за допомогою ШІ (Claude, Anthropic).
en.CompEngine=Engine arcanum-ce
uk.CompEngine=Рушій arcanum-ce
en.CompUa=Ukrainian translation (made with AI)
uk.CompUa=Український переклад (зроблено ШІ)
en.CompAid=Detailed item descriptions (in Ukrainian)
uk.CompAid=Докладні описи предметів
en.CompHd=HD graphics (3.9 GB download, needs the engine)
uk.CompHd=HD-графіка (завантаження 3,9 ГБ, потрібен рушій)
en.TypeCustom=Custom
uk.TypeCustom=На вибір
en.Shortcut=Create a desktop shortcut
uk.Shortcut=Створити ярлик на робочому столі
en.Launch=Start Arcanum
uk.Launch=Запустити Arcanum
en.NoGame=Arcanum is not in this folder.%n%nChoose the folder with arcanum1.dat and tig.dat. You need your own copy of the game (GOG or Steam).
uk.NoGame=У цій теці немає Arcanum.%n%nВиберіть теку, де лежать arcanum1.dat і tig.dat. Потрібна власна копія гри (GOG або Steam).
en.NoUap=The Unofficial Arcanum Patch is not installed here. The engine and the translation work without it, but it fixes many things in the game.%n%nContinue without it?
uk.NoUap=Тут не встановлено Unofficial Arcanum Patch. Рушій і переклад працюють і без нього, але він виправляє багато чого в самій грі.%n%nПродовжити без нього?
en.Nothing=Choose at least one item.
uk.Nothing=Виберіть хоча б щось одне.
en.HdEngine=HD graphics works only with the arcanum-ce engine. Choose the engine too.
uk.HdEngine=HD-графіка працює лише з рушієм arcanum-ce. Виберіть і рушій.
en.Running=The game is running. Close it and try again.
uk.Running=Гра запущена. Закрийте її та спробуйте ще раз.
en.NoRelease=Could not get the list of files from GitHub (%1). Check the internet connection and try again.
uk.NoRelease=Не вдалося отримати список файлів із GitHub (%1). Перевірте з'єднання з інтернетом і спробуйте ще раз.
en.RateLimit=GitHub allows a limited number of requests an hour from one internet address, and they have run out. Try again in an hour.
uk.RateLimit=GitHub дозволяє обмежену кількість запитів на годину з однієї інтернет-адреси, і вона вичерпана. Спробуйте ще раз за годину.
en.NoSpace=Not enough free space on drive %1: %2 MB needed.
uk.NoSpace=На диску %1 замало місця: потрібно %2 МБ.
en.DownloadCaption=Downloading
uk.DownloadCaption=Завантаження
en.DownloadText=Getting the newest versions from GitHub.
uk.DownloadText=Беремо останні версії з GitHub.
en.ExtractCaption=Unpacking
uk.ExtractCaption=Розпакування
en.ExtractText=This can take a few minutes.
uk.ExtractText=Це може тривати кілька хвилин.
en.CopyCaption=Copying files
uk.CopyCaption=Копіювання файлів
en.CopyText=Replaced files are saved first.
uk.CopyText=Замінені файли спершу зберігаються.
en.Cancelled=Cancelled.
uk.Cancelled=Скасовано.
en.CopyFailed=Could not write the file:%n%1%n%nClose the game and programs that may use it, then run the installer again.
uk.CopyFailed=Не вдалося записати файл:%n%1%n%nЗакрийте гру та програми, що можуть його використовувати, і запустіть інсталятор ще раз.
en.HdFailed=HD graphics was not installed: %1%n%nEverything else is in place. Run the installer again to retry.
uk.HdFailed=HD-графіку не встановлено: %1%n%nУсе інше вже на місці. Щоб спробувати ще раз, запустіть інсталятор знову.
en.RestoreFailed=Some files could not be put back. They are kept in:%n%1
uk.RestoreFailed=Деякі файли не вдалося повернути. Вони лишилися тут:%n%1

[Types]
Name: "custom"; Description: "{cm:TypeCustom}"; Flags: iscustom

[Components]
Name: "engine"; Description: "{cm:CompEngine}"; Types: custom
Name: "ua"; Description: "{cm:CompUa}"; Flags: dontinheritcheck checkablealone
Name: "ua\aid"; Description: "{cm:CompAid}"; Flags: dontinheritcheck
Name: "hd"; Description: "{cm:CompHd}"; ExtraDiskSpaceRequired: 4600000000

[Tasks]
Name: "desktopicon"; Description: "{cm:Shortcut}"; Components: engine

[Dirs]
#ifndef Test
; The game writes its saves and data\proto here, without administrator rights.
; Steam allows this for its games, Program Files as such does not.
Name: "{app}"; Permissions: users-modify; Flags: uninsneveruninstall
#endif
; Made by the code, so the uninstaller has to be told to remove it.
Name: "{app}\arcanum-setup"; Flags: uninsalwaysuninstall

[Icons]
Name: "{autodesktop}\Arcanum CE"; Filename: "{app}\arcanum-ce.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\arcanum-ce.exe"; WorkingDir: "{app}"; Description: "{cm:Launch}"; Flags: postinstall nowait skipifsilent unchecked; Components: engine

[Code]
type
  TAsset = record
    Name, Url, Sha, Version: String;
  end;
  TAssets = array of TAsset;

const
  ATTRIBUTE_NORMAL = $80;
  MB = 1048576;

var
  DownloadPage: TDownloadWizardPage;
  ExtractPage: TExtractionWizardPage;
  CopyPage: TOutputProgressWizardPage;
  Owned: TStringList;
  GameDir: String;
  CopiedFiles: Integer;

function SetFileAttributesW(Name: String; Attributes: Cardinal): Boolean;
  external 'SetFileAttributesW@kernel32.dll stdcall';

// ---------------------------------------------------------------------------
// The game folder

function IsGameDir(const Dir: String): Boolean;
begin
  Result := (Dir <> '') and FileExists(AddBackslash(Dir) + 'arcanum1.dat') and FileExists(AddBackslash(Dir) + 'tig.dat');
end;

function FindGame(Param: String): String;
begin
  if RegQueryStringValue(HKLM32, 'SOFTWARE\GOG.com\Games\1207658829', 'path', Result) and IsGameDir(Result) then
    Exit;
  if IsWin64 and RegQueryStringValue(HKLM64, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 500810', 'InstallLocation', Result) and IsGameDir(Result) then
    Exit;
  Result := ExpandConstant('{commonpf32}\Steam\steamapps\common\Arcanum');
  if IsGameDir(Result) then
    Exit;
  Result := 'C:\GOG Games\Arcanum';
end;

function StateDir: String;
begin
  Result := GameDir + '\arcanum-setup';
end;

// A running program cannot be opened for writing.
function IsLocked(const Name: String): Boolean;
var
  Stream: TFileStream;
begin
  Result := False;
  if not FileExists(Name) then
    Exit;
  SetFileAttributesW(Name, ATTRIBUTE_NORMAL);
  try
    Stream := TFileStream.Create(Name, fmOpenReadWrite);
    Stream.Free;
  except
    Result := True;
  end;
end;

function GameRuns: Boolean;
begin
  Result := IsLocked(GameDir + '\arcanum-ce.exe') or IsLocked(GameDir + '\Arcanum.exe');
end;

function HasUap(const Dir: String): Boolean;
begin
  Result := FileExists(AddBackslash(Dir) + 'Arcanum5.dat');
end;

// ---------------------------------------------------------------------------
// What is installed

function GetVersion(const Name: String): String;
begin
  Result := GetIniString('installed', Name, '', StateDir + '\versions.ini');
end;

procedure SetVersion(const Name, Version: String);
begin
  ForceDirectories(StateDir);
  SetIniString('installed', Name, Version, StateDir + '\versions.ini');
end;

procedure LoadOwned;
var
  Lines: TArrayOfString;
  I: Integer;
begin
  Owned := TStringList.Create;
  Owned.CaseSensitive := False;
  Owned.Duplicates := dupIgnore;
  Owned.Sorted := True;
  if LoadStringsFromFile(StateDir + '\files.txt', Lines) then
    for I := 0 to GetArrayLength(Lines) - 1 do
      if Lines[I] <> '' then
        Owned.Add(Lines[I]);
end;

procedure SaveOwned;
var
  Lines: TArrayOfString;
  I: Integer;
begin
  ForceDirectories(StateDir);
  SetArrayLength(Lines, Owned.Count);
  for I := 0 to Owned.Count - 1 do
    Lines[I] := Owned.Strings[I];
  if not SaveStringsToUTF8File(StateDir + '\files.txt', Lines, False) then
    RaiseException(FmtMessage(CustomMessage('CopyFailed'), [StateDir + '\files.txt']));
end;

// ---------------------------------------------------------------------------
// Copying with a way back

procedure CopyOver(const Source, Target: String);
begin
  ForceDirectories(ExtractFileDir(Target));
  if FileExists(Target) then
    SetFileAttributesW(Target, ATTRIBUTE_NORMAL);
  if not CopyFile(Source, Target, False) then
    RaiseException(FmtMessage(CustomMessage('CopyFailed'), [Target]));
end;

// Keeps the player's own file, once: what we put there ourselves is not it.
procedure BackUp(const Rel: String);
var
  Index: Integer;
begin
  if FileExists(GameDir + '\' + Rel) and not Owned.Find(Rel, Index)
    and not FileExists(StateDir + '\backup\' + Rel) then
    CopyOver(GameDir + '\' + Rel, StateDir + '\backup\' + Rel);
end;

procedure InstallFile(const Source, Rel: String);
begin
  BackUp(Rel);
  // Listed first: a file that was interrupted halfway is ours too.
  Owned.Add(Rel);
  CopyOver(Source, GameDir + '\' + Rel);
  CopiedFiles := CopiedFiles + 1;
  if CopiedFiles mod 10 = 0 then
    CopyPage.SetProgress(CopiedFiles mod 1000, 1000);
end;

procedure InstallTree(const Source, Rel: String);
var
  Rec: TFindRec;
begin
  if not FindFirst(Source + '\*', Rec) then
    Exit;
  try
    repeat
      if (Rec.Name <> '.') and (Rec.Name <> '..') then begin
        if (Rec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
          InstallTree(Source + '\' + Rec.Name, Rel + '\' + Rec.Name)
        else
          InstallFile(Source + '\' + Rec.Name, Rel + '\' + Rec.Name);
      end;
    until not FindNext(Rec);
  finally
    FindClose(Rec);
  end;
end;

// Game folders go where they belong, notes and licenses to our own folder.
procedure InstallPackage(const Source: String);
var
  Rec: TFindRec;
begin
  if not FindFirst(Source + '\*', Rec) then
    RaiseException(FmtMessage(CustomMessage('CopyFailed'), [Source]));
  try
    repeat
      if (Rec.Name <> '.') and (Rec.Name <> '..') then begin
        if (Rec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then begin
          if SameText(Rec.Name, 'licenses') then
            InstallTree(Source + '\' + Rec.Name, 'arcanum-setup\licenses')
          else if not SameText(Rec.Name, 'no-UAP') and not SameText(Rec.Name, 'AID') then
            InstallTree(Source + '\' + Rec.Name, Rec.Name);
        end else if SameText(ExtractFileExt(Rec.Name), '.exe') then
          InstallFile(Source + '\' + Rec.Name, Rec.Name)
        else
          InstallFile(Source + '\' + Rec.Name, 'arcanum-setup\' + Rec.Name);
      end;
    until not FindNext(Rec);
  finally
    FindClose(Rec);
  end;
end;

// The archives hold one folder with the version in its name.
function PackageDir(const Dir: String): String;
var
  Rec: TFindRec;
begin
  Result := Dir;
  if FindFirst(Dir + '\*', Rec) then
    try
      repeat
        if ((Rec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) and (Rec.Name <> '.') and (Rec.Name <> '..') then begin
          Result := Dir + '\' + Rec.Name;
          Exit;
        end;
      until not FindNext(Rec);
    finally
      FindClose(Rec);
    end;
end;

// ---------------------------------------------------------------------------
// GitHub

// The value of the next "Key": "value" in S; S is cut after it.
function NextJson(var S: String; const Key: String; var Value: String): Boolean;
var
  P: Integer;
begin
  Result := False;
  P := Pos('"' + Key + '"', S);
  if P = 0 then
    Exit;
  Delete(S, 1, P + Length(Key) + 1);
  P := Pos('"', S);
  if P = 0 then
    Exit;
  Delete(S, 1, P);
  P := Pos('"', S);
  if P = 0 then
    Exit;
  Value := Copy(S, 1, P - 1);
  Delete(S, 1, P);
  Result := True;
end;

// Files of the newest release of a repository with Filter in their names.
function GetRelease(const Repo, Filter: String): TAssets;
var
  Raw: AnsiString;
  S, Version, Name, Sha, Url, Error: String;
  P, N: Integer;
begin
  N := 0;
  SetArrayLength(Result, 0);
  try
    DownloadTemporaryFile('https://api.github.com/repos/lu4nik/' + Repo + '/releases/latest', Repo + '.json', '', nil);
  except
    Error := GetExceptionMessage;
    Log(Repo + ': ' + Error);
    if (Pos('403', Error) > 0) or (Pos('429', Error) > 0) then
      RaiseException(CustomMessage('RateLimit'));
    RaiseException(FmtMessage(CustomMessage('NoRelease'), [Repo + ': ' + Error]));
  end;
  LoadStringFromFile(ExpandConstant('{tmp}\') + Repo + '.json', Raw);
  S := Utf8Decode(Raw);
  if NextJson(S, 'tag_name', Version) then begin
    P := Pos('"assets"', S);
    Delete(S, 1, P);
    while (P > 0) and NextJson(S, 'name', Name) and NextJson(S, 'digest', Sha) and NextJson(S, 'browser_download_url', Url) do begin
      Log(Format('%s %s: %s %s', [Repo, Version, Name, Sha]));
      if (Pos(Filter, Name) > 0) and (Pos('.zip', Name) > 0) and (Pos('sha256:', Sha) = 1)
        and (Pos('https://github.com/lu4nik/' + Repo + '/releases/download/', Url) = 1) then begin
        N := N + 1;
        SetArrayLength(Result, N);
        Result[N - 1].Name := Name;
        Result[N - 1].Url := Url;
        Result[N - 1].Sha := Copy(Sha, 8, 64);
        Result[N - 1].Version := Version;
      end;
    end;
  end;
  if N = 0 then
    RaiseException(FmtMessage(CustomMessage('NoRelease'), [Repo]));
end;

// Downloads an archive, or takes the same one lying next to the installer.
function Fetch(const Asset: TAsset): String;
begin
  Result := ExpandConstant('{src}\') + Asset.Name;
  if FileExists(Result) and SameText(GetSHA256OfFile(Result), Asset.Sha) then begin
    Log('Using ' + Result);
    Exit;
  end;
  Result := ExpandConstant('{tmp}\') + Asset.Name;
  DownloadPage.Clear;
  DownloadPage.Add(Asset.Url, Asset.Name, Asset.Sha);
  DownloadPage.Show;
  try
    try
      DownloadPage.Download;
    except
      if DownloadPage.AbortedByUser then
        RaiseException(CustomMessage('Cancelled'));
      RaiseException(Asset.Name + ': ' + GetExceptionMessage);
    end;
  finally
    DownloadPage.Hide;
  end;
end;

procedure Unpack(const Archive, Dir: String);
begin
  ForceDirectories(Dir);
  ExtractPage.Clear;
  ExtractPage.Add(Archive, Dir, True);
  ExtractPage.Show;
  try
    try
      ExtractPage.Extract;
    except
      if ExtractPage.AbortedByUser then
        RaiseException(CustomMessage('Cancelled'));
      RaiseException(ExtractFileName(Archive) + ': ' + GetExceptionMessage);
    end;
  finally
    ExtractPage.Hide;
  end;
end;

procedure NeedSpace(const Dir: String; const Needed: Int64);
var
  Free, Total: Int64;
begin
  if GetSpaceOnDisk64(ExtractFileDrive(Dir) + '\', Free, Total) and (Free < Needed * MB) then
    RaiseException(FmtMessage(CustomMessage('NoSpace'), [ExtractFileDrive(Dir), IntToStr(Needed)]));
end;

// ---------------------------------------------------------------------------
// The parts

procedure InstallEngine(const Dir: String);
var
  Update: Boolean;
begin
  // An update keeps the player's settings. So does the button chart, which a
  // translation replaces with its own.
  Update := FileExists(GameDir + '\arcanum-ce.exe');
  if Update and FileExists(GameDir + '\HighRes\config.ini') then
    DeleteFile(Dir + '\HighRes\config.ini');
  if Update and FileExists(GameDir + '\HighRes\gamepad.bmp') and not WizardIsComponentSelected('ua') then
    DeleteFile(Dir + '\HighRes\gamepad.bmp');
  InstallPackage(Dir);
end;

procedure InstallUa(const Dir: String);
var
  Rec: TFindRec;
begin
  if GetVersion('ua') = '' then begin
    // The game keeps characters built from the English rules here. It builds
    // them anew, but the files of its own that the translation replaces have
    // to be kept first.
    if FindFirst(Dir + '\data\proto\*.pro', Rec) then
      try
        repeat
          BackUp('data\proto\' + Rec.Name);
        until not FindNext(Rec);
      finally
        FindClose(Rec);
      end;
    DelTree(GameDir + '\data\proto', True, True, True);
  end;
  InstallPackage(Dir);
  if not HasUap(GameDir) then
    InstallPackage(Dir + '\no-UAP');
  if WizardIsComponentSelected('ua\aid') then
    InstallPackage(Dir + '\AID');
end;

// HD graphics is drawn with the lighting only. The file has no sections, and
// its bytes must stay as they are: there can be a path in it.
// Sets the Lighting line of config.ini ('none' takes it out) and gives back
// what was there, or nothing when there is no such file.
function SetLighting(const Value: String): String;
var
  Name: String;
  S, Line: AnsiString;
  P, E: Integer;
begin
  Result := '';
  Name := GameDir + '\HighRes\config.ini';
  if not LoadStringFromFile(Name, S) then
    Exit;
  Result := 'none';
  S := #10 + S;
  P := Pos(#10 + 'Lighting=', S);
  if P > 0 then begin
    E := P + 10;
    while (E <= Length(S)) and (S[E] <> #13) and (S[E] <> #10) do
      E := E + 1;
    Result := Trim(String(Copy(S, P + 10, E - P - 10)));
    if Value = 'none' then begin
      // The end of the line goes too; the one before it stays.
      if (E <= Length(S)) and (S[E] = #13) then
        E := E + 1;
      Delete(S, P, E - P);
    end else begin
      Delete(S, P + 10, E - P - 10);
      Insert(AnsiString(Value), S, P + 10);
    end;
  end else if Value <> 'none' then begin
    Line := 'Lighting=' + AnsiString(Value) + #13#10;
    if S[Length(S)] <> #10 then
      Line := #13#10 + Line;
    S := S + Line;
  end;
  Delete(S, 1, 1);
  SaveStringToFile(Name, S, False);
end;

procedure InstallHd(const Assets: TAssets);
var
  I: Integer;
  Archive, Was, Light: String;
begin
  Was := GetVersion('hd');
  if (Was = Assets[0].Version) and FileExists(GameDir + '\lit25d_hd\sprites.dat') then begin
    Log('HD graphics is up to date');
    Exit;
  end;
  if SameText(ExtractFileDrive(GameDir), ExtractFileDrive(ExpandConstant('{tmp}'))) then
    NeedSpace(GameDir, 6800)
  else begin
    NeedSpace(GameDir, 4700);
    NeedSpace(ExpandConstant('{tmp}'), 2100);
  end;
  // A pack the player unpacked by hand stays when we are uninstalled.
  if (Was = '') and (DirExists(GameDir + '\lit25d_hd') or DirExists(GameDir + '\data\art\tween')) then
    SetVersion('hd-keep', '1');
  // Marked before the work, so that uninstalling removes a half of it too.
  SetVersion('hd', 'incomplete');
  for I := 0 to GetArrayLength(Assets) - 1 do begin
    Archive := Fetch(Assets[I]);
    Unpack(Archive, GameDir);
    if Pos(ExpandConstant('{tmp}\'), Archive) = 1 then
      DeleteFile(Archive);
  end;
  // Once: later the switch is the player's.
  if (Was = '') or (Was = 'incomplete') then begin
    Light := SetLighting('1');
    if GetVersion('lighting') = '' then
      SetVersion('lighting', Light);
  end;
  SetVersion('hd', Assets[0].Version);
end;

// ---------------------------------------------------------------------------
// The wizard

procedure InitializeWizard;
begin
  WizardForm.WelcomeLabel2.Caption := CustomMessage('Intro');
  DownloadPage := CreateDownloadPage(CustomMessage('DownloadCaption'), CustomMessage('DownloadText'), nil);
  DownloadPage.ShowBaseNameInsteadOfUrl := True;
  ExtractPage := CreateExtractionPage(CustomMessage('ExtractCaption'), CustomMessage('ExtractText'), nil);
  ExtractPage.ShowArchiveInsteadOfFile := True;
  CopyPage := CreateOutputProgressPage(CustomMessage('CopyCaption'), CustomMessage('CopyText'));
  // The first time the translation is offered to those who read Ukrainian.
  if not WizardSilent and (GetPreviousData('Ran', '') = '') and (ActiveLanguage = 'uk') then
    WizardSelectComponents('ua');
end;

procedure RegisterPreviousData(PreviousDataKey: Integer);
begin
  SetPreviousData(PreviousDataKey, 'Ran', '1');
end;

function CheckChoice: String;
begin
  Result := '';
  if not WizardIsComponentSelected('engine') and not WizardIsComponentSelected('ua') and not WizardIsComponentSelected('hd') then
    Result := CustomMessage('Nothing')
  else if WizardIsComponentSelected('hd') and not WizardIsComponentSelected('engine')
    and not FileExists(AddBackslash(WizardDirValue) + 'arcanum-ce.exe') then
    Result := CustomMessage('HdEngine');
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Error: String;
begin
  Result := True;
  if CurPageID = wpSelectDir then begin
    if not IsGameDir(WizardDirValue) then begin
      SuppressibleMsgBox(CustomMessage('NoGame'), mbError, MB_OK, IDOK);
      Result := False;
    end else if not HasUap(WizardDirValue) then
      Result := SuppressibleMsgBox(CustomMessage('NoUap'), mbConfirmation, MB_YESNO, IDYES) = IDYES;
  end else if CurPageID = wpSelectComponents then begin
    Error := CheckChoice;
    if Error <> '' then begin
      SuppressibleMsgBox(Error, mbError, MB_OK, IDOK);
      Result := False;
    end;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Engine, Ua, Hd: TAssets;
  Tmp, EngineZip, UaZip: String;
begin
  Result := '';
  GameDir := RemoveBackslash(WizardDirValue);
  Tmp := ExpandConstant('{tmp}');
  if not IsGameDir(GameDir) then begin
    Result := CustomMessage('NoGame');
    Exit;
  end;
  Result := CheckChoice;
  if Result <> '' then
    Exit;
  if GameRuns then begin
    Result := CustomMessage('Running');
    Exit;
  end;

  try
    // Nothing in the game changes until all of this is here.
    if WizardIsComponentSelected('engine') then begin
      Engine := GetRelease('arcanum-ce', 'windows');
      EngineZip := Fetch(Engine[0]);
      Unpack(EngineZip, Tmp + '\engine');
    end;
    if WizardIsComponentSelected('ua') then begin
      Ua := GetRelease('arcanum-ua', 'arcanum-ua-');
      UaZip := Fetch(Ua[0]);
      Unpack(UaZip, Tmp + '\ua');
    end;
    if WizardIsComponentSelected('hd') then
      Hd := GetRelease('arcanum-hd', 'arcanum-hd-');

    if Owned <> nil then
      Owned.Free;
    LoadOwned;
    CopyPage.SetText('', '');
    CopyPage.Show;
    try
      if WizardIsComponentSelected('engine') then begin
        InstallEngine(PackageDir(Tmp + '\engine'));
        SetVersion('engine', Engine[0].Version);
      end;
      if WizardIsComponentSelected('ua') then begin
        InstallUa(PackageDir(Tmp + '\ua'));
        SetVersion('ua', Ua[0].Version);
      end;
    finally
      SaveOwned;
      CopyPage.Hide;
    end;
  except
    Result := GetExceptionMessage;
    Exit;
  end;

  // Gigabytes: when they fail, the rest is still a finished installation.
  if WizardIsComponentSelected('hd') then
    try
      InstallHd(Hd);
    except
      SuppressibleMsgBox(FmtMessage(CustomMessage('HdFailed'), [GetExceptionMessage]), mbError, MB_OK, IDOK);
    end;
end;

// ---------------------------------------------------------------------------
// Uninstalling

function InitializeUninstall: Boolean;
begin
  GameDir := RemoveBackslash(ExpandConstant('{app}'));
  Result := True;
  while GameRuns do
    if SuppressibleMsgBox(CustomMessage('Running'), mbError, MB_RETRYCANCEL, IDCANCEL) <> IDRETRY then begin
      Result := False;
      Exit;
    end;
end;

function RestoreTree(const Rel: String): Boolean;
var
  Rec: TFindRec;
  Name: String;
begin
  Result := True;
  if not FindFirst(StateDir + '\backup' + Rel + '\*', Rec) then
    Exit;
  try
    repeat
      if (Rec.Name <> '.') and (Rec.Name <> '..') then begin
        Name := Rel + '\' + Rec.Name;
        if (Rec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then begin
          if not RestoreTree(Name) then
            Result := False;
        end else
          try
            CopyOver(StateDir + '\backup' + Name, GameDir + Name);
          except
            Log(GetExceptionMessage);
            Result := False;
          end;
      end;
    until not FindNext(Rec);
  finally
    FindClose(Rec);
  end;
end;

procedure RemoveOwned;
var
  I: Integer;
  Name: String;
begin
  for I := 0 to Owned.Count - 1 do begin
    Name := GameDir + '\' + Owned.Strings[I];
    if FileExists(Name) then
      SetFileAttributesW(Name, ATTRIBUTE_NORMAL);
    DeleteFile(Name);
    // Folders that are empty now; the others refuse.
    Name := ExtractFileDir(Name);
    while (Length(Name) > Length(GameDir)) and RemoveDir(Name) do
      Name := ExtractFileDir(Name);
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Light: String;
begin
  if CurUninstallStep <> usUninstall then
    Exit;
  LoadOwned;
  RemoveOwned;
  if (GetVersion('hd') <> '') and (GetVersion('hd-keep') = '') then begin
    DelTree(GameDir + '\lit25d_hd', True, True, True);
    DelTree(GameDir + '\data\art\tween', True, True, True);
  end;
  // A config.ini of the player's own is still here: only our line goes back.
  Light := GetVersion('lighting');
  if (Light <> '') and (Light <> '1') then
    SetLighting(Light);
  // Characters built from the translated rules: the game builds them anew.
  if GetVersion('ua') <> '' then
    DelTree(GameDir + '\data\proto', True, True, True);
  if RestoreTree('') then begin
    DelTree(StateDir + '\backup', True, True, True);
    DeleteFile(StateDir + '\files.txt');
    DeleteFile(StateDir + '\versions.ini');
  end else
    SuppressibleMsgBox(FmtMessage(CustomMessage('RestoreFailed'), [StateDir + '\backup']), mbError, MB_OK, IDOK);
end;
