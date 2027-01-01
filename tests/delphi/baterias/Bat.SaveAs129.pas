unit Bat.SaveAs129;

{ 1.29 (C1): delphi_config save-as = el "Save Project As" del IDE, MEDIDO el 7-nov-2026 con tres copias (David en el
  IDE: ClBluetooth guardado como ClRenombrado, Arnes con su .res y su .deployproj, un .dpr suelto). COPIA, no
  renombra: el .dpr nuevo es el viejo con su cabecera, el .dproj nuevo cambia MainSource, ProjectName,
  SanitizedProjectName, <Source Name="MainSource"> y el binario de las ProjectOutput que llevan plataforma (LocalName
  y RemoteName); las vacias, tal cual. No copia el .res (lo hace el build) ni el .deployproj, y no borra nada. Un
  agente no tenia camino: MainSource es estructura (CFG-132) y delphi_textedit no escribe un .dproj (informe del
  7-nov).

    S1 save-as del ejemplo ClBluetooth (Samples de RAD Studio) como ClRenombrado: lo escribe. ROJO contra 695a0aac
    S2 el .dpr nuevo es el viejo con program ClRenombrado; y nada mas
    S3 el .dproj nuevo: MainSource, SanitizedProjectName y <Source Name="MainSource">, con el nombre nuevo
    S4 ...las ProjectOutput con plataforma, con el binario nuevo (LocalName y RemoteName); ninguna con el viejo
    S5 el viejo no se toca (sus bytes), y ni .res ni .deployproj nuevos
    S6 el compilador lo acepta: delphi_build del nuevo (Win32 Debug) deja ClRenombrado.exe
    S7 nunca pisa: el mismo nombre otra vez -> CREATE-023 y nada cambia
    S8 un nombre que no es identificador -> la negativa de delphi_create; sin name -> CFG-150

  De tests\python\test_save_as_129.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSaveAs129 = class(TPrueba)
  strict private
    function Huella(const F: string): string;
  public
    procedure Mide; override;
  end;

function TSaveAs129.Huella(const F: string): string;
begin
  Result := HuellaDe(F);
end;

procedure TSaveAs129.Mide;
begin
  Arranca;
  // los Samples de la instalacion activa: cuelgan de BDSCOMMONDIR (su rsvars.bat, el que lee el servidor)
  var Sample := VariableDeRsvars(Srv, 'BDSCOMMONDIR') +
    '\Samples\Object Pascal\Multi-Device Samples\Device Sensors and Services\Bluetooth\Classic Bluetooth Basic app';
  if not TFile.Exists(Sample + '\ClBluetooth.dproj') then
  begin
    Cierra(Srv);
    NoMide('sin el ejemplo ClBluetooth de los Samples de RAD Studio');
  end;
  var P := Jaula + '\Cl';
  TDirectory.Copy(Sample, P);
  var Viejo := P + '\ClBluetooth.dproj';
  var ViejoDPR := P + '\ClBluetooth.dpr';
  var Nuevo := P + '\ClRenombrado.dproj';
  var NuevoDPR := P + '\ClRenombrado.dpr';
  var Antes := DicDe(LosQue(Nombres(P), function(const F: string): Boolean
begin
  Result := TFile.Exists(P + '\' + F);
end), function(F: string): string
begin
  Result := Huella(P + '\' + F);
end);
  var R := Llama('delphi_config', ['command', 'save-as', 'project', Viejo, 'name', 'ClRenombrado']);
  Check('S1 save-as de ClBluetooth como ClRenombrado: lo escribe. ROJO contra 695a0aac', Abre(R, SN_CFG_SAVE_AS_FMT) and
    TFile.Exists(Nuevo) and TFile.Exists(NuevoDPR), Copy(R, 1, 400));
  var ViejoDprLeido := TalCual(ViejoDPR);
  var NuevoDprLeido := TalCual(NuevoDPR);
  Check('S2 el .dpr nuevo es el viejo con program ClRenombrado; y nada mas',
    (NuevoDprLeido = StringReplace(ViejoDprLeido, 'program ClBluetooth;', 'program ClRenombrado;', [])) and
    (NuevoDprLeido <> ViejoDprLeido), Copy(NuevoDprLeido, 1, 200));
  var X := TalCual(Nuevo);
  Check('S3 el .dproj nuevo: MainSource, SanitizedProjectName y Source MainSource con el nombre nuevo',
    X.Contains('<MainSource>ClRenombrado.dpr</MainSource>') and
    X.Contains('<SanitizedProjectName>ClRenombrado</SanitizedProjectName>') and
    X.Contains('<Source Name="MainSource">ClRenombrado.dpr</Source>') and X.Contains('<MainSource>MainSource</MainSource>'),
    Copy(X, 1, 300));
  var Salidas := Todas(X, '<DeployFile LocalName="([^"]+)" Configuration="[^"]*" Class="ProjectOutput">\s*<Platform Name="[^"]+">\s*' +
    '<RemoteName>([^<]+)</RemoteName>');
  Check('S4 las ProjectOutput con plataforma llevan el binario nuevo (LocalName y RemoteName)', (Length(Salidas) >= 2) and
    Todos(Salidas, function(const A: string): Boolean
    begin
      Result := EnDos(A, '|')[0].Contains('ClRenombrado') and EnDos(A, '|')[1].Contains('ClRenombrado');
    end) and
    not Alguno(Salidas, function(const A: string): Boolean
    begin
      Result := A.Contains('ClBluetooth');
    end), Junta(Salidas));
  var Nuevos := Ordena(LosQue(Nombres(P), function(const F: string): Boolean
begin
  Result := not Antes.Trae(F);
end));
  Check('S5 el viejo no se toca, y ni .res ni .deployproj nuevos', Todos(Antes.Textos, function(const F: string): Boolean
begin
  Result := (Huella(P + '\' + F) = Antes.Debe(F).Txt);
end) and Iguales(Nuevos, ['ClRenombrado.dpr', 'ClRenombrado.dproj']), Junta(Nuevos));
  var Err: string;
  var Ok := Construye(Srv, Nuevo, Err, 'Win32', 'Debug');
  Check('S6 el compilador lo acepta: el build del nuevo deja ClRenombrado.exe', Ok and
    TFile.Exists(P + '\Win32\Debug\ClRenombrado.exe'), Err);
  var HNuevo := Huella(Nuevo);
  R := Llama('delphi_config', ['command', 'save-as', 'project', Viejo, 'name', 'ClRenombrado']);
  Check('S7 nunca pisa: el mismo nombre otra vez, CREATE-023 y nada cambia', Abre(R, SR_CREATE_YA_EXISTE_PROYECTO_FMT) and
    (Huella(Nuevo) = HNuevo), Copy(R, 1, 300));
  R := Llama('delphi_config', ['command', 'save-as', 'project', Viejo, 'name', 'Cl Renombrado']);
  var R2 := Llama('delphi_config', ['command', 'save-as', 'project', Viejo]);
  Check('S8 un nombre que no es identificador, la negativa de delphi_create; sin name, CFG-150',
    Abre(R, SR_CREATE_IDENTIFICADOR_NOMBRE_PROYECTO_FMT) and Abre(R2, SR_CFG_SAVE_AS_SIN_NOMBRE),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
end;

initialization
  Apunta('save_as_129', 'save-as (1.29, C1)', TSaveAs129);

end.
