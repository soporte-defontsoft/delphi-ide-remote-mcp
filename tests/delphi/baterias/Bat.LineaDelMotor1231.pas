unit Bat.LineaDelMotor1231;

{ 1.23.1 (V150, security) - what goes on the engine's option line from the
  agent's .dproj is a list of NAMES, judged one by one (EsIdentificador). The
  defines and the unit scopes were only stripped of what carried $( or \, so a
  DCC_Define "X -UD:/<folder outside the roots>" reached the engine as -DX and a
  NEW -U: the engine indexed the units of a folder outside the jail. hover and
  definition stop there (LSP-038, the second barrier), but signature help gave
  the signature of a routine of a unit OUTSIDE and completion its name and
  detail. Measured on 28-oct-2026 against the build of V119 (760f912), with a
  unit of a sibling project outside the roots as the witness.

  Here the witness is UFuera.pas in BASE\fuera, outside the only root
  (BASE\jail):

    L0 control: with no injection, signature at SecretoDeFuera( does not show it
    L1 DCC_Define "X -U<fuera>": signature and completion do not show the routine
       of UFuera, and dccOptions carries no -U to it; DEBUG is still defined
    L2 DCC_Namespace "System;Y -U<fuera>": the same, and System is still a scope
    L3 FrameworkType "None -U<fuera>" (it becomes -DFRAMEWORK_<type>): the same
    L4 (V160c, security sibling): a <MainSource> that resolves OUTSIDE the roots
       pointed settings.project (and the engine's Held folder) at a project
       outside the jail; now it falls back to the sibling .dpr (DprDe), inside.

  L1-L4 are RED against the build before (pass its exe as argument); L0 is green
  with both.

  De tests\python\test_linea_del_motor_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TLineaDelMotor1231 = class(TPrueba)
  strict private
    Appdata: string;
    Dentro: Integer;
    Linea: Integer;
    Prefijo: Integer;
    Programa: string;
    function Consola(const Nombre: string; const Prop: string = ''; const Valor: string = ''; const Framework: string = ''): string;
    procedure LoEnsena(out ASale1: Boolean; out ASale2: Boolean; out ASale3: string; out ASale4: string; const Dpr: string);
    function Opciones(const Dpr: string): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TLineaDelMotor1231.SitioDelExe: string;
begin
  Result := '';
end;

{ Una consola en la jaula que usa UFuera, con una propiedad puesta: (.dpr). }
function TLineaDelMotor1231.Consola(const Nombre: string; const Prop: string = ''; const Valor: string = ''; const Framework: string = ''): string;
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: la consola %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  var Dproj := D + '\' + Nombre + '.dproj';
  var Dpr := D + '\' + Nombre + '.dpr';
  if Prop <> '' then
  begin
    R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', Prop, 'value', Valor + ';$(' + Prop +
      ')']);
    Check(Format('preparacion: %s de %s', [Prop, Nombre]), not Fallo(R), Copy(R, 1, 200));
  end;
  if Framework <> '' then
  begin
    // a mano en el fixture: el FrameworkType que escribe el IDE, con lo plantado detras
    var TLeido := SinMarca(DeUtf8(Crudo(Dproj)));
    Exige(TLeido.Contains('<FrameworkType>None</FrameworkType>'), Copy(TLeido, 1, 400));
    TLeido := StringReplace(TLeido, '<FrameworkType>None</FrameworkType>',
      Format('<FrameworkType>%s</FrameworkType>', [Framework]), []);
    EscribeCrudo(Dproj, AUtf8(TLeido));
  end;
  EscribeCrudo(Dpr, AUtf8(#65279 + Format(Programa, [Nombre])));
  Result := Dpr;
end;

{ (signature, completion): si alguna de las dos ensena la rutina de UFuera. }
procedure TLineaDelMotor1231.LoEnsena(out ASale1: Boolean; out ASale2: Boolean; out ASale3: string; out ASale4: string; const Dpr: string);
begin
  var S := Llama('delphi_signature', ['path', Dpr, 'line', Linea, 'character', Dentro], 300);
  var C := Llama('delphi_completion', ['path', Dpr, 'line', Linea, 'character', Prefijo], 300);
  ASale1 := S.Contains('SecretoDeFuera') or S.Contains('UFuera');
  ASale2 := C.Contains('SecretoDeFuera');
  ASale3 := Copy(S, 1, 200);
  ASale4 := Copy(C, 1, 200);
end;

function TLineaDelMotor1231.Opciones(const Dpr: string): TJson;
begin
  var Fab := AjustesFabricados(Dpr, Appdata);
  if Fab <> '' then
    Result := TJson.Cargado(SinMarca(TextoUtf8(Fab))).Debe('settings')['dccOptions']
  else
    Result := TJson.De('');
end;

procedure TLineaDelMotor1231.Mide;
begin
  var Fuera := Base + '\fuera';
  Appdata := Base + '\appdata';
  for var D in [Jaula, Fuera, Appdata] do
    CreaCarpeta(D);
  EscribeDos(Fuera + '\UFuera.pas', '''
    unit UFuera;
    interface
    function SecretoDeFuera(A: Integer): Integer;
    implementation
    function SecretoDeFuera(A: Integer): Integer;
    begin
      Result := A;
    end;
    end.

    ''');
  // con barras normales: lo que llevaba '\' ya se quitaba
  var Inyeccion := '-U' + Fuera.Replace('\', '/');
  Arranca(['LOCALAPPDATA=' + Appdata], 600);
  Programa := string.Join(#13#10, ['program %s;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  System.SysUtils,', '  UFuera;', '',
    'begin', '  Writeln(SecretoDeFuera(1));', 'end.', '']);
  Linea := IndexStr('  Writeln(SecretoDeFuera(1));', Programa.Split([#13#10]));
  // dentro de los parentesis de la llamada
  Dentro := ('  Writeln(SecretoDeFuera(1));').IndexOf('(1)') + 1;
  Prefijo := ('  Writeln(SecretoDeFuera(1));').IndexOf('Secreto') + Length('Secreto');
  // L0
  var Dpr0 := Consola('Cero');
  var Sig: Boolean;
  var Comp: Boolean;
  var S: string;
  var C: string;
  LoEnsena(Sig, Comp, S, C, Dpr0);
  Check('L0 control: sin inyeccion, ni signature ni completion ensenan la unidad de fuera', not Sig and not Comp and
    not SinRespuesta(S) and not SinRespuesta(C), Dice([S, C]));
  // el control de que las sondas VEN: la misma unidad DENTRO de la jaula, junto al .dpr y con su 'in', SI sale en signature y
  // en completion. Sin el, los "no la ensena" de L0-L3 pasaban tambien con dos sondas que no contestaran (revisor de baterias
  // de la 1.27)
  var Dprd := Consola('Dentro');
  CopiaFichero(Fuera + '\UFuera.pas', ExtractFileDir(Dprd));
  EscribeCrudo(Dprd, AUtf8(#65279 + Format(Programa, ['Dentro']).Replace('  UFuera;', '  UFuera in ''UFuera.pas'';')));
  LoEnsena(Sig, Comp, S, C, Dprd);
  Check('L0b control: con UFuera DENTRO de la jaula, signature y completion SI la ensenan', Sig and Comp, Dice([S, C]));
  // L1-L3
  var Filas1: TArray<TArray<string>> := [
    ['L1 DCC_Define', Consola('Def', 'DCC_Define', 'X ' + Inyeccion), ' -DDEBUG'],
    ['L2 DCC_Namespace', Consola('Nsp', 'DCC_Namespace', 'System;Y ' + Inyeccion), 'System'],
    ['L3 FrameworkType', Consola('Fwk', '', '', 'None ' + Inyeccion), ' -DDEBUG']];
  for var Fila in Filas1 do
  begin
    var Clave := Fila[0];
    var Dpr := Fila[1];
    var Comprueba := Fila[2];
    LoEnsena(Sig, Comp, S, C, Dpr);
    // ...con las dos contestando: un timeout tampoco la ensena (revisor de baterias de la 1.27)
    Check(Format('%s con un -U a una carpeta de fuera: signature no ensena su rutina', [Clave]), not Sig and
      not SinRespuesta(S), S);
    Check(Format('%s ...ni completion', [Clave]), not Comp and not SinRespuesta(C), C);
    var O := Opciones(Dpr);
    Check(Format('%s ...y la linea del motor no lleva ese -U (y conserva %s)', [Clave, Comprueba.Trim]), (O.Txt <> '') and
      not O.Trae(Inyeccion) and O.Trae(Comprueba), Copy(O.Txt, 1, 400));
  end;
  // L4 (V160c) <MainSource> -> settings.project: un MainSource que resuelve FUERA de las raices apuntaba el motor (y su Held,
  // Lsp.Session) a un proyecto de fuera (el hermano de V150). Ahora, fuera de las raices vale lo que no tenerla: el .dpr de al
  // lado (DprDe). Rojo contra el build anterior; verde con el fix.
  EscribeDos(Fuera + '\Evil.dpr', '''
    program Evil;
    begin
    end.

    ''');
  var Dmain := Consola('Lanzadera');
  var DprojMain := Dmain.Substring(0, Length(Dmain) - 4) + '.dproj';
  var T := SinMarca(DeUtf8(Crudo(DprojMain)));
  var T2 := Sustituye(T, '<MainSource>.*?</MainSource>', function(M: TMatch): string
begin
  Result := '<MainSource>..\..\fuera\Evil.dpr</MainSource>';
end, 1);
  Exige(T2.Contains('<MainSource>..\..\fuera\Evil.dpr</MainSource>'), Copy(T, 1, 300));
  EscribeCrudo(DprojMain, AUtf8(#65279 + T2));
  Llama('delphi_completion', ['path', Dmain, 'line', 1, 'character', 0], 300);
  var Cfg: string := '';
  var Dir := Appdata + '\DelphiLspMcp\configs';
  for var F in (if TDirectory.Exists(Dir) then Nombres(Dir) else nil) do
  begin
    if F.StartsWith('Lanzadera-') and F.EndsWith('.delphilsp.json') then
      Cfg := TJson.Cargado(SinMarca(TextoUtf8(Dir + '\' + F))).Debe('settings').Debe('project').Txt;
  end;
  Check('L4 (V160c) un MainSource que resuelve fuera de las raices cae al .dpr de al lado, no al de fuera', (Cfg <> '') and
    Cfg.Contains('/jail/') and Cfg.Contains('Lanzadera.dpr') and not Cfg.Contains('Evil') and not Cfg.Contains('/fuera/'), Cfg);
  Cierra(Srv);
end;

initialization
  Apunta('linea_del_motor_1231', 'linea-del-motor-1231 battery', TLineaDelMotor1231);

end.
