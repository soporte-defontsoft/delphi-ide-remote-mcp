unit Bat.InformeFlashnext132;

{ 1.32: lo que servia del informe del arnes de 92 preguntas de Hermes con qwen3.8-flash-next-unsloth-ud-q4_k_xl
  (Basalt, 5-dic-2026), medido en sus CSV: los cuatro codigos que eran el 73 % de los errores del MCP y el vault, que no
  se uso ninguna vez. Las llamadas son las del informe, con las rutas del IDE de esta maquina.

    F1 search de un fuente del IDE con la carpeta adivinada (rtl\common\System.SysUtils.pas): WS-008 y WS-025 con la real
    F2 ...con la unidad sin su espacio de nombres (FMX\Types.pas) y una CARPETA que es una unidad (FMX\Controls)
    F2b el paso 3, por las unidades de la biblioteca: SysUtils.pas -> System.SysUtils.pas con el nombre como en el
        disco; Types.pas (FMX.Types, System.Types...) son demasiadas y no se dice ninguna
    F3 read de un fuente del IDE adivinado (rtl\common\System.pas): LSP-011 y WS-025
    F3b (revisor del paisaje de la 1.31.1) las otras tools que LEEN dicen WS-025 igual: fetch (WS-013), el origen de
        una copia (FILE-024) y el form que el designer previsualiza (SYS-012)
    F4 control: lo que no hay (System.Date.pas) y lo que no es del IDE (la jaula) siguen sin WS-025; la ruta buena busca
    F5 TEST-018 dice el camino de una llamada (save-as)
    F6 create kind=unit con un dir ABSOLUTO que es la carpeta del proyecto, o esta dentro: se crea ahi
    F7 control: un dir absoluto FUERA del proyecto sigue siendo CREATE-001
    F7b el contrato de dir y CREATE-001 dicen que la absoluta DENTRO del proyecto vale (dirigido de la 1.31.1)
    F8 docs con la unidad equivocada (FMX.Types.TControl.HitTest) o con "_" (TList_.Sort): la pagina, con DOCS-018
    F9 control: una unidad sola (FMX.Editors) sigue en DOCS-006, y una consulta que acierta no lleva DOCS-018
    F10 delphi_workspace dice el vault (WS-026) si el workspace lo tiene, y nada si no

  ROJAS contra la 1.31.0: F1, F2, F3, F3b, F5, F6, F8, F10.

  De tests\python\test_informe_flashnext_132.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TInformeFlashnext132 = class(TPrueba)
  strict private
    function Trae(const R: string; const Trozos: TArray<string>): Boolean;
  public
    procedure Mide; override;
  end;

{ Que la respuesta nombre esa ruta (por sus ultimos tramos, sin mirar la caja). }
function TInformeFlashnext132.Trae(const R: string; const Trozos: TArray<string>): Boolean;
begin
  Result := Todos(Trozos, function(const T: string): Boolean
begin
  Result := R.ToLower.Contains(T.ToLower);
end);
end;

procedure TInformeFlashnext132.Mide;
begin
  var Vault := Base + '\vault';
  CreaCarpeta(Vault);
  Escribe(Vault + '\MEMORY.md', Crlf('# Indice'#10));
  Arranca(['DELPHI_MCP_ALLOW_TESTS=1', 'DELPHI_MCP_VAULT_PATH=' + Vault], 240);
  var IDE := RaizDelIde(Srv);
  var SRC := IDE + '\source';
  Check('fixture: la instalacion del IDE tiene su fuente (rtl\sys\System.SysUtils.pas, fmx\FMX.Types.pas, ' +
      'vcl\ColorPP.dfm de F3b)', TFile.Exists(SRC + '\rtl\sys\System.SysUtils.pas') and
    TFile.Exists(SRC + '\fmx\FMX.Types.pas') and TFile.Exists(SRC + '\vcl\ColorPP.dfm'), SRC);
  var R := Llama('delphi_search', ['root', SRC + '\rtl\common\System.SysUtils.pas', 'query', 'x']);
  Check('F1 search con la carpeta adivinada: WS-008 y WS-025 con rtl\sys\System.SysUtils.pas',
    Abre(R, SR_WS_DIR_NOT_FOUND_FMT) and Es(R, SN_WS_FUENTE_PARECIDA_FMT) and Trae(R, ['rtl\sys\System.SysUtils.pas']),
    Copy(R, 1, 500));
  var A := Llama('delphi_search', ['root', SRC + '\FMX\Types.pas', 'query', 'x']);
  var B := Llama('delphi_search', ['root', SRC + '\FMX\Controls', 'query', 'x']);
  Check('F2 FMX\Types.pas -> FMX.Types.pas; la carpeta FMX\Controls -> FMX.Controls.pas', Es(A, SN_WS_FUENTE_PARECIDA_FMT) and
    Trae(A, ['fmx\FMX.Types.pas']) and Es(B, SN_WS_FUENTE_PARECIDA_FMT) and Trae(B, ['fmx\FMX.Controls.pas']),
    Dice([Copy(A, 1, 300), Copy(B, 1, 300)]));
  A := Llama('delphi_search', ['root', SRC + '\rtl\nada\sysutils.pas', 'query', 'x']);
  B := Llama('delphi_search', ['root', SRC + '\rtl\nada\Types.pas', 'query', 'x']);
  Check('F2b paso 3: sysutils.pas -> System.SysUtils.pas (como en el disco); Types.pas, demasiadas: ninguna',
    Es(A, SN_WS_FUENTE_PARECIDA_FMT) and A.Contains('System.SysUtils.pas') and Abre(B, SR_WS_DIR_NOT_FOUND_FMT) and
    not Es(B, SN_WS_FUENTE_PARECIDA_FMT), Dice([Copy(A, 1, 400), Copy(B, 1, 300)]));
  R := Llama('delphi_read', ['path', SRC + '\rtl\common\System.pas']);
  Check('F3 read de un fuente adivinado: LSP-011 y WS-025 con rtl\sys\System.pas', Abre(R, SR_LSP_NO_FILE_FMT) and
    Es(R, SN_WS_FUENTE_PARECIDA_FMT) and Trae(R, ['rtl\sys\System.pas']), Copy(R, 1, 400));
  var Guess := SRC + '\rtl\common\System.pas';
  A := Llama('delphi_fetch', ['path', Guess]);
  B := Llama('delphi_move', ['path', Guess, 'dest', Jaula + '\System.pas', 'copy', True]);
  var C := Llama('delphi_designer', ['command', 'preview', 'path', SRC + '\rtl\ColorPP.dfm']);
  Check('F3b fetch, el origen de una copia y el preview del designer: su "no existe" con WS-025',
    Abre(A, SR_WS_NO_EXISTE_FMT) and Es(A, SN_WS_FUENTE_PARECIDA_FMT) and Trae(A, ['rtl\sys\System.pas']) and
    Abre(B, SR_FILE_NO_EXISTE_ORIGEN_FMT) and Es(B, SN_WS_FUENTE_PARECIDA_FMT) and Trae(B, ['rtl\sys\System.pas']) and
    not Existe(Jaula + '\System.pas') and Abre(C, SR_NO_EXISTE_FMT) and Es(C, SN_WS_FUENTE_PARECIDA_FMT) and
    Trae(C, ['vcl\ColorPP.dfm']), Dice([Copy(A, 1, 300), Copy(B, 1, 300), Copy(C, 1, 300)]));
  A := Llama('delphi_search', ['root', SRC + '\rtl\common\System.Date.pas', 'query', 'x']);
  B := Llama('delphi_search', ['root', Jaula + '\rtl\System.SysUtils.pas', 'query', 'x']);
  C := Llama('delphi_search', ['root', SRC + '\rtl\sys\System.SysUtils.pas', 'query', 'function TryStrToInt(', 'maxresults',
    2]);
  Check('F4 control: lo que no hay y lo de la jaula sin WS-025; la ruta buena busca', Abre(A, SR_WS_DIR_NOT_FOUND_FMT) and
    not Es(A, SN_WS_FUENTE_PARECIDA_FMT) and Abre(B, SR_WS_DIR_NOT_FOUND_FMT) and not Es(B, SN_WS_FUENTE_PARECIDA_FMT) and
    not Fallo(C) and C.Contains('TryStrToInt'), Dice([Copy(A, 1, 200), Copy(B, 1, 200), Copy(C, 1, 200)]));
  var Proy := Jaula + '\chk';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'SearchUrlCheck', 'dir', Proy]);
  var DPR := Proy + '\SearchUrlCheck.dpr';
  R := Llama('delphi_test', ['command', 'run', 'project', DPR], 300);
  Check('F5 TEST-018 dice el camino de una llamada: delphi_config command=save-as project=<su .dproj>',
    Es(R, SR_TEST_NOTATEST_FMT) and R.Contains('command=save-as') and R.Contains('project='), Copy(R, 1, 400));
  var U1 := Llama('delphi_create', ['kind', 'unit', 'name', 'UnoAbs', 'project', DPR, 'dir', Proy]);
  var U2 := Llama('delphi_create', ['kind', 'unit', 'name', 'DosAbs', 'project', DPR, 'dir', Proy + '\Dominio']);
  var DprLeido := TextoUtf8(DPR);
  Check('F6 create kind=unit con dir ABSOLUTO = la carpeta del proyecto, o dentro: se crea ahi y se registra',
    not Fallo(U1) and TFile.Exists(Proy + '\UnoAbs.pas') and not Fallo(U2) and TFile.Exists(Proy + '\Dominio\DosAbs.pas') and
    DprLeido.Contains('UnoAbs in ''UnoAbs.pas''') and DprLeido.Contains('DosAbs in ''Dominio\DosAbs.pas'''),
    Dice([Copy(U1, 1, 200), Copy(U2, 1, 200), Cola(DprLeido, 300)]));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'Fuera', 'project', DPR, 'dir', Jaula + '\otro']);
  Check('F7 control: un dir absoluto FUERA del proyecto sigue siendo CREATE-001', Abre(R, SR_CREATE_SUBDIR_REL_FMT) and
    not Existe(Jaula + '\otro'), Copy(R, 1, 300));
  // F7b (dirigido de la 1.31.1 con qwen4-35b-a3b-nvfp4, punto 4): el contrato de dir y la propia CREATE-001 seguian diciendo
  // "no drive, no absolute path" cuando F6 ya la aceptaba dentro del proyecto: una descripcion que miente
  var Ayuda := TJson.De(Llama('delphi_help', ['command', 'tool', 'name', 'delphi_create']));
  var DescDir := Ayuda['parameters']['properties']['dir']['description'];
  Check('F7b el contrato de dir y CREATE-001 dicen que vale la absoluta DENTRO del proyecto (ROJO contra b8214062: "no ' +
      'absolute path" en los dos)', DescDir.Trae('absolute inside it') and not DescDir.Trae('no absolute path') and
    R.Contains('inside the project folder') and not R.Replace(#10, ' ').Contains('no absolute path'),
    Dice([DescDir.Txt, Copy(R, 1, 400)]));
  A := TJson.De(Llama('delphi_docs', ['command', 'search', 'query', 'FMX.Types.TControl.HitTest', 'framework', 'fmx'])).Txt;
  B := TJson.De(Llama('delphi_docs', ['command', 'search', 'query', 'System.Generics.Collections.TList_.Sort'])).Txt;
  var IdsA := Cada(TJson.De(A)['results'].Lista, function(const X: TJson): string
begin
  Result := X['id'].Txt;
end);
  var IdsB := Cada(TJson.De(B)['results'].Lista, function(const X: TJson): string
begin
  Result := X['id'].Txt;
end);
  Check('F8 docs con la unidad equivocada o con "_": la pagina buena, y DOCS-018 dice con que se busco',
    Alguno(IdsA, function(const I: string): Boolean
begin
  Result := I.Contains('FMX.Controls.TControl.HitTest');
end) and Es(TJson.De(A)['searchNote'].Txt, SN_DOCS_SIN_LA_UNIDAD_FMT) and Alguno(IdsB, function(const I: string): Boolean
begin
  Result := I.Contains('TList.Sort');
end) and Es(TJson.De(B)['searchNote'].Txt, SN_DOCS_SIN_LA_UNIDAD_FMT),
  Dice([Junta(Copy(IdsA, 0, 3)), Junta(Copy(IdsB, 0, 3)), TJson.De(A)['searchNote'].Txt, TJson.De(B)['searchNote'].Txt]));
  A := Llama('delphi_docs', ['command', 'search', 'query', 'FMX.Editors']);
  B := TJson.De(Llama('delphi_docs', ['command', 'search', 'query', 'System.SysUtils.FormatDateTime'])).Txt;
  Check('F9 control: una unidad sola sigue en DOCS-006; una consulta que acierta no lleva DOCS-018',
    Abre(A, SR_DOCS_NADA_FMT) and TJson.De(B)['results'].Algo and not B.Contains('searchNote'),
    Dice([Copy(A, 1, 200), Copy(B, 1, 200)]));
  var W := TJson.De(Llama('delphi_workspace', []));
  Check('F10a delphi_workspace dice el vault del workspace (WS-026, de solo lectura por defecto)',
    Es(W['vault'].Txt, SN_WS_VAULT_FMT) and W['vault'].Trae('read-only'), W['vault'].Txt);
  Arranca;
  W := TJson.De(Llama('delphi_workspace', []));
  Check('F10b control: sin vault, delphi_workspace no lo menciona', W['roots'].Algo and not W.Trae('vault'), Junta(W.Textos));
end;

initialization
  Apunta('informe_flashnext_132', 'lo que servia del informe del arnes de Hermes con Flash Next 1.32', TInformeFlashnext132);

end.
