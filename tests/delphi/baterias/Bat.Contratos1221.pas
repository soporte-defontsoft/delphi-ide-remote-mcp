unit Bat.Contratos1221;

{ Parametros que se ignoraban en silencio (test completo de Opus de la 1.22.0, 1.22.1): las tools de varios
  modos dicen el que no va con lo pedido (Lsp.Guard.ParametroQueNoVa) y estas dos no.

    L1 delphi_list dirs=true con pattern: LIST-015, nada listado (ROJO contra la 1.22.0: listaba y callaba)
    L2 control: dirs=true sin pattern lista las carpetas
    S1 delphi_symbols de una CARPETA con mode=full: LSP-050 (ROJO: el digest, callando)
    S2 ...con filter: LSP-050 (ROJO igual)
    S3 control: la carpeta sola da el digest; un FICHERO con mode=full, su arbol

  Y lo que dicen (dirigido de Opus de la 1.22.1 en Hermes, 22-oct-2026: el mensaje decia otra cosa que la tool):
    L3 LIST-015 dice con que modo SI va como se pide (dirs=false), no el valor suelto (ROJO: "goes with: false")
    C1 remove-searchpath de lib en Win64 cuando Win32 tiene lib y Win64 lib2 y libs: CFG-022 nombra el grupo que
       SI la tiene y SOLO ese (ROJO: listaba todos los grupos, el propio Win64 incluido)
    U1 a trozos, el sha256 del ULTIMO TROZO (no del fichero) en el segundo: UPLOAD-011 dice que es el del trozo
       (ROJO: decia que el fichero difiere del origen, y estaba bien)
    U2 el fichero entero con un sha256 que no es: UPLOAD-015 dice cual mando el agente y cual da lo subido
       (ROJO: "received/expected", que se lee al reves)
    U3 ...y tras UPLOAD-011 el fichero esta en la papelera: size y nextOffset 0, como dice el mensaje ("resend
       from offset=0"; ROJO: decian 10, ronda 2 de Opus de la 1.22.1)

  De tests\python\test_contratos_1221.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TContratos1221 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TContratos1221.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  var D := Base + '\u';
  CreaCarpeta(D + '\sub');
  var Unidad := D + '\UUno.pas';
  EscribeDos(Unidad, '''
    unit UUno;
    interface
    function Uno: Integer;
    implementation
    function Uno: Integer;
    begin
      Result := 1;
    end;
    end.

    ''');
  var R := Llama('delphi_list', ['root', D, 'dirs', True, 'pattern', '*.pas']);
  Check('L1 list dirs=true con pattern: LIST-015 y nada listado', Abre(R, SR_LIST_NO_VA_CON_MODO_FMT) and
    R.Contains('"pattern"') and not R.Contains('"folders"'), Copy(R, 1, 300));
  R := Llama('delphi_list', ['root', D, 'dirs', True]);
  Check('L2 control: dirs=true sin pattern lista las carpetas', R.Contains('sub') and not Fallo(R), Copy(R, 1, 300));
  var LosCaso1: TArray<string> := ['S1 ...con mode=full', 'S2 ...con filter'];
  var LosExtra1: TArray<TJson> := [Dic(['mode', 'full']), Dic(['filter', 'Uno'])];
  for var N1 := 0 to 1 do
  begin
    var Caso := LosCaso1[N1];
    var Extra := LosExtra1[N1];
    var Args := Con(Extra, ['path', D]);
    R := Llama('delphi_symbols', Args, 240);
    Check(Format('%s: symbols de una carpeta dice LSP-050', [Caso]), Abre(R, SR_SYMBOLS_NO_VA_CON_CARPETA_FMT) and
      R.Contains(Format('"%s"', [Extra.Textos[0]])), Copy(R, 1, 300));
  end;
  R := Llama('delphi_symbols', ['path', D], 240);
  Check('S3 control: la carpeta sola da el digest', R.Contains('"units"') and R.Contains('UUno'), Copy(R, 1, 300));
  R := Llama('delphi_symbols', ['path', Unidad, 'mode', 'full'], 240);
  Check('S3 control: un fichero con mode=full da su arbol', R.Contains('Uno') and not Fallo(R), Copy(R, 1, 300));
  R := Llama('delphi_list', ['root', D, 'dirs', True, 'pattern', '*.pas']);
  Check('L3 LIST-015 dice con que modo SI va: dirs=false (no "goes with: false")', DiceQueVaCon(R, 'dirs=false') and
    not DiceQueVaCon(R, 'false'), Copy(R, 1, 400));
  var Dir := Base + '\fixture';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check('C0 fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Proyecto := Dir + '\Fixture.dproj';
  for var Sub in ['lib', 'lib2', 'libs'] do
    CreaCarpeta(Dir + '\' + Sub);
  var R1 := Llama('delphi_config', ['project', Proyecto, 'command', 'add-searchpath', 'platform', 'Win32', 'path', 'lib']);
  var R2 := Llama('delphi_config', ['project', Proyecto, 'command', 'add-searchpath', 'platform', 'Win64', 'paths',
    Lista(['lib2', 'libs'])]);
  Check('C0 ...lib en Win32; lib2 y libs en Win64', not Fallo(R1) and not Fallo(R2),
    Dice([Copy(R1, 1, 200), Copy(R2, 1, 200)]));
  R := Llama('delphi_config', ['project', Proyecto, 'command', 'remove-searchpath', 'platform', 'Win64', 'path', 'lib']);
  Check('C1 remove-searchpath de lib en Win64: CFG-022 y el grupo que SI la tiene (Win32)',
    Es(R, SN_CONFIG_PATH_ABSENT_FMT) and R.Contains('''$(Base_Win32)''!='''''), Copy(R, 1, 500));
  Check('C1 ...y SOLO ese: ni el de Win64 (lib2, libs), que acaba de decir que no la tiene',
    not R.Contains('''$(Base_Win64)''!=''''') and not R.Contains('lib2'), Copy(R, 1, 500));
  var Sube := Base + '\subidas';
  CreaCarpeta(Sube);
  var Trozo1 := 'hola';
  var Trozo2 := ' mundo';
  R := Llama('delphi_upload', ['path', Sube + '\a.txt', 'offset', 0, 'chunkbase64', DeUtf8(EnBase64(Trozo1))]);
  Check('U1 primer trozo sin sha256', not Fallo(R), Copy(R, 1, 200));
  R := Llama('delphi_upload', ['path', Sube + '\a.txt', 'offset', Length(Trozo1), 'chunkbase64', DeUtf8(EnBase64(Trozo2)),
    'sha256', Sha256De(Trozo2)]);
  Check('U1 el segundo con el sha256 de SU trozo: UPLOAD-011 y que esa suma es la del trozo (chunkSha256)',
    Es(R, SR_UPLOAD_SHA_MISMATCH_FMT) and R.Contains('is the sum of THIS chunk alone'), Copy(R, 1, 600));
  var J := TJson.De(R);
  Check('U3 ...y con el fichero en la papelera, size y nextOffset 0: reenviar desde offset=0', J['quarantined'].Algo and
    (J['size'].Num = 0) and (J['nextOffset'].Num = 0) and not Existe(Sube + '\a.txt'), Copy(R, 1, 400));
  var Bueno := Sha256De('otra cosa');
  R := Llama('delphi_upload', ['path', Sube + '\b.txt', 'offset', 0, 'chunkbase64', DeUtf8(EnBase64(Trozo1)), 'sha256', Bueno]);
  Check('U2 entero con un sha256 que no es: UPLOAD-015 dice el que mando el agente como suyo',
    Es(R, SR_UPLOAD_SHA_ENTERO_MISMATCH_FMT) and R.Contains(Format('your sha256 says %s', [Bueno])) and
    R.Contains(Sha256De(Trozo1)), Copy(R, 1, 500));
end;

initialization
  Apunta('contratos_1221', 'contratos 1221', TContratos1221);

end.
