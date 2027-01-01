unit Bat.LintStyles129;

{ 1.29 (C3): delphi_designer lint styles=<.style o carpeta> - los StyleLookup de un form FMX contra los estilos que el
  agente dice que ve, aunque los tome de un StyleBook que el lint no lee o sea un frame (el del form que lo aloja). Un
  informe del 7-nov: un frame con 167 StyleLookup, lint CLEAN + DSGN-178 ("no juzgados") y delphi_styles lint lo apartaba
  (formsWithAStyleBook): ninguna herramienta los validaba, y un nombre mal escrito cae al estilo de la plataforma sin
  ningun error. El juez es el propio estilo: sus StyleName (EL lector de un .style, TStyleDoc) y el de la plataforma.

    K1 control: el lint de un frame sin styles: DSGN-178, sus tres lookups sin juzgar, como antes
    K2 styles=<carpeta>: DSGN-192 con el mal escrito, y ni el del .style ni el de la plataforma; sin DSGN-178.
       ROJO contra 166bea8b (no habia styles)
    K3 styles=<el .style>: lo mismo
    K4 con el nombre arreglado: CLEAN, sin DSGN-192 ni DSGN-178
    K5 un form con su TStyleBook: con styles= se juzga (DSGN-192 con el suyo mal escrito)
    K6 un .style que el parser del IDE leeria distinto en la carpeta: sus nombres no cuentan y DSGN-194 lo dice
    K7 styles= que no vale: una carpeta sin .style, un fichero que no es un .style y uno que no existe (DSGN-193 o no
       existe); fuera de la jaula, la puerta de leer
    K8 styles= con un .dfm: DSGN-193 (StyleLookup es de FMX); styles con tree: DSGN-047

  De tests\python\test_lint_styles_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TLintStyles129 = class(TPrueba)
  strict private
    function Guarda(const Ruta: string; const ElTexto: string): string;
    function Lint(const Path: string; const Kw: array of const): string;
    function Nombra(const R: string; const Lookup: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLintStyles129.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TLintStyles129.Guarda(const Ruta: string; const ElTexto: string): string;
begin
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(ElTexto.Replace(#10, #13#10)));
  Result := Ruta;
end;

function TLintStyles129.Lint(const Path: string; const Kw: array of const): string;
begin
  var A := Obj(['command', 'lint', 'path', Path]);
  Anade(A, Kw);
  Result := Llama('delphi_designer', A, 300);
end;

function TLintStyles129.Nombra(const R: string; const Lookup: string): Boolean;
begin
  // la LINEA de un lookup juzgado: el nombre entre comillas a secas tambien lo lleva la sugerencia ("Did you mean
  // 'mibotonstyle'?", dirigido de Hermes de la 1.29)
  Result := R.Contains(Format('StyleLookup = ''%s''', [Lookup]));
end;

procedure TLintStyles129.Mide;
begin
  var Fuera := Base + '\fuera';
  for var D in [Jaula, Fuera] do
    CreaCarpeta(D);
  Arranca([], 600);
  var App := Jaula + '\App';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', App]);
  Check('fixture: el proyecto FMX (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'frame-fmx', 'name', 'UMarco', 'project', App + '\App.dproj']);
  Check('fixture: el frame UMarco', R.Contains('UMarco') and not TJson.De(R).Trae('error'), Copy(R, 1, 300));
  var Marco := App + '\UMarco.fmx';
  var Filas1: TArray<TArray<string>> := [
    ['BotonPropio', 'mibotonstyle'],
    ['BotonTypo', 'mibotontsyle'],
    ['BotonPlat', 'buttonstyle']];
  for var Fila in Filas1 do
  begin
    var Comp := Fila[0];
    var Lookup := Fila[1];
    R := Llama('delphi_designer', ['command', 'insert', 'path', Marco, 'classname', 'TButton', 'component', Comp, 'props',
      'StyleLookup=' + Lookup]);
    Check(Format('fixture: %s con %s', [Comp, Lookup]), R.Replace(' ', '').Contains(Format('"inserted":"%s"', [Comp])),
      Copy(R, 1, 300));
  end;
  var Estilos := App + '\Styles';
  CreaCarpeta(Estilos);
  var Uno := Guarda(Estilos + '\Uno.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'mibotonstyle'
      end
    end

    ''');
  R := Lint(Marco, []);
  Check('K1 control: un frame sin styles, DSGN-178 con sus 3 lookups sin juzgar',
    Es(R, SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT) and R.Contains(' 3 StyleLookup'), Copy(R, 1, 600));
  R := Lint(Marco, ['styles', Estilos]);
  Check('K2 styles=<carpeta>: DSGN-192 con el mal escrito. ROJO contra 166bea8b',
    Es(R, SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT) and Nombra(R, 'mibotontsyle') and R.Contains('BotonTypo'), Copy(R, 1, 700));
  Check('K2 ...ni el del .style ni el de la plataforma, y sin DSGN-178', not Nombra(R, 'mibotonstyle') and
    not Nombra(R, 'buttonstyle') and not Es(R, SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT) and R.Contains(' 1 StyleLookup'),
    Copy(R, 1, 700));
  // el nombre que SI define el estilo dado, junto al mal escrito: el agente no tiene que buscarlo (Hermes, dirigido de la
  // 1.29: tarjetaestilo, con tarjetastyle en su .style)
  Check('K2b ...y la linea del mal escrito trae el mas parecido de los que SI hay (mibotonstyle). ROJO contra 28ddda3f',
    Primero(Lineas(R), function(const L: string): Boolean
begin
  Result := Nombra(L, 'mibotontsyle');
end).Contains('Did you mean ''mibotonstyle''?'), Copy(R, 1, 700));
  R := Lint(Marco, ['styles', Uno]);
  Check('K3 styles=<el .style>: lo mismo', Es(R, SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT) and Nombra(R, 'mibotontsyle') and
    not Nombra(R, 'mibotonstyle') and not Es(R, SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT), Copy(R, 1, 700));
  R := Llama('delphi_designer', ['command', 'set', 'path', Marco, 'component', 'BotonTypo', 'prop', 'StyleLookup', 'value',
    'mibotonstyle']);
  Check('fixture: el nombre arreglado (designer set)', not TJson.De(R).Trae('error'), Copy(R, 1, 300));
  R := Lint(Marco, ['styles', Estilos]);
  Check('K4 con el nombre arreglado: CLEAN, sin DSGN-192 ni DSGN-178', Abre(R, SN_DESIGNER_LINT_OK_FMT) and
    not Es(R, SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT) and not Es(R, SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT), Copy(R, 1, 500));
  // un form con su TStyleBook (sus estilos van en binario: el lint no los lee)
  var Forma := Guarda(App + '\UConLibro.fmx', '''
    object ConLibro: TForm
      StyleBook = StyleBook1
      ClientHeight = 200
      ClientWidth = 300
      object StyleBook1: TStyleBook
        Left = 40
        Top = 40
      end
      object B1: TButton
        StyleLookup = 'tipoenelform'
        TabOrder = 0
      end
    end

    ''');
  Guarda(App + '\UConLibro.pas', '''
    unit UConLibro;

    interface

    uses
      System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls;

    type
      TConLibro = class(TForm)
        StyleBook1: TStyleBook;
        B1: TButton;
      end;

    var
      ConLibro: TConLibro;

    implementation

    {$R *.fmx}

    end.

    ''');
  R := Lint(Forma, []);
  Check('K5 control: un form con su TStyleBook sin styles, no juzgado (DSGN-178)',
    Es(R, SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT) and not Nombra(R, 'tipoenelform'), Copy(R, 1, 500));
  R := Lint(Forma, ['styles', Estilos]);
  Check('K5 ...con styles=, juzgado: DSGN-192 con el suyo', Es(R, SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT) and
    Nombra(R, 'tipoenelform'), Copy(R, 1, 600));
  // un .style que el parser del IDE leeria distinto (el '>' de una coleccion en su propia linea)
  var Raros := Jaula + '\Raros';
  CreaCarpeta(Raros);
  Guarda(Raros + '\Bueno.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'mibotonstyle'
      end
    end

    ''');
  Guarda(Raros + '\Raro.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'tipoenelform'
        Items = <
          item
          end
        >
      end
    end

    ''');
  R := Lint(Forma, ['styles', Raros]);
  Check('K6 un .style que el parser del IDE lee distinto: sus nombres no cuentan (tipoenelform sigue en DSGN-192)',
    Es(R, SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT) and Nombra(R, 'tipoenelform'), Copy(R, 1, 700));
  Check('K6 ...y DSGN-194 lo nombra', Es(R, SN_DESIGNER_STYLES_SIN_LEER_FMT) and R.Contains('Raro.style'), Cola(R, 400));
  var Vacia := Jaula + '\Vacia';
  CreaCarpeta(Vacia);
  R := Lint(Marco, ['styles', Vacia]);
  Check('K7 una carpeta sin .style: DSGN-193', Abre(R, SR_DESIGNER_STYLES_NO_VALE_FMT), Copy(R, 1, 300));
  R := Lint(Marco, ['styles', Marco]);
  Check('K7 un fichero que no es un .style (el .fmx): DSGN-193', Abre(R, SR_DESIGNER_STYLES_NO_VALE_FMT), Copy(R, 1, 300));
  R := Lint(Marco, ['styles', Estilos + '\NoEsta.style']);
  Check('K7 uno que no existe: no existe', Abre(R, SR_NO_EXISTE_FMT), Copy(R, 1, 300));
  Guarda(Fuera + '\Fuera.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'mibotontsyle'
      end
    end

    ''');
  R := Lint(Marco, ['styles', Fuera]);
  Check('K7 fuera de la jaula: la puerta de leer', Es(R, SR_JAIL_FMT), Copy(R, 1, 300));
  var Dfm := Guarda(Jaula + '\UVcl.dfm', '''
    object FVcl: TForm
      Caption = 'x'
    end

    ''');
  R := Lint(Dfm, ['styles', Estilos]);
  Check('K8 styles= con un .dfm: DSGN-193 (StyleLookup es de FMX)', Abre(R, SR_DESIGNER_STYLES_NO_VALE_FMT) and
    R.Contains('FMX'), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'tree', 'path', Marco, 'styles', Estilos]);
  Check('K8 ...y styles con tree: DSGN-047', Abre(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
end;

initialization
  Apunta('lint_styles_129', 'lint styles= (1.29, C3)', TLintStyles129);

end.
