unit Bat.Designer;

{ E2E battery for v0.52.0-beta - delphi_designer phase 1 (read + lint):
  class metadata from the designer tables (since 1.12.0 read from the source
  of the active Delphi, Lsp.DesignerMetaGen), component tree of text
  designers, one component's block, and the designer lint on demand.

  De tests\python\test_designer.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts,
  Bat.Ide;

{$TEXTBLOCK LF}

type
  TDesigner = class(TPrueba)
  strict private
    function J(const T: string): TJson;
    function Nodos(const N: TJson): TArray<TJson>;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesigner.SitioDelExe: string;
begin
  Result := '';
end;

function TDesigner.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesigner.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TDesigner.Nodos(const N: TJson): TArray<TJson>;
begin
  Result := [N];
  for var H in N['children'].Lista do
    Result := Result + Nodos(H);
end;

procedure TDesigner.Mide;
begin
  // un binario lo convierte el ayudante de 32 bits (V71)
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  // fixtures: a hand-made VCL dfm (valid + broken bits) and a binary one
  var DFM := Base + '\Main.dfm';
  Escribe(DFM, Crlf('''
    object FormMain: TFormMain
      Caption = 'Prueba'
      ClientHeight = 300
      object PanelTop: TPanel
        Align = alTop
        Caption = 'panel'
        object BotonUno: TButton
          Caption = 'Uno'
          Hint = 'D:\datos\ayuda.txt'
          TabOrder = 0
        end
      end
      object EditNombre: TEdit
        Text = 'hola'
      end
    end

    '''));
  var BAD := Base + '\Roto.dfm';
  Escribe(BAD, Crlf('''
    object FormRoto: TFormRoto
      object B1: TButton
        Caption = 'x'
        Alineacion = alTop
        Align = alMarte
      end
      object Raro: TClaseInventada
        Color = clRed
      end
      object ImagenesLista: TImageList
        Left = 320
        Top = 200
      end
    end

    '''));
  var BIN := Base + '\Bin.dfm';
  EscribeCrudo(BIN, 'TPF0'#8'TFormBin'#0);
  // The REAL on-disk shape of a binary .dfm is NOT a raw TPF0 stream: the IDE wraps it in a 16-bit resource header starting
  // $FF (FF 0A 00 + the UPPERCASED form name + the TPF0 stream around offset 19). Measured 2026-08-25: the write layer refused
  // both shapes, but delphi_designer only knew TPF0 - so lint, tree and check-binding happily parsed the commonest binary form
  // as if it were text. Lint answering about garbage is worse than lint refusing.
  var Resbin := Base + '\ResBin.dfm';
  EscribeCrudo(Resbin, 'ÿ'#10#0'FORMBIN'#0#0#0#0'TPF0'#8'TFormBin'#0);
  // info las tablas, listas antes (la primera vez se generan del fuente, y info solo espera un rato): con la cache fria esta
  // bateria dependia de que otra se la hubiera dejado caliente (4-oct-2026)
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('tablas del disenador listas (%s)', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 300));
  end;
  var JLeido := J(Llama('delphi_designer', ['command', 'info', 'class', 'TButton', 'framework', 'vcl']));
  var Props := Cada(JLeido['properties'].Lista, function(const P: TJson): string
begin
  Result := P.Debe('name').Txt;
end);
  Check('info TButton (VCL): Caption y TabOrder publicados', MatchStr('Caption', Props) and MatchStr('TabOrder', Props),
    Copy(JLeido.Txt, 1, 250));
  Check('info: eventos aparte (OnClick)', Alguno(JLeido['events'].Textos, function(const E: string): Boolean
begin
  Result := E.Contains('OnClick');
end), Copy(JLeido['events'].Txt, 1, 200));
  JLeido := J(Llama('delphi_designer', ['command', 'info', 'class', 'TButton', 'framework', 'vcl', 'filter', 'Cap']));
  Check('info con filter acota', (JLeido['total'].Num(99) <= 3) and
    Alguno(JLeido['properties'].Lista, function(const P: TJson): Boolean
begin
  Result := (P.Debe('name').Txt = 'Caption');
end), Copy(JLeido.Txt, 1, 200));
  // TLabel FMX con filter=Font salia vacio y un agente lo leia como un fallo de RTTI (Hermes, 28-sep-2026); la coda a mano
  // "FMX lleva la fuente en TextSettings" lo suplia. Desde la 1.20 el filtro mira un nivel por dentro de las propiedades
  // objeto, y lo encuentra la tabla
  JLeido := J(Llama('delphi_designer', ['command', 'info', 'class', 'TLabel', 'framework', 'fmx', 'filter', 'Font']));
  Check('info TLabel FMX filter=Font: TextSettings.Font por dentro, sin pista (la coda a mano sobra)',
    Alguno(JLeido['properties'].Lista, function(const P: TJson): Boolean
begin
  Result := (P.Debe('name').Txt = 'TextSettings.Font');
end) and not JLeido.Trae('hint'), Copy(JLeido.Txt, 1, 250));
  JLeido := J(Llama('delphi_designer', ['command', 'info', 'class', 'TButton', 'framework', 'vcl', 'filter', 'Colour']));
  Check('info VCL con filter sin resultado: DSGN-048 sin la coda FMX de TextSettings (salia siempre)',
    (JLeido['total'].Num = 0) and Es(JLeido['hint'].Txt, SN_DESIGNER_INFO_FILTRO_VACIO_FMT) and
    not JLeido['hint'].Trae('TextSettings'), Copy(JLeido.Txt, 1, 250));
  var R := Llama('delphi_designer', ['command', 'prop', 'class', 'TButton', 'framework', 'vcl', 'prop', 'Caption', 'filter',
    'x']);
  Check('prop con filter: DSGN-047 nombra classname, el parametro real (decia class)', Rechazado(R) and
    Es(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT) and R.Contains('classname'), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'info', 'class', 'TClaseInventada', 'framework', 'vcl']);
  // el rechazo CONCRETO de la tabla de clases, no uno cualquiera
  Check('info clase desconocida rechazada', Rechazado(R) and Es(R, SR_DESIGNER_CLASS_FMT) and
    R.Contains('"TClaseInventada"') and R.Contains('VCL'), Copy(R, 1, 150));
  JLeido := J(Llama('delphi_designer', ['command', 'info', 'class', 'TLayout', 'framework', 'fmx']));
  Check('info FMX (TLayout)', (JLeido['class'].Txt = 'TLayout') and (JLeido['framework'].Txt = 'FMX'),
    Copy(JLeido.Txt, 1, 150));
  // prop
  JLeido := J(Llama('delphi_designer', ['command', 'prop', 'class', 'TPanel', 'prop', 'Align', 'framework', 'vcl']));
  Check('prop TPanel.Align: enum con miembros', (JLeido['kind'].Txt = 'enum') and JLeido['members'].Trae('alTop'),
    Copy(JLeido.Txt, 1, 250));
  R := Llama('delphi_designer', ['command', 'prop', 'class', 'TPanel', 'prop', 'NoExiste', 'framework', 'vcl']);
  Check('prop inexistente rechazada con pista', Rechazado(R) and Es(R, SR_DESIGNER_PROP_FMT) and R.Contains('info'),
    Copy(R, 1, 200));
  // tree
  JLeido := J(Llama('delphi_designer', ['command', 'tree', 'path', DFM]));
  var Root := JLeido['root'];
  var Kids := Root['children'];
  Check('tree: raiz FormMain', (Root['name'].Txt = 'FormMain') and (Root['class'].Txt = 'TFormMain'), Copy(Root.Txt, 1, 200));
  Check('tree: jerarquia (Panel con Button dentro)', Alguno(Kids.Lista, function(const K: TJson): Boolean
begin
  Result := (K['name'].Txt = 'PanelTop') and Alguno(K['children'].Lista, function(const G: TJson): Boolean
begin
  Result := (G['name'].Txt = 'BotonUno');
end);
end), Copy(Kids.Txt, 1, 300));
  Check('tree: lineas 1-based', Root['line'].Num = 1, Root['line'].Txt);
  Check('tree sin maxdepth: entero, sin nota de corte', not JLeido.Trae('maxDepthNote') and Kids.Algo,
    Copy(JLeido.Txt, 1, 200));
  // maxdepth (nota de Hermes, 4-oct-2026: un form grande daba un arbol enorme)
  JLeido := J(Llama('delphi_designer', ['command', 'tree', 'path', DFM, 'maxdepth', 1]));
  var R1 := JLeido['root'];
  Check('tree maxdepth=1: solo el form, con cuantos hijos tiene y la nota del corte', not R1.Trae('children') and
    (R1['childrenCount'].Num = Length(Kids.Lista)) and MatchStr('DSGN-059', Ids(JLeido['maxDepthNote'].Txt)),
    Copy(JLeido.Txt, 1, 300));
  JLeido := J(Llama('delphi_designer', ['command', 'tree', 'path', DFM, 'maxdepth', 2]));
  var K2 := JLeido['root']['children'];
  Check('tree maxdepth=2: los hijos del form, y el panel dice cuantos lleva dentro',
    Alguno(K2.Lista, function(const K: TJson): Boolean
begin
  Result := (K['name'].Txt = 'PanelTop') and not K.Trae('children') and (K['childrenCount'].Num(0) >= 1);
end), Copy(K2.Txt, 1, 300));
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM, 'maxdepth', -1]);
  Check('tree maxdepth negativo: lo niega la capa de parametros (SYS-016), como todo entero', Rechazado(R) and
    Es(R, SR_SYS_PARAM_VALUE_FMT), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM, 'maxdepth', 2]);
  Check('maxdepth con otro comando: no va con el (DSGN-047)', Rechazado(R) and Es(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT),
    Copy(R, 1, 200));
  // get
  R := Llama('delphi_designer', ['command', 'get', 'path', DFM, 'component', 'BotonUno']);
  Check('get: bloque del componente', R.Contains('BotonUno (TButton)') and R.Contains('Caption = ''Uno'''), Copy(R, 1, 250));
  // (David, revision de la 1.13.0) como delphi_read: cada linea con su numero y tal cual - salia sin numero y ENMASCARADA (una
  // ruta de un valor salia srvd:, y un ancla copiada de ahi no casaba con el disco)
  Check('get: las lineas numeradas como delphi_read, y una ruta de un valor tal cual',
    TRegEx.Match(R, '(?m)^\s*\d+\|\s*Caption = ''Uno''').Success and R.Contains('Hint = ''D:\datos\ayuda.txt''') and
    not R.Contains('srv'), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'get', 'path', DFM, 'component', 'NoEsta']);
  // el form SI se leyo y el componente no esta en el (no un fichero ilegible) la de los comandos que escriben, con los nombres
  // (A16 de la 1.23)
  Check('get: componente inexistente', Rechazado(R) and Es(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and R.Contains('NoEsta') and
    R.Contains('BotonUno'), Copy(R, 1, 300));
  // lint
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('lint limpio en el form bueno, que no tiene .pas: lo dice', Abre(R, SN_DESIGNER_LINT_OK_FMT) and
    R.Contains(SF_DESIGNER_LINT_SIN_PAS), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'lint', 'path', BAD]);
  // una clase DESCONOCIDA no es aviso: los componentes de terceros no estan en las tablas y son legitimos; sus propiedades
  // simplemente no se comprueban los negativos del lint exigen que el lint HAYA CORRIDO sobre ese fichero (su cabecera de
  // avisos): un timeout o un error tampoco nombran clRed
  Check('lint NO inventa avisos dentro de la clase desconocida', Abre(R, SN_DESIGNER_LINT_BAD_FMT) and
    R.Contains('Roto.dfm') and not R.Contains('clRed') and not R.Contains('Color'), Copy(R, 1, 400));
  Check('lint pilla la propiedad no publicada', R.Contains('Alineacion'), Copy(R, 1, 400));
  Check('lint pilla el valor de enum inexistente', R.Contains('alMarte'), Copy(R, 1, 400));
  // field report 2026-08-24: Left/Top on non-visual components are the form designer's own placement - the IDE writes them in
  // every form with a TImageList/TPopupMenu and no class publishes them: pure noise
  Check('lint NO avisa de Left/Top de componentes no visuales', Abre(R, SN_DESIGNER_LINT_BAD_FMT) and
    R.Contains('Roto.dfm') and not R.Contains('"Left"') and not R.Contains('"Top"'), Copy(R, 1, 400));
  // doctrina
  R := Llama('delphi_designer', ['command', 'tree', 'path', BIN]);
  Check('designer binario (TPF0) rechazado', Abre(R, SR_DSGN_BINARIO_DANADO_FMT), Copy(R, 1, 200));
  for var Cmd in ['tree', 'get', 'lint', 'check-binding'] do
  begin
    var Args := Obj(['command', Cmd, 'path', Resbin]);
    if Cmd = 'get' then
      Anade(Args, ['component', 'X']);
    R := Llama('delphi_designer', Args);
    Check('binario envuelto en recurso ($FF) rechazado por ' + Cmd + ' (el mismo mensaje en todos)',
      Abre(R, SR_DSGN_BINARIO_DANADO_FMT), Copy(R, 1, 200));
  end;
  R := Llama('delphi_designer', ['command', 'tree', 'path', Base + '\nx.dfm']);
  Check('fichero inexistente', (Resultado(R) = 'NOT_FOUND') and Es(R, SR_NO_EXISTE_FMT) and R.Contains('nx.dfm'),
    Copy(R, 1, 150));
  R := Llama('delphi_designer', ['command', 'tree', 'path', 'C:\Windows\win.ini']);
  // la puerta que para esta ruta es la JAULA (win.ini esta fuera de las raices)
  Check('fuera de jaula / no designer rechazado', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 150));
  // los de la tabla que los juzga, del fuente: se miraban cuatro
  var Comandos := Copy(Todas(TRegEx.Match(FuenteEntero('Server/Mcp.Tools.Designer.pas'),
    'COMANDOS_DEL_DISENADOR: .*?= \((.*?)\);', [roSingleLine]).Groups[1].Value, '''([\w-]+)'', '''), 0, 14);
  R := Llama('delphi_designer', ['command', 'volar']);
  Check('comando invalido', Es(R, SR_DESIGNER_CMD_FMT) and not SinRespuesta(R), Copy(R, 1, 120));
  // la lista sale de la tabla de comandos (ComandosDeLaTabla): la de a mano no tenia flatten (report de Mistral 5 Nano en el
  // completo de la 1.35, 19-dic)
  Check('comando invalido: la lista nombra TODOS los comandos, flatten tambien (ROJO: faltaba)', (Length(Comandos) = 14) and
    Todos(Comandos, function(const C: string): Boolean
begin
  Result := TRegEx.Match(R, Format('(?<![\w-])%s(?![\w-])', [TRegEx.Escape(C)])).Success;
end), Dice([Junta(Comandos), Copy(R, 1, 300)]));
  // eventos por nombre contra el .pas pareja, en lint, al ESCRIBIR y en insert=metodo hermes 25-sep-2026: OnClick =
  // btnHelpClick con el handler en public (insert=metodo sin visibility lo deja al final de la clase): build verde, "Invalid
  // property value" al cargar el form en Zorin. check-binding ya lo sabia; nadie lo llamaba.
  var EVP := Base + '\UEv.pas';
  var EV := Base + '\UEv.dfm';
  Escribe(EVP, Crlf('''
    unit UEv;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.StdCtrls;

    type
      TFormEv = class(TForm)
        btnOk: TButton;
        btnHelp: TButton;
        btnNada: TButton;
        procedure btnOkClick(Sender: TObject);
      private
        procedure btnHelpClick(Sender: TObject);
      public
        { Public declarations }
      end;

    implementation

    {$R *.dfm}

    procedure TFormEv.btnOkClick(Sender: TObject);
    begin
    end;

    procedure TFormEv.btnHelpClick(Sender: TObject);
    begin
    end;

    end.

    '''));
  Escribe(EV, Crlf('''
    object FormEv: TFormEv
      Caption = 'Ev'
      object btnOk: TButton
        Caption = 'Ok'
        OnClick = btnOkClick
      end
      object btnHelp: TButton
        Caption = '?'
        OnClick = btnHelpClick
      end
      object btnNada: TButton
        Caption = 'x'
        OnClick = btnNadaClick
      end
    end

    '''));
  R := Llama('delphi_designer', ['command', 'lint', 'path', EV]);
  Check('lint: el handler en private se avisa (el cargador solo ve published)', R.Contains('btnHelpClick') and
    R.Contains('is NOT in published'), Copy(R, 1, 600));
  Check('lint: el handler inexistente se avisa', R.Contains('btnNadaClick') and R.Contains('is not declared'), Copy(R, 1, 600));
  Check('lint: el handler published NO se avisa', Abre(R, SN_DESIGNER_LINT_BAD_FMT) and R.Contains('UEv.dfm') and
    not R.Contains('btnOkClick'), Copy(R, 1, 600));
  R := Llama('delphi_edit', ['path', EV, 'old', '    Caption = ''?''', 'new', '    Caption = ''Ayuda''']);
  Check('ESCRIBIR el designer avisa al momento del evento no resoluble', Abre(R, SK_EDIT_ESCRITO_EN_FMT) and
    R.Contains('btnHelpClick') and Es(R, SN_DESIGNER_BINDING_LINT_HEADER), Copy(R, 1, 700));
  R := Llama('delphi_edit', ['path', EVP, 'insert', 'metodo', 'inclass', 'TFormEv', 'code',
    'procedure btnNadaClick(Sender: TObject);'#10'begin'#10'end;']);
  var Src := TextoUtf8(EVP);
  Check('insert=metodo sin visibility + evento cableado en el designer -> published, y lo dice',
    Es(R, SN_PATCH_INSERT_PUBLISHED_BY_EVENT_FMT) and (Src.IndexOf('procedure btnNadaClick') < Src.IndexOf('  private')),
    Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'lint', 'path', EV]);
  Check('tras el insert, el lint ya no avisa de btnNadaClick (y sigue avisando de btnHelpClick)',
    not R.Contains('btnNadaClick') and R.Contains('btnHelpClick'), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('lint de un designer SIN .pas pareja sigue limpio, y dice que no se comparo con una clase (ROJO: "a paired .pas ' +
      'matches"; Haiku, la r5 de la 1.38)', Abre(R, SN_DESIGNER_LINT_OK_FMT) and R.Contains(SF_DESIGNER_LINT_SIN_PAS),
    Copy(R, 1, 300));
  // 1.12.1 (prueba en vivo de la 1.12.0): la linea 'object Nombre: TClase' la leian seis regex con \w ASCII. Un objeto sin
  // nombre o un nombre con acento no casaba, su end descolocaba el anidamiento y el componente de despues se tomaba por el
  // form: nunca se miraba. Ahora UN lector (LineaDeObjeto).
  var ACP := Base + '\UAcento.pas';
  var ACD := Base + '\UAcento.dfm';
  EscribeCrudo(ACP, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UAcento;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, System.Classes;

    type
      TFormAcento = class(TForm)
        lblDirección: TLabel;
      end;

    implementation

    {$R *.dfm}

    end.

    ''')));
  EscribeCrudo(ACD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormAcento: TFormAcento
      Caption = 'A'
      object TMemo
      end
      object btnSinCampo: TButton
        Caption = 'z'
      end
      object lblDirección: TLabel
        Caption = 'x'
      end
      object edtSinCampoÑ: TEdit
        Text = 'y'
      end
    end

    ''')));
  // (18-oct-2026) los que faltan, de una clase que NINGUN campo nombra: con otro campo de su clase, TReader los crea
  // (System.Classes, GetFieldClass) y ya no se avisan
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', ACD]);
  var Faltan := string.Join(' ', TJson.De(R)['componentsWithoutField'].Textos);
  Check('check-binding: tras un objeto SIN nombre, el siguiente se mira (antes se tomaba por el form)',
    Faltan.Contains('btnSinCampo'), Copy(R, 1, 600));
  Check('check-binding: un nombre con acento se lee entero: sin campo se avisa, con campo no',
    Faltan.Contains('edtSinCampoÑ') and not Faltan.Contains('lblDirección'), Copy(R, 1, 600));
  R := Llama('delphi_designer', ['command', 'tree', 'path', ACD]);
  // (el JSON trae el acento escapado: se mira el arbol, no el texto)
  var Pares := Cada(Nodos(TJson.De(R)['root']), function(const X: TJson): string
begin
  Result := X['name'].Txt + '|' + X['class'].Txt;
end);
  Check('tree: el componente de nombre con acento sale con su nombre y su clase',
    MatchStr('lblDirección|TLabel', Pares) and not Alguno(Pares, function(const X: string): Boolean
begin
  Result := EnDos(X, '|')[1].StartsWith('lblDirecci');
end),
    Junta(Pares));
  // 4-oct-2026 (Hermes, VM 13.2, un form de produccion de un proyecto real): lint y check-binding caian con SYS-006 'Index out
  // of bounds (2)' si el .pas tenia una cabecera de clase SIN parentesis detras de class: su ancestro iba en un grupo opcional
  // y Groups[2] no existia (Lsp.Regex). 'class of' no es un bloque; class abstract(TBase) si, con su ancestro.
  var COP := Base + '\UClaseOf.pas';
  var COD := Base + '\UClaseOf.dfm';
  EscribeCrudo(COP, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UClaseOf;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, System.Classes;

    type
      TEsquema = class
      end;
      TEsquemaClass = class of TEsquema;
      TRaiz = class(TForm)
        btnRaiz: TButton;
      end;
      TBase = class abstract(TRaiz)
        btnBase: TButton;
      end;
      TFormClaseOf = class(TBase)
        lblUno: TLabel;
      end;

    implementation

    {$R *.dfm}

    end.

    ''')));
  EscribeCrudo(COD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormClaseOf: TFormClaseOf
      object btnRaiz: TButton
      end
      object btnBase: TButton
      end
      object lblUno: TLabel
      end
      object chkSinCampo: TCheckBox
      end
    end

    ''')));
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', COD]);
  var D := TJson.De(R);
  Check('check-binding: con class of y una clase sin ancestro en el .pas NO cae (SYS-006 Index out of bounds)',
    not Es(R, SR_SYS_TOOL_FAILED_FMT) and not R.Contains('Index out of bounds') and (D['form'].Txt = 'FormClaseOf'),
    Copy(R, 1, 400));
  Check('check-binding: el ancestro de una class abstract(TRaiz) se sigue: el campo de TRaiz cuenta, el que falta se avisa',
    (D['inheritanceChain'].Txt = 'TFormClaseOf -> TBase -> TRaiz') and
    string.Join(' ', D['componentsWithoutField'].Textos).Contains('chkSinCampo') and
    not string.Join(' ', D['componentsWithoutField'].Textos).Contains('btnRaiz'), Copy(R, 1, 500));
  // un ancestro escrito con su unidad (Vcl.Forms.TForm) es una raiz como TForm: no lo era, la clase salia "partial" y lo que
  // falta no se avisaba (revision del 4-oct-2026)
  var NSP := Base + '\UConUnidad.pas';
  var NSD := Base + '\UConUnidad.dfm';
  EscribeCrudo(NSP, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UConUnidad;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls;

    type
      TFormNs = class(Vcl.Forms.TForm)
        lblUno: TLabel;
      end;

    implementation

    {$R *.dfm}

    end.

    ''')));
  EscribeCrudo(NSD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormNs: TFormNs
      object lblUno: TLabel
      end
      object chkFaltaNs: TCheckBox
      end
    end

    ''')));
  D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', NSD]));
  Check('check-binding: class(Vcl.Forms.TForm) es una raiz: no sale partial y lo que falta se avisa',
    not D.Trae('partialNote') and string.Join(' ', D['componentsWithoutField'].Textos).Contains('chkFaltaNs'),
    Copy(D.Txt, 1, 400));
  // una clase SIN cuerpo en la cadena ('TFormBase = class(TForm);') no tiene miembros: se leian como suyos los de la clase de
  // debajo, y un componente sin campo quedaba tapado por el campo de otra clase (revision del 4-oct-2026)
  var SCP := Base + '\USinCuerpo.pas';
  var SCD := Base + '\USinCuerpo.dfm';
  EscribeCrudo(SCP, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit USinCuerpo;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls;

    type
      TFormBaseSc = class(TForm);
      TOtraSc = class(TForm)
        chkAjena: TCheckBox;
      end;
      TFormSc = class(TFormBaseSc)
        lblUno: TLabel;
      end;

    implementation

    {$R *.dfm}

    end.

    ''')));
  EscribeCrudo(SCD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormSc: TFormSc
      object lblUno: TLabel
      end
      object chkAjena: TCheckBox
      end
    end

    ''')));
  D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', SCD]));
  Check('check-binding: una clase sin cuerpo en la cadena no se lleva los campos de la de debajo',
    (D['inheritanceChain'].Txt = 'TFormSc -> TFormBaseSc') and
    string.Join(' ', D['componentsWithoutField'].Textos).Contains('chkAjena'), Copy(D.Txt, 1, 400));
  // 7.1 de la 1.18.0 (sin prueba desde la segunda revision de la 1.17.0): el evento de un ITEM de una coleccion (el OnClick de
  // un TButtonItem) es una propiedad mas: sin su manejador se avisa, con el no
  var ITP := Base + '\UItems.pas';
  var ITD := Base + '\UItems.dfm';
  EscribeCrudo(ITP, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UItems;

    interface

    uses
      Vcl.Forms, Vcl.CategoryButtons, System.Classes;

    type
      TFormItems = class(TForm)
        Cats: TCategoryButtons;
        procedure ItemConManejador(Sender: TObject);
      end;

    implementation

    {$R *.dfm}

    procedure TFormItems.ItemConManejador(Sender: TObject);
    begin
    end;

    end.

    ''')));
  EscribeCrudo(ITD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormItems: TFormItems
      object Cats: TCategoryButtons
        Categories = <
          item
            Caption = 'Uno'
            Items = <
              item
                Caption = 'a'
                OnClick = ItemSinManejador
              end
              item
                Caption = 'b'
                OnClick = ItemConManejador
              end>
          end>
      end
    end

    ''')));
  D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', ITD]));
  var Sin := string.Join(' ', D['eventsWithoutMethod'].Textos);
  Check('check-binding: el evento de un item de una coleccion sin su manejador se avisa (y el que lo tiene no)',
    D['clean'].No and Sin.Contains('ItemSinManejador') and not Sin.Contains('ItemConManejador'), Copy(D.Txt, 1, 500));
  // y un segundo objeto de FUERA (dos raices pegadas): lo de detras no se lee; se reasignaba la raiz y la primera se perdia
  // (segunda revision de la 1.17.0)
  var DRD := Base + '\UDosRaices.dfm';
  EscribeCrudo(DRD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormDos: TFormDos
      object BtnUno: TButton
      end
    end
    object FormOtra: TFormOtra
      object BtnDos: TButton
      end
    end

    ''')));
  var Raiz := TJson.De(Llama('delphi_designer', ['command', 'tree', 'path', DRD]))['root'];
  Check('tree: con dos raices pegadas manda la primera, con sus hijos, y lo de detras no se lee',
    (Raiz['name'].Txt = 'FormDos') and Iguales(Raiz.TextosDe(['children', 'name']), ['BtnUno']), Copy(Raiz.Txt, 1, 300));
  R := Llama('delphi_designer', ['command', 'lint', 'path', COD]);
  // (y llega al binding: el aviso del componente sin campo sale tambien sin tabla)
  Check('lint: con class of en el .pas NO cae y mira el form contra su clase', not R.Contains('Index out of bounds') and
    not Es(R, SR_SYS_TOOL_FAILED_FMT) and R.Contains('chkSinCampo'), Copy(R, 1, 300));
  // los avisos del enlace form-clase decian "line N of the .dfm" tambien de un .fmx (medido el 14-oct en un DSGN-021 de un
  // form FMX; 1.18.3): dicen el fichero del form. Un TActionList sin campo, no un TLabel: desde el hecho R (18-oct-2026) un
  // TLabel sin campo no avisa porque FMX.StdCtrls lo registra al ejecutar (RegisterFmxClasses) y TReader lo crea igual; a
  // TActionList y TImageList no los registra nadie (medido con check-binding sobre diez clases FMX)
  var FXP := Base + '\UFmxSinCampo.pas';
  var FXD := Base + '\UFmxSinCampo.fmx';
  EscribeCrudo(FXP, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UFmxSinCampo;

    interface

    uses
      FMX.Forms, FMX.ActnList, System.Classes;

    type
      TFormFx = class(TForm)
      end;

    implementation

    {$R *.fmx}

    end.

    ''')));
  EscribeCrudo(FXD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormFx: TFormFx
      object ActionsFx: TActionList
        Left = 8
      end
    end

    ''')));
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', FXD]);
  Check('check-binding de un .fmx: el aviso nombra el fichero del form, no ".dfm"', R.Contains('ActionsFx') and
    not R.Contains('.dfm'), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'totext', 'path', BIN]);
  // aceptado = llego al conversor (el BIN de prueba esta danado: lo dice el)
  Check('to-text sin guion (totext) se acepta como alias: no es "comando invalido"', not Es(R, SR_DESIGNER_CMD_FMT) and
    R.Contains('could not convert it to text'), Copy(R, 1, 200));
  Cierra(Srv);
  // con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
end;

initialization
  Apunta('designer', 'designer battery', TDesigner);

end.
