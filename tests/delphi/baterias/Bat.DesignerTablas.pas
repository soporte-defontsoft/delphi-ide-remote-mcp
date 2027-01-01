unit Bat.DesignerTablas;

{ E2E battery for v1.12.0 - the designer tables come from the SOURCE of the
  active Delphi (Lsp.DesignerMetaGen), not from units compiled into the exe:
  the table of each framework lands in the server's cache with the fingerprint
  of that source in its name; info knows the data components (and whatever was
  installed from source); prop no longer answers a runtimeClass; going down a
  class-typed property the lint accepts what a DESCENDANT of the declared type
  publishes (TLabel.TextSettings declares TTextSettings, which publishes
  nothing, and holds a TLabelTextSettings) and still warns about what no class
  of that family publishes; TBitBtn.Style is the TButtonStyle of Vcl.Buttons.

  The 1.12.0 review added: the server's cache is ITS OWN here (LOCALAPPDATA of
  the battery: with the real one, a check could pass on a table another exe
  left); whoever asks never generates (an edit says it did not check, DSGN-052,
  apart from the EDIT-076 header and without "try again"); while a new table
  is generated the previous one answers; the purge deletes what is old, the
  leftover intermediates of a writer that died and the tables of an
  uninstalled Delphi, and keeps what is
  recent and what a NEWER server wrote; what a class streams by code
  (DefineProperties: Left/Top, Explicit*) and the root object of a form are
  not warned about; info says what a class streams by code and, for one that
  publishes nothing, what its descendants publish.

  1.13.0 (4-oct-2026): the header names the platform the source was read for
  (the one of the installation's IDE: Win32 with bin/bds.exe, the usual one,
  Win64 when there is only bin64/bds.exe); a
  table that is there but cannot be read says DSGN-054 and does not judge; a
  generation that fails says DSGN-053 and is remembered for a while (both
  rules had no check).

  Measured on 3-oct-2026 against the RTTI tables of 1.11.3: 100 % of the
  properties identical (VCL 7.117, FMX 11.779) - designer-meta-por-version in
  the vault. This battery checks what an agent sees.

  De tests\python\test_designer_tablas.py. }

interface

implementation

uses
  System.JSON, System.Classes, Winapi.Windows, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}


{$TEXTBLOCK LF}

const
  TOKEN = 'designer-tablas';
  // Marca solo en la que debe contestar (TablaAnterior: misma build y generacion, la mas reciente); con la misma en las tres, "contesta la de antes" pasaba
  // conteste cual contestase (revisor de baterias de la 1.27)
  FALSA = '''
    # falsa
    C Vcl.StdCtrls:TButton
    P Vcl.StdCtrls:TButton Caption o TCaption
    P Vcl.StdCtrls:TButton Marca o Integer

    ''';
  HUELLA_VIEJA = 'aaaaaaaaaaaa';
  HUELLA_RECIENTE = 'bbbbbbbbbbbb';
  HUELLA_NUEVA = 'cccccccccccc';

type
  TDesignerTablas = class(TPrueba)
  strict private
    Appdata, Cache: string;
    Version, Build: string;
    Generacion: Integer;
    Primera, Botones: string; // los .dfm que se usan en mas de un punto
    { El entorno con la zona de biblioteca APAGADA, como en un workspace con nombre que no la declara: el generador lee las fuentes de la VCL y la FMX de la
      instalacion por la puerta con los lugares del MOTOR (el IDE y su biblioteca), no por la jaula. Con la zona encendida la jaula ya las dejaba leer y su
      mutante (leer por la jaula) seguia verde (P2 de la 1.18.0). }
    function Entorno: TArray<string>;
    function Dis(const AArgs: array of const): string;
    function Info(const AClase, AMarco: string; const AFiltro: string = ''): string;
    function DeAhora(const AMarco: string = 'vcl|fmx'): TArray<string>;
    function Planta(const AHuella, ATexto: string; AMas: Integer; AVieja: Boolean): string;
    procedure MideLaCacheVacia;
    procedure MideLaCache(const AViejo, AFresco: string);
    procedure MideInfo;
    procedure MideElLint;
    procedure MideLaDeAntes;
    procedure MideLaQueNoSeLee;
    procedure MideLaQueFalla;
    function NoEspero(const ANombre, AAppdata, AEtiqueta: string; AArgs: TJSONObject; const ANuevo: string): string;
    procedure MideElCerrojo;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

{ El preview de DSGN-206 (1.30.0) lleva sus renderizadores. }
function TDesignerTablas.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerTablas.Entorno: TArray<string>;
begin
  Result := ['LOCALAPPDATA=' + Appdata, 'DELPHI_MCP_LIBRARY_ZONE=0'];
end;

function TDesignerTablas.Dis(const AArgs: array of const): string;
begin
  Result := Llama('delphi_designer', AArgs);
end;

function TDesignerTablas.Info(const AClase, AMarco, AFiltro: string): string;
begin
  var Args := Obj(['command', 'info', 'classname', AClase, 'framework', AMarco]);
  if AFiltro <> '' then
    Args.AddPair('filter', AFiltro);
  Result := Llama('delphi_designer', Args);
end;

{ La respuesta (o un trozo suyo) trae una propiedad con ese nombre. }
function TraeProp(const AResp, ANombre: string): Boolean;
begin
  Result := Alguno(TJson.De(AResp)['properties'].Lista,
    function(const P: TJson): Boolean
    begin
      Result := P['name'].Txt = ANombre;
    end);
end;

{ Las tablas de ESTA instalacion que hay en la cache, sin las plantadas. }
function TDesignerTablas.DeAhora(const AMarco: string): TArray<string>;
begin
  var Patron := PatronDeTablas(Version, AMarco);
  Result := LosQue(Nombres(Cache),
    function(const N: string): Boolean
    begin
      Result := TRegEx.IsMatch(N, Patron) and not TraeAlguna(N, [HUELLA_VIEJA, HUELLA_RECIENTE, HUELLA_NUEVA]);
    end);
end;

{ Una tabla de otra huella, de AMas generaciones despues; AVieja, escrita hace dos horas. Su nombre. }
function TDesignerTablas.Planta(const AHuella, ATexto: string; AMas: Integer; AVieja: Boolean): string;
begin
  Result := NombreDeTabla(Version, Build, 'vcl', AHuella, Generacion + AMas);
  Escribe(Cache + '\' + Result, Crlf(ATexto));
  if AVieja then
    Envejece(Cache + '\' + Result, 7200);
end;

procedure TDesignerTablas.Mide;
begin
  Appdata := Base + '\appdata';
  Cache := Appdata + '\DelphiLspMcp\designer';
  // un intermedio de un escritor que murio a medias y uno de uno vivo (V17 de la 1.23)
  var Viejo, Fresco: string;
  PlantaIntermedios(Cache, Viejo, Fresco);
  MideLaCacheVacia;
  MideLaCache(Viejo, Fresco);
  MideInfo;
  MideElLint;
  Cierra(Srv);
  MideLaDeAntes;
  Cierra(Srv);
  MideLaQueNoSeLee;
  MideLaQueFalla;
  MideElCerrojo;
end;

{ 1) cache VACIA: la primera edicion de un form no espera a la tabla ni la genera: lo escribe y dice que no lo valido, aparte de los avisos y sin "vuelve a
  llamar" (en una edicion, repetirla insertaria otra vez). }
procedure TDesignerTablas.MideLaCacheVacia;
begin
  Primera := Jaula + '\Primera.dfm';
  Escribe(Primera, Crlf('object FormPrimera: TFormPrimera'#10'  Caption = ''uno'''#10'end'#10));
  Arranca(Entorno);
  var R := Llama('delphi_edit', ['path', Primera, 'old', '  Caption = ''uno''', 'new', '  Caption = ''dos''']);
  Check('cache vacia: la edicion se escribe', TalCual(Primera).Contains('Caption = ''dos'''), Copy(R, 1, 300));
  // (su cola del catalogo: '. The edit itself is done: do not repeat it.')
  Check('cache vacia: la edicion dice que no valido (DSGN-052) y que no se repita', Es(R, SN_DESIGNER_LINT_SIN_TABLA_FMT) and
    R.Contains(TrozoDeFormato(SN_DESIGNER_LINT_SIN_TABLA_FMT, -1)), Copy(R, 1, 600));
  Check('cache vacia: la nota no va bajo la cabecera de avisos del disenador (EDIT-076)', not Es(R, SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT), Copy(R, 1, 600));
  // 2) info espera a la que se esta generando (en segundo plano: segundos) y contesta del fuente
  R := EsperaInfo(Srv, ['command', 'info', 'classname', 'TButton', 'framework', 'vcl', 'filter', 'Caption'], 'Caption');
  Check('info TButton (VCL): contesta de la tabla del Delphi activo', TraeProp(R, 'Caption'), Copy(R, 1, 400));
  Check('info: la nota dice que sale del fuente del Delphi activo (DSGN-018)', Abre(TJson.De(R)['note'].Txt, SN_DESIGNER_INFO_NOTE), Copy(R, 1, 400));
end;

{ 3) la cache: una tabla por marco de ESTA instalacion, con la huella del fuente en el nombre y una cabecera que dice de donde salio y quien la hizo. }
procedure TDesignerTablas.MideLaCache(const AViejo, AFresco: string);
begin
  Version := TJson.De(Llama('delphi_workspace', []))['activeDelphi'].Txt;
  var Patron := PatronDeTablas(Version); // EL lector del nombre de una tabla (revisor de baterias de la 1.31.1)
  var Marcos: TArray<string> := nil;
  for var N in DeAhora do
  begin
    var M := TRegEx.Match(N, Patron);
    Marcos := Marcos + [M.Groups[2].Value];
    Build := M.Groups[1].Value;
    Generacion := StrToInt(M.Groups[4].Value);
  end;
  Check(Format('cache: las tablas VCL y FMX de la %s, con su huella en el nombre', [Version]), Iguales(Ordena(Marcos), ['fmx', 'vcl']),
    Copy(Junta(Nombres(Cache)), 1, 400));
  var Cab := '';
  for var N in DeAhora('vcl') do
    Cab := Lineas(TextoUtf8(Cache + '\' + N))[0];
  // la cabecera por SU formato, el del generador (CABECERA_DE_TABLA_FMT de Lsp.DesignerMetaGen), no por su ingles: marco, version, build, compilador y
  // plataforma, unidades, carpetas, ms, servidor, generacion
  var C := TRegEx.Match(Cab, '^' + PatronDeFormato(CadenaDelFuente('Server/Lsp.DesignerMetaGen.pas', 'CABECERA_DE_TABLA_FMT')) + '\s*$');
  Check('cache: la cabecera dice de que build salio y que servidor la genero', C.Success and (C.Groups[1].Value = 'VCL') and (C.Groups[2].Value = Version) and
    (C.Groups[3].Value <> '') and (C.Groups[9].Value <> ''), Copy(Cab, 1, 250));
  Check('cache: la cabecera dice con que plataforma se leyo el fuente (la del IDE)', C.Success and TRegEx.IsMatch(C.Groups[4].Value, '\A[\d.]+\z') and
    MatchStr(C.Groups[5].Value, ['Win32', 'Win64']), Copy(Cab, 1, 250));
  // la purga de la cache, al generar, quita el intermedio viejo por SU lector (buscaba '.tmp', que ya no escribe nadie) y deja el de un escritor vivo (V17
  // de la 1.23)
  Check('cache: la purga quita el intermedio de un escritor muerto y deja el de uno vivo', not Existe(AViejo) and Existe(AFresco), Junta(Nombres(Cache)));
end;

procedure TDesignerTablas.MideInfo;
begin
  // 4) lo que antes no estaba: los componentes de datos del propio RAD Studio
  var R := Info('TDataSource', 'vcl');
  Check('info TDataSource: los componentes de datos estan (antes, DSGN-015)', TraeProp(R, 'DataSet'), Copy(R, 1, 300));
  R := Info('TClaseInventada', 'vcl');
  Check('info de una clase que no existe: DSGN-015 NOT_FOUND', Es(R, SR_DESIGNER_CLASS_FMT), Copy(R, 1, 200));
  // 5) info dice lo que una clase guarda por codigo, y de una que no publica nada, lo que publican sus descendientes
  R := Info('TComponent', 'vcl');
  var PorCodigo := TJson.De(R)['definedByCode'].Textos;
  Check('info TComponent: definedByCode trae Left y Top (DefineProperties)', MatchStr('Left', PorCodigo) and MatchStr('Top', PorCodigo), Copy(R, 1, 300));
  R := Info('TTextSettings', 'fmx');
  Check('info TTextSettings (FMX): lo que publican sus descendientes (DSGN-057)', TJson.De(R)['descendantsPublish'].Txt.Contains('Trimming') and
    Es(TJson.De(R)['descendantsNote'].Txt, SN_DESIGNER_INFO_FAMILIA_FMT), Copy(R, 1, 400));
  // 6) prop: el tipo declarado, sin runtimeClass (el dato "A" se fue con el volcador)
  R := Dis(['command', 'prop', 'classname', 'TLabel', 'framework', 'fmx', 'prop', 'TextSettings']);
  Check('prop TLabel.TextSettings (FMX): clase TTextSettings', TJson.De(R)['type'].Txt = 'TTextSettings', Copy(R, 1, 300));
  Check('prop: ya no hay runtimeClass', not Fallo(R) and not TJson.De(R).Trae('runtimeClass'), Copy(R, 1, 300));
end;

{ Un aviso del lint trae todo eso en la misma linea. }
function Avisa(const ALineas, ATrozos: TArray<string>): Boolean;
begin
  Result := Alguno(ALineas,
    function(const X: string): Boolean
    begin
      Result := TraeTodas(X, ATrozos);
    end);
end;

procedure TDesignerTablas.MideElLint;
begin
  // 7) el lint FMX: lo que publica un descendiente del tipo declarado no se niega; lo que no publica nadie de la familia, si. Y los nombres VIEJOS de FMX:
  // TTextControl los lee por compatibilidad con un ayudante (TTextPropLoader: Font.Size, Font.Family...), asi que un TLabel con Font.Size CARGA; Font.Color no
  // lo lee nadie, y Color solo TText (con TTextPropLoaderEx): en un TButton es el VCL-ismo de siempre
  var Etiqueta := Jaula + '\Etiqueta.fmx';
  Escribe(Etiqueta, Crlf('''
    object FormEtiqueta: TFormEtiqueta
      object Label1: TLabel
        TextSettings.Trimming = Character
        TextSettings.Fnt.Size = 12.000000000000000000
        Font.Size = 12.000000000000000000
        Font.Color = claRed
      end
      object Button1: TButton
        Color = claRed
      end
    end

    '''));
  var R := Dis(['command', 'lint', 'path', Etiqueta]);
  var L := Lineas(R);
  Check('lint FMX: TextSettings.Trimming (de un descendiente) no se avisa', not Fallo(R) and not Avisa(L, ['TextSettings.Trimming']), Copy(R, 1, 900));
  // ' nor in any class that descends from it, ...', de su formato (SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT)
  Check('lint FMX: TextSettings.Fnt (de nadie de la familia) se avisa', Avisa(L, ['"Fnt"', TrozoDeFormato(SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT, 2)]),
    Copy(R, 1, 900));
  Check('lint FMX: Font.Size en un TLabel no se avisa (lo lee TTextControl por compatibilidad)', not Avisa(L, ['Font.Size']), Copy(R, 1, 900));
  Check('lint FMX: Font.Color en un TLabel se avisa (no lo lee nadie)', Avisa(L, ['Font.Color', '"Font"']), Copy(R, 1, 900));
  Check('lint FMX: Color en un TButton se avisa (solo lo lee TText)', Avisa(L, ['Color = claRed', '"Color"', 'TButton']), Copy(R, 1, 900));
  // 8) el lint VCL: TBitBtn.Style es el TButtonStyle de Vcl.Buttons, no el anidado de TCustomButton (bsSplitButton es de ese otro); y lo que el IDE escribe
  // sin publicarlo (la raiz del form, Left/Top de un no visual, los Explicit*) no se avisa
  Botones := Jaula + '\Botones.dfm';
  Escribe(Botones, Crlf('''
    object FormBotones: TFormBotones
      TextHeight = 13
      PixelsPerInch = 96
      object Bit1: TBitBtn
        Style = bsNew
        ExplicitLeft = 5
      end
      object Bit2: TBitBtn
        Style = bsSplitButton
      end
      object ImageList1: TImageList
        Left = 10
        Top = 20
      end
    end

    '''));
  R := Dis(['command', 'lint', 'path', Botones]);
  Check('lint VCL: TBitBtn Style = bsNew es valido', not R.Contains('bsNew"'), Copy(R, 1, 600));
  Check('lint VCL: bsSplitButton no es de su TButtonStyle (y dice los validos)', R.Contains('bsSplitButton') and R.Contains('bsAutoDetect'), Copy(R, 1, 600));
  Check('lint VCL: ni la raiz (TextHeight, PixelsPerInch) ni lo guardado por codigo (Left/Top de un TImageList, ExplicitLeft) se avisan', not TraeAlguna(R,
    ['"TextHeight"', '"PixelsPerInch"', '"Left"', '"Top"', '"ExplicitLeft"']), Copy(R, 1, 900));
  Check('lint VCL: un solo aviso (el de bsSplitButton)', Es(R, SN_DESIGNER_LINT_BAD_FMT) and R.Contains(' 1 designer'), Copy(R, 1, 600));
end;

{ 9) la purga y la tabla de antes. Se quitan las de ahora (se regeneran) y se plantan: una de otra huella de HACE DOS HORAS (se borra), otra de otra huella de
  AHORA (se queda: otro proceso puede estar usandola, y es la que contesta mientras se genera la nueva), una de una generacion MAS NUEVA vieja (es de otro
  servidor: se queda), la de un Delphi que no esta (se borra al arrancar). Los intermedios de un escritor muerto, en el 3: aqui se plantaba un .tmp, que no
  escribe nadie desde el escritor atomico (V17 de la 1.23). }
procedure TDesignerTablas.MideLaDeAntes;
begin
  for var N in DeAhora do
    Borra(Cache + '\' + N);
  var Vieja := Planta(HUELLA_VIEJA, FALSA.Replace('Marca', 'Ajena'), 0, True);
  var Reciente := Planta(HUELLA_RECIENTE, FALSA, 0, False);
  var Nueva := Planta(HUELLA_NUEVA, FALSA.Replace('Marca', 'Ajena'), 97, True);
  var Otro := NombreDeTabla('99.0', '99.0.1.1', 'vcl', 'dddddddddddd', Generacion);
  Escribe(Cache + '\' + Otro, Crlf(FALSA));
  Envejece(Cache + '\' + Otro, 7200);
  // DSGN-205 (1.30.0): lo que juzga la tabla de antes lo dice. check-binding de un TButton sin campo (la falsa no lo registra: componentsWithoutField)
  // PRIMERO, dentro de la ventana; su control, con la nueva ya escrita, abajo. Un RegisterFmxClasses recien escrito salia en la VM como que nadie registraba
  // la clase, sin decir de cuando era la tabla (28-nov-2026)
  var Form205 := Jaula + '\Sonda205.dfm';
  Escribe(Jaula + '\Sonda205.pas', Crlf('''
    unit Sonda205;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls;

    type
      TForm205 = class(TForm)
      end;

    implementation

    {$R *.dfm}

    end.

    '''));
  Escribe(Form205, Crlf('object Form205: TForm205'#10'  object Button1: TButton'#10'    Left = 8'#10'  end'#10'end'#10));
  // DSGN-206 (1.30.0): una propiedad que el FUENTE de la clase publica (la falsa: TButton.Marca) y el paquete INSTALADO no (el VCL de verdad, el que carga el
  // lector): el lector la salta, y no es del form sino de un paquete mas viejo que su fuente. EDIT-127 decia "the app dies" y la app abria el form (informe de
  // Fable, VM 28-nov-2026). Por preview, que siempre pregunta al lector; su control, abajo
  var Form206 := Jaula + '\Sonda206.dfm';
  Escribe(Form206, Crlf('object Form206: TForm206'#10'  object Button1: TButton'#10'    Marca = 1'#10'  end'#10'end'#10));
  CreaCarpeta(Jaula + '\png206');
  Arranca(Entorno);
  var R205 := Dis(['command', 'check-binding', 'path', Form205]);
  // ...y una clase que esa tabla no tiene (la falsa solo trae TButton): DSGN-015 CON la nota de que es la de antes. Sin ella, un agente leyo "la tabla no ve
  // unidades nuevas hasta reiniciar" a los 84 s de crear una (informe de campo, 3-dic-2026; 1.31)
  var R015 := Info('TEdit', 'vcl');
  // ...y los "does not publish" que juzga esa tabla, que la nota tambien nombra: prop y set (revisor del paisaje de la 1.31: solo la llevaba DSGN-015)
  var R016 := Dis(['command', 'prop', 'classname', 'TButton', 'prop', 'NoLaPublica', 'framework', 'vcl']);
  var R016s := Dis(['command', 'set', 'path', Form205, 'component', 'Button1', 'prop', 'NoLaPublica', 'value', '1']);
  var R206 := Dis(['command', 'preview', 'path', Form206, 'out', Jaula + '\png206\']);
  var R := Info('TButton', 'vcl', 'Marca');
  Check('DSGN-205 check-binding con la tabla de antes: tableNote dice de cuando es lo que juzgo', Es(TJson.De(R205)['tableNote'].Txt,
    SN_DSGN_TABLA_ANTERIOR_FMT), Copy(R205, 1, 600));
  Check('DSGN-015 de una clase que la tabla de antes no tiene lleva la nota DSGN-205 (ROJO contra 1.30.1)', Abre(R015, SR_DESIGNER_CLASS_FMT) and Es(R015,
    SN_DSGN_TABLA_ANTERIOR_FMT), Copy(R015, 1, 600));
  Check('DSGN-016 de prop con la tabla de antes lleva la nota DSGN-205 (ROJO contra la 1.31.0 de antes del revisor)', Abre(R016, SR_DESIGNER_PROP_FMT) and
    Es(R016, SN_DSGN_TABLA_ANTERIOR_FMT), Copy(R016, 1, 600));
  Check('set de una que esa tabla no publica: su negativa lleva la nota DSGN-205 (ROJO contra la 1.31.0 de antes del revisor)', Abre(R016s,
    SR_DESIGNER_SET_INVALIDO_FMT) and Es(R016s, SN_DSGN_TABLA_ANTERIOR_FMT), Copy(R016s, 1, 600));
  var J := TJson.De(R206);
  Check('DSGN-206 preview: lo que el fuente publica y el paquete instalado no, en su nota y no en "fix them or remove them"',
    Es(J['ignoredPackageNote'].Txt, SN_DSGN_LECTOR_PAQUETE_ATRASADO_FMT) and J['ignoredPackageNote'].Txt.Contains('TButton') and not J.Trae('ignoredNote'),
    Copy(R206, 1, 900));
  Check('mientras se genera la nueva, contesta la tabla de antes (otra huella, misma build)', TraeProp(R, 'Marca'), Copy(R, 1, 300));
  var T0 := Segundos;
  while (Segundos - T0 < 240) and (Length(DeAhora) < 2) do
    Sleep(2000);
  // la purga va detras de escribir las dos: se espera a que la haga, con tope, no un segundo fijo (intermitente); si no purga, el tope pasa y los checks de
  // abajo caen (revisor de baterias de la 1.27)
  T0 := Segundos;
  while (Segundos - T0 < 30) and (Existe(Cache + '\' + Vieja) or Existe(Cache + '\' + Otro)) do
    Sleep(500);
  var Hay := Nombres(Cache);
  Check('purga: la de otra huella de hace dos horas se borra', not MatchStr(Vieja, Hay), Junta(Hay));
  Check('purga: la de otra huella de ahora se queda', MatchStr(Reciente, Hay), Junta(Hay));
  Check('purga: la de una generacion mas nueva (otro servidor) se queda', MatchStr(Nueva, Hay), Junta(Hay));
  Check('purga: la de un Delphi que no esta se borra', not MatchStr(Otro, Hay), Junta(Hay));
  R205 := Dis(['command', 'check-binding', 'path', Form205]);
  Check('DSGN-205 (control) con la nueva escrita, check-binding contesta sin tableNote', not Fallo(R205) and (TJson.De(R205)['form'].Txt = 'Form205') and
    not TJson.De(R205).Trae('tableNote'), Copy(R205, 1, 600));
  R206 := Dis(['command', 'preview', 'path', Form206, 'out', Jaula + '\png206\']);
  Check('DSGN-206 (control) con la tabla de verdad, Marca es del form: DSGN-114 y sin la nota del paquete', not TJson.De(R206).Trae('ignoredPackageNote') and
    Es(TJson.De(R206)['ignoredNote'].Txt, SN_DESIGNER_PREVIEW_IGNORADAS), Copy(R206, 1, 900));
  R := Info('TButton', 'vcl', 'Marca');
  // contesta, y sin Marca: el filtro vacio con su pista (DSGN-048); un info en error daba {} y "sin Marca" pasaba (revisor de baterias, 18-oct-2026)
  Check('con la nueva generada, contesta la nueva (la falsa ya no)', not Fallo(R) and Es(R, SN_DESIGNER_INFO_FILTRO_VACIO_FMT) and not TraeProp(R, 'Marca'),
    Copy(R, 1, 300));
end;

{ 10) una tabla que esta pero no se puede leer (un disco, otro proceso que la tiene bloqueada): el disenador dice por que (DSGN-054) y no juzga, sin lanzar. La
  de ahora, con un bloqueo de lectura de Windows. }
procedure TDesignerTablas.MideLaQueNoSeLee;
begin
  var Actual := DeAhora('vcl');
  Check('hay una tabla VCL de ahora que bloquear', Length(Actual) = 1, Junta(Nombres(Cache)));
  if Actual = nil then
    Exit;
  var F := TFileStream.Create(Cache + '\' + Actual[0], fmOpenReadWrite or fmShareDenyNone);
  try
    var Tam := DWORD(F.Size);
    Win32Check(LockFile(F.Handle, 0, 0, Tam, 0));
    try
      Arranca(Entorno);
      var R := Info('TButton', 'vcl');
      Check('una tabla que no se puede leer: DSGN-054 con el motivo', Es(R, SR_DESIGNER_TABLA_ERROR_FMT), Copy(R, 1, 300));
      R := Dis(['command', 'lint', 'path', Botones]);
      Check('...y el lint no juzga: dice lo mismo, sin avisos', Es(R, SR_DESIGNER_TABLA_ERROR_FMT) and not Es(R, SN_DESIGNER_LINT_BAD_FMT), Copy(R, 1, 300));
      Cierra(Srv);
    finally
      UnlockFile(F.Handle, 0, 0, Tam, 0);
    end;
  finally
    F.Free;
  end;
end;

{ 11) una generacion que falla (aqui, un FICHERO donde va la carpeta de las tablas) se dice con su motivo (DSGN-053) y se recuerda un rato: la llamada siguiente
  contesta en el acto, sin otra generacion de segundos de CPU. }
procedure TDesignerTablas.MideLaQueFalla;
begin
  CreaCarpeta(Base + '\appdata-falla\DelphiLspMcp');
  Escribe(Base + '\appdata-falla\DelphiLspMcp\designer', 'estorba');
  Arranca(['LOCALAPPDATA=' + Base + '\appdata-falla']);
  var R := EsperaInfoQue(Srv, Dic(['command', 'info', 'classname', 'TButton', 'framework', 'vcl']),
    function(const X: string): Boolean
    begin
      Result := Es(X, SR_DESIGNER_TABLA_FALLO_FMT);
    end);
  Check('una generacion que falla: DSGN-053 con su motivo', Es(R, SR_DESIGNER_TABLA_FALLO_FMT), Copy(R, 1, 400));
  var T0 := Segundos;
  R := Info('TLabel', 'fmx');
  T0 := Segundos - T0;
  Check(Format('...recordada: la siguiente contesta DSGN-053 en el acto (%.1f s)', [T0]), Es(R, SR_DESIGNER_TABLA_FALLO_FMT) and (T0 < 5), Copy(R, 1, 400));
  Cierra(Srv);
end;

{ En un servidor nuevo, el gesto y, medio segundo despues, un textedit de OTRO fichero, que vuelve MIENTRAS el gesto sigue y en menos de la mitad de lo que el
  gesto dura despues de el (como el K1 de test_lector_cerrojo_120). Un gesto de menos de un segundo no deja ver si el textedit le espero: no se mide (lo dice; la
  primera version de 12b, con un form pequeno, daba NOTA con el insert dentro del cerrojo y verde fuera, por azar). Da la respuesta del gesto. }
function TDesignerTablas.NoEspero(const ANombre, AAppdata, AEtiqueta: string; AArgs: TJSONObject; const ANuevo: string): string;
begin
  var Suya := OtraCarpeta(ANombre);
  var Suyo := CopiaExe(Suya, RENDERIZADORES);
  EscribeDos(Suya + '\settings.ini', Format('[Workspace.Tablas]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  var Puerto := PuertoLibre;
  var Gesto := AArgs.GetValue<string>('command');
  var Otro := Jaula + '\otro.txt';
  EscribeDos(Otro, 'uno'#10);
  var V: TALaVez;
  var Proc := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1', 'LOCALAPPDATA=' + AAppdata], Suyo);
  try
    var Cli: TCliente := Cliente(Puerto, TOKEN, 180, ANombre);
    var Repetida := AArgs.Clone as TJSONObject;
    V := ALaVez(Cli, 'delphi_designer', AArgs, 'delphi_textedit', Obj(['path', Otro, 'old', 'uno', 'new', ANuevo]));
    // DSGN-185: juzgarla paso de lo que aguanta un cliente, y pide repetir la misma llamada, que ya va preparada (una maquina lenta: 52 s)
    if Es(V.R1, SR_DESIGNER_JUEZ_TARDO_FMT) then
      V.R1 := Cli.Call('delphi_designer', Repetida)
    else
      Repetida.Free;
  finally
    Para(Proc);
  end;
  Result := V.R1;
  if V.Tardo1 < 1 then
    Writeln(Format('NOTA %s no se mide: %s acabo en %.1f s, sin dar tiempo a esperarle', [AEtiqueta, Gesto, V.Tardo1]))
  else
    Check(Format('%s mientras %s espera (%.0f s), un textedit de OTRO fichero no espera con el (%.1f s)', [AEtiqueta, Gesto, V.Tardo1, V.Tardo2]), V.Seguia and
      (V.Tardo2 < (V.Tardo1 - 0.5) / 2) and (Texto(Otro) = ANuevo + #10), Dice([Copy(V.R2, 1, 200), Copy(V.R1, 1, 200)]));
end;

{ 12) lo que espera un gesto del disenador va FUERA del cerrojo de escritura (Mcp.Tools.Designer; 7.1 de la 1.17.0 y A1 del revisor del 17f4edd, que lo midio por
  HTTP): sin tabla, set la espera hasta 30 s; insert pregunta al renderizador donde va el bloque. Mientras, una edicion de OTRO fichero no espera. Por HTTP, un
  servidor y dos llamadas a la vez: por stdio serian dos procesos, cada uno con su cerrojo. }
procedure TDesignerTablas.MideElCerrojo;
begin
  // 12a) set con la tabla por generar (su cache, vacia): la espera va fuera
  CreaCarpeta(Base + '\appdata-espera');
  NoEspero('dt-espera', Base + '\appdata-espera', '12a', Obj(['command', 'set', 'path', Primera, 'component', 'FormPrimera', 'prop', 'Caption', 'value',
    'tres']), 'dos');
  // 12b) insert pregunta al renderizador donde va el bloque (con la tabla ya hecha: la cache de 1-2), en un form que tarda en cargar: la Sample de 2,5 MB con
  // paquetes de diseno de test_lector_cerrojo_120 (segundos)
  Arranca(Entorno);
  var Pesada := VariableDeRsvars(Srv, 'BDSCOMMONDIR') + '\Samples\Object Pascal\LiveBindings\bindgridlink\vcl\GridLinkFormUnit1';
  Cierra(Srv);
  if not TFile.Exists(Pesada + '.dfm') then
  begin
    Writeln('NOTA 12b no se mide: no esta la Sample de RAD Studio (bindgridlink\vcl)');
    Exit;
  end;
  CopiaFichero(Pesada + '.pas', Jaula);
  CopiaFichero(Pesada + '.dfm', Jaula);
  var Suyo := Jaula + '\GridLinkFormUnit1.dfm';
  var R := NoEspero('dt-insert', Appdata, '12b', Obj(['command', 'insert', 'path', Suyo, 'classname', 'TButton']), 'tres');
  var Metido := TJson.De(R)['inserted'].Txt;
  Check('12b ...y el insert se escribe', (Metido <> '') and DeUtf8(Crudo(Suyo)).Contains(Format('object %s: TButton', [Metido])), Copy(R, 1, 300));
end;

initialization
  Apunta('designer_tablas', 'designer-tablas battery', TDesignerTablas);

end.
