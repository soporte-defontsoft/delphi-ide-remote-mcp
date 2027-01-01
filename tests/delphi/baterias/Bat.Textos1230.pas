unit Bat.Textos1230;

{ Textos que mentian o callaban lo util (V27 y V28 de la 1.23: Fable y Opus sobre la 1.22.2).

  Cada caso, medido en produccion antes de arreglarlo (24-oct-2026):

    T1  delphi_adb devices device=x: ADB-005 (la puerta juzga todo device dado) dice que se quite
    T2  delphi_styles view de un .bin.style: STYLE-003 ya no dice "this server cannot READ it"
        (es una cabecera FMX_STYLE y un flujo TPF0, que el servidor lee en un .dfm)
    T3  delphi_search pattern=*.pas;*.dfm busca en los dos (decia WS-005: una sola mascara),
        como delphi_list: UN lector del pattern
    T4  ...y un trozo que no es mascara se niega en los dos (list lo tomaba sin mirar), y las
        llaves de una expansion, WS-006 en los dos; un nombre que Windows da por bueno -
        parentesis, comilla - vale (lo juzga la RTL, como GetFiles; V17: rojo contra r1222bj)
    T5  add-searchpath %2E%2E\<carpeta que existe>: se anade (CFG-018 decia que no existia: se
        juzgaba sin desescapar, y msbuild lee ..)
    T6  ...lo desescapado pasa por la jaula: %2E%2E hacia fuera de las raices se niega por ella
    T7  ...y un %3B (un ';' que parte la lista de msbuild) se niega por sus caracteres
    T8  set FMX TextSettings.Font.Style: storedIn con el StyleExt que escribe el IDE (decia
        DSGN-165 "no se guarda")
    T9  delphi_diagnostics de un .inc: LSP-051 al momento (se quedaba en "in-progress": medido
        seis minutos con tres lineas)
    T10 set Name renombra los manejadores que el IDE nombro por el componente (Button1Click),
        no los de nombre propio ni el codigo que los llama - medido en el IDE con David; DSGN-103
        decia que el IDE no los renombra

    T11 view: el perfil que el IDE tiene para una plataforma (UNO para todos sus proyectos,
        RemoteProfiles\Default_<plataforma>; medido en el IDE con David) sale como ide-default;
        decia none

    T12 delphi_build target=Deploy sin profile= ni <Profile>: el del IDE para la plataforma, juzgado
        (David: "hazlo como el IDE"); paraba con "Missing profile name" tras compilar

  Mutante: produccion antes de este bloque (r1222ar): T1-T9 rojos; antes de T10 (r1222as): T10;
  antes de T11 (r1222at): T11; antes de T12 (r1222au): T12.

  De tests\python\test_textos_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TTextos1230 = class(TPrueba)
  strict private
    function Guarda(const P: string; const Datos: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TTextos1230.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TTextos1230.Guarda(const P: string; const Datos: string): string;
begin
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, Datos);
  Result := P;
end;

procedure TTextos1230.Mide;
var
  DelIde: string;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  Arranca([], 900);
  try
    // T1
    var R := Llama('delphi_adb', ['command', 'devices', 'device', 'emulator-5554']);
    // lo que lo dice, del catalogo: la cola de ADB-005 tras el dispositivo (su ultima frase incluida)
    Check('T1 adb devices device=x: ADB-005 dice que, si la orden no usa uno, se quite', Abre(R, SR_ADB_ALLOWLIST_FMT) and
      R.Contains(TrozoDeFormato(SR_ADB_ALLOWLIST_FMT, -1)), Copy(R, 1, 400));
    // T2
    var BIN := Guarda(Jaula + '\sty\Prueba.bin.style', 'FMX_STYLE 2.0TPF0'#15'TStyleContainer'#0#0#0);
    R := Llama('delphi_styles', ['command', 'view', 'path', BIN]);
    // lo que dice tras el nombre, entero y del catalogo (que el TEXT .style es el que se lee)
    Check('T2 styles view de un .bin.style: STYLE-003 sin "cannot READ" (el servidor lee un TPF0)',
      Abre(R, SR_STYLES_BINARY_FMT) and not R.Contains('cannot READ') and R.Contains(TrozoDeFormato(SR_STYLES_BINARY_FMT, 1)),
      Copy(R, 1, 400));
    // T3, T4
    var BUS := Jaula + '\busca';
    Guarda(BUS + '\UUno.pas', 'unit UUno;'#13#10'// MARCA_T3'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Guarda(BUS + '\UUno.dfm', 'object F: TF'#13#10'  Caption = ''MARCA_T3'''#13#10'end'#13#10);
    Guarda(BUS + '\Otro.txt', 'MARCA_T3'#13#10);
    R := Llama('delphi_search', ['query', 'MARCA_T3', 'path', BUS, 'pattern', '*.pas;*.dfm']);
    var J := TJson.De(R);
    Check('T3 search pattern=*.pas;*.dfm: busca en los dos (y no en el .txt), como list', not Fallo(R) and
      (J['total'].Num = 2) and R.Contains('UUno.pas') and R.Contains('UUno.dfm') and not R.Contains('Otro.txt'),
      Copy(R, 1, 400));
    R := Llama('delphi_search', ['query', 'MARCA_T3', 'path', BUS, 'pattern', '*.pas;..\*.txt']);
    var R2 := Llama('delphi_list', ['root', BUS, 'pattern', '*.pas;..\*.txt']);
    Check('T4 un trozo que no es una mascara (..\*.txt): WS-005 en search Y en list',
      Abre(R, SR_WS_PATTERN_DEBE_SER_MASCARA_FMT) and Abre(R2, SR_WS_PATTERN_DEBE_SER_MASCARA_FMT),
      Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
    R := Llama('delphi_search', ['query', 'MARCA_T3', 'path', BUS, 'pattern', '*.{pas,dfm}']);
    R2 := Llama('delphi_list', ['root', BUS, 'pattern', '*.{pas,dfm}']);
    Check('T4 ...y las llaves de una expansion, WS-006 en los dos', Abre(R, SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT) and
      Abre(R2, SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
    // un espacio en el nombre no abre ninguna ruta, y list lo tomaba (no se le quita)
    Guarda(BUS + '\My Unit1.pas', 'unit MyUnit1;'#13#10'// MARCA_T3'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    R := Llama('delphi_search', ['query', 'MARCA_T3', 'path', BUS, 'pattern', 'My Unit*.pas']);
    R2 := Llama('delphi_list', ['root', BUS, 'pattern', 'My Unit*.pas']);
    Check('T4 ...una mascara con espacio (My Unit*.pas) vale en los dos', (TJson.De(R)['total'].Num = 1) and
      (TJson.De(R2)['total'].Num = 1), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
    // el juez de una mascara es el de quien la usa, TDirectory.GetFiles (V17 de la 1.23): la gramatica de la casa negaba
    // nombres que Windows da por buenos
    Guarda(BUS + '\Unit1 (copia).pas', 'unit Unit1;'#13#10'// ' +
        'MARCA_T3'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Guarda(BUS + '\O''Brien.pas', 'unit OBrien;'#13#10'// MARCA_T3'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    R := Llama('delphi_search', ['query', 'MARCA_T3', 'path', BUS, 'pattern', 'Unit1 (copia)*.pas;O''Brien*.pas']);
    R2 := Llama('delphi_list', ['root', BUS, 'pattern', 'Unit1 (copia)*.pas;O''Brien*.pas']);
    Check('T4 ...y una con parentesis o comilla (Unit1 (copia)*.pas;O''Brien*.pas), en los dos',
      (TJson.De(R)['total'].Num = 2) and (TJson.De(R2)['total'].Num = 2), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
    // T5, T6, T7
    var Pdir := Jaula + '\proy';
    R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Sp', 'dir', Pdir]);
    var Dproj := Pdir + '\Sp.dproj';
    CreaCarpeta(Jaula + '\lib1');
    R := Llama('delphi_config', ['command', 'add-searchpath', 'project', Dproj, 'path', '%2E%2E\lib1']);
    var Dp := TalCual(Dproj);
    Check('T5 add-searchpath %2E%2E\lib1 (lib1 existe junto al proyecto): se anade, como lo leera msbuild',
      Abre(R, SN_CONFIG_PATH_ADDED_FMT) and Dp.Contains('%2E%2E\lib1'), Copy(R, 1, 400));
    var A := Crudo(Dproj);
    R := Llama('delphi_config', ['command', 'add-searchpath', 'project', Dproj, 'path', '%2E%2E\%2E%2E\fuera']);
    // por la JAULA, la que dice el nombre (SR_JAIL_FMT): cualquier negativa menos MISSING pasaba tambien con la de sus
    // caracteres (revisor de baterias de la 1.27)
    Check('T6 ...%2E%2E\%2E%2E\fuera (FUERA de las raices, y existe): la jaula lo niega, nada escrito', Rechazado(R) and
      Es(R, SR_JAIL_FMT) and not Abre(R, SR_CONFIG_PATH_MISSING_FMT) and (Crudo(Dproj) = A), Copy(R, 1, 400));
    R := Llama('delphi_config', ['command', 'add-searchpath', 'project', Dproj, 'path', 'lib1%3B..\..\fuera']);
    Check('T7 ...un %3B (el ";" que parte la lista de msbuild): negado por sus caracteres, nada escrito',
      Abre(R, SR_CONFIG_PATH_CHARS) and (Crudo(Dproj) = A), Copy(R, 1, 400));
    // T8
    var Fdir := Jaula + '\fmx';
    Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Fx', 'dir', Fdir]);
    var Fmx := Cada(Ficheros(Fdir, '*.fmx'), function(F: string): string
begin
  Result := F;
end);
    var FMX_2: string;
    if Fmx <> nil then
      FMX_2 := Fmx[0]
    else
      FMX_2 := Fdir + '\no-hay.fmx';
    EsperaInfo(Srv, ['command', 'info', 'classname', 'TLabel', 'framework', 'fmx'], '');
    // su respuesta va en el detalle de T8: sin ella, un insert que fallo dejaba solo el DSGN-078 del set (ciclo c9b del 5-nov:
    // roja una vez, 65 s, y verde sola en 4 s)
    var Ri := Llama('delphi_designer', ['command', 'insert', 'path', FMX_2, 'classname', 'TLabel', 'component', 'Label9'], 300);
    R := Llama('delphi_designer', ['command', 'set', 'path', FMX_2, 'component', 'Label9', 'prop', 'TextSettings.Font.Style',
      'value', '[fsBold]'], 300);
    var T := TalCual(FMX_2);
    Check('T8 FMX TextSettings.Font.Style=[fsBold]: storedIn con el StyleExt que escribe el IDE, no notStored',
      not Fallo(R) and not R.Contains('notStored') and TJson.De(R)['storedIn'].Trae('StyleExt') and
      T.Contains('TextSettings.Font.StyleExt'), Dice([Copy(R, 1, 500), Junta(Fmx), 'insert: ' + Copy(Ri, 1, 600)]));
    // T9
    var INC := Guarda(Pdir + '\Defs.inc', 'const'#13#10'  CINC = 1;'#13#10);
    R := Llama('delphi_diagnostics', ['path', INC]);
    Check('T9 diagnostics de un .inc junto a su .dproj: LSP-051 al momento (no "in-progress")',
      Abre(R, SR_LSP_LINT_INCLUDE_FMT), Copy(R, 1, 300));
    // T9b lo que el lint de una unidad NO ve: el error de dentro de un include suyo (revisor de la 1.38: 0 errores a secas, y
    // LSP-051 mandaba a lintar la unidad). Lo dice (LSP-066), con el que trae codigo; el de solo directivas, no
    Guarda(Pdir + '\cuerpo.inc', '  Result := Totale + 1;'#13#10);
    Guarda(Pdir + '\solo.inc', '{$DEFINE ALGO}'#13#10);
    var UI9 := Guarda(Pdir + '\UInc9.pas', 'unit UInc9;'#13#10#13#10'interface'#13#10#13#10'{$I ' +
        'solo.inc}'#13#10#13#10'function Suma(A: Integer): Integer;'#13#10#13#10'implementation'#13#10#13#10'function ' +
        'Suma(A: Integer): Integer;'#13#10'var'#13#10'  Total: Integer;'#13#10'begin'#13#10'  Total := A;'#13#10'  {$I ' +
        'cuerpo.inc}'#13#10'end;'#13#10#13#10'end.'#13#10);
    for var X := 0 to 19 do
    begin
      R := Llama('delphi_diagnostics', ['path', UI9], 120);
      if not R.Contains('in progress') and not Es(R, SN_LSP_HINT_HOVER_USAGES) then
        Break;
      Sleep(3000);
    end;
    var Nota := IfThen(TJson.De(R)['includesNote'].Algo, TJson.De(R)['includesNote'].Txt, '');
    Check('T9b diagnostics de una unidad cuyo include no compila: dice que lo de dentro de un include no esta ' +
        '(LSP-066), con el que trae codigo y sin el de solo directivas', Es(Nota, SN_DIAG_INCLUDES_FMT) and
      Nota.Contains('cuerpo.inc') and not Nota.Contains('solo.inc'), Copy(R, 1, 400));
    // T10 medido en el IDE con David (24-oct-2026), Button1 -> BtnOk en el Object Inspector: Button1Click paso a BtnOkClick
    // (declaracion, cabecera, OnClick del .dfm), Entrando se quedo, y la llamada Button1Click(nil) de FormCreate tambien (no
    // compila)
    var Mdir := Jaula + '\manejador';
    Guarda(Mdir + '\UManejador.pas', 'unit UManejador;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  ' +
        'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormManejador = ' +
        'class(TForm)'#13#10'    Button1: TButton;'#13#10'    procedure Button1Click(Sender: TObject);'#13#10'    ' +
        'procedure Entrando(Sender: TObject);'#13#10'    procedure FormCreate(Sender: TObject);'#13#10'  ' +
        'end;'#13#10#13#10'var'#13#10'  FormManejador: TFormManejador;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
        '*.dfm}'#13#10#13#10'procedure TFormManejador.Button1Click(Sender: TObject);'#13#10'begin'#13#10'  Caption := ' +
        '''hola'';'#13#10'end;'#13#10#13#10'procedure TFormManejador.Entrando(Sender: TObject);'#13#10'begin'#13#10'  ' +
        'Caption := ''entra'';'#13#10'end;'#13#10#13#10'procedure TFormManejador.FormCreate(Sender: ' +
        'TObject);'#13#10'begin'#13#10'  Button1Click(nil);'#13#10'end;'#13#10#13#10'end.'#13#10);
    var Mdfm := Guarda(Mdir + '\UManejador.dfm', 'object FormManejador: TFormManejador'#13#10'  Left = 0'#13#10'  Top = ' +
        '0'#13#10'  Caption = ''M'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  OnCreate = ' +
        'FormCreate'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    Width = ' +
        '75'#13#10'    Height = 25'#13#10'    Caption = ''Button1'''#13#10'    TabOrder = 0'#13#10'    OnClick = ' +
        'Button1Click'#13#10'    OnEnter = Entrando'#13#10'  end'#13#10'end'#13#10);
    R := Llama('delphi_designer', ['command', 'set', 'path', Mdfm, 'component', 'Button1', 'prop', 'Name', 'value', 'BtnOk'],
      300);
    var Pas := Crudo(Mdir + '\UManejador.pas');
    var Dfm := Crudo(Mdfm);
    J := TJson.De(R);
    Check('T10 set Name Button1 -> BtnOk renombra Button1Click como el IDE: declaracion, cabecera y OnClick', not Fallo(R) and
      Pas.Contains('procedure BtnOkClick(Sender: TObject);') and
      Pas.Contains('procedure TFormManejador.BtnOkClick(Sender: TObject);') and Dfm.Contains('OnClick = BtnOkClick') and
      J['methodsRenamed'].Txt.Contains('Button1Click -> BtnOkClick'), Dice([Copy(R, 1, 500), Cola(Pas, 400)]));
    Check('T10 ...Entrando (nombre propio) se queda, y la llamada del codigo tambien, dicha en usesInCode',
      Dfm.Contains('OnEnter = Entrando') and Pas.Contains('procedure Entrando(Sender: TObject);') and
      Pas.Contains('  Button1Click(nil);') and J['usesInCode'].Txt.Contains('Button1Click(nil)'),
      Dice([J['usesInCode'].Txt, J['methodsWithOldName'].Txt]));
    // T11 medido en el IDE con David (24-oct-2026): el perfil de una plataforma en el Project Manager no se guarda en el
    // proyecto; es UNO por plataforma para todos los proyectos, RemoteProfiles\Default_<plataforma>. view decia profileSource
    // none; el juez del valor, el mismo registro que ve este servidor (el mismo contexto que esta bateria)
    // la version, la de la instalacion que usa el servidor (delphi_installs), no '37.0' a mano: con otra activa se leia el
    // perfil de otro IDE (revisor de baterias de la 1.27)
    var VER := InstalacionActiva(Srv)['version'];
    try
      DelIde := ValorDelIde('RemoteProfiles', 'Default_Linux64');
    except
      DelIde := '';
    end;
    // el FMX de T8, con Linux64 (sin <Profile>: add-platform sin profile=)
    var FXP := Fdir + '\Fx.dproj';
    Llama('delphi_config', ['command', 'add-platform', 'project', FXP, 'platform', 'Linux64']);
    R := Llama('delphi_config', ['command', 'view', 'project', FXP, 'section', 'platforms']);
    var Lin := Primero(TJson.De(R)['platforms'].Lista, function(const P: TJson): Boolean
begin
  Result := (P['name'].Txt = 'Linux64');
end);
    Check(Format('T11 view: Linux64 sin <Profile> en el proyecto dice el perfil que el IDE tiene para la plataforma ' +
        '(ide-default, %s)', [DelIde]), (if (DelIde <> '') then (Lin['profileSource'].Txt = 'ide-default') and
      (Lin['profile'].Txt = DelIde) else (Lin['profileSource'].Txt = 'none')), Dice([Lin.Txt, DelIde, Copy(R, 1, 300)]));
    // T12 David: "hazlo como el IDE" - sin profile= ni <Profile>, el deploy usa el perfil que el IDE tiene para la plataforma
    // y lo pasa por los MISMOS jueces: aqui su host no esta en RemoteHosts y la puerta lo niega antes de compilar. Paraba con
    // "Missing profile name" (tras compilar)
    if DelIde <> '' then
    begin
      R := Llama('delphi_build', ['project', FXP, 'platform', 'Linux64', 'target', 'Deploy'], 900);
      Check(Format('T12 Deploy de Linux64 sin perfil: toma el del IDE (%s) y lo juzga (su host, negado aqui), no ' +
          '"Missing profile name"', [DelIde]), Rechazado(R) and not R.Contains('Missing profile name') and
        R.Contains('RemoteHosts') and R.Contains(Format(SF_BUILD_PERFIL_DEL_IDE_FMT, [DelIde, 'Linux64']).Trim),
        Copy(R, 1, 600));
    end
    else
    begin
      // el salto se VE, no pasa callado (revisor de baterias de la 1.27)
      Writeln('NOTA: T12 no medido: el IDE de esta maquina no tiene perfil por defecto para Linux64');
    end;
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('textos_1230', 'bateria de los textos que mentian (V27, V28)', TTextos1230);

end.
