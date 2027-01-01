unit Bat.Notas1292;

{ 1.29.2 (C6, C7, C8): tres textos que no llevaban al paso siguiente, medidos por Hermes (IQ3_S) en el control de la
  1.29.2 (14-nov-2026, state.db) y aqui en produccion.

    N1 C7 un E2003 (TStringList sin System.Classes): undeclaredNote (BUILD-075) nombra el identificador y la busqueda de
          delphi_docs que da su unidad. ROJO contra el build anterior (ninguna nota nombraba delphi_docs)
    N2 C7 un error que NO es E2003 (E2010, con sus propias citas) y un build verde: sin undeclaredNote (va por el codigo)
    N3 C6 una unidad que no existe (F2613, sin candidatas): BUILD-042 dice que puede NO EXISTIR y como dar con la real.
          ROJO contra el build anterior (solo "no instalado o sin fuente")
    N4 C8 hover sobre la declaracion de un TIPO contesta (el hecho que desmiente la nota vieja), y un null lleva LSP-024
          diciendo lo mismo que la descripcion ("may return null"). ROJO contra el build anterior ("not on declarations")

  De tests\python\test_notas_1292.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  NODECL = '''
    unit UNoDecl;

    interface

    implementation

    procedure Usa;
    var
      L: TStringList;
    begin
      L := nil;
    end;

    end.

    ''';
  OTRO = '''
    unit UOtro;

    interface

    implementation

    procedure Usa;
    var
      I: Integer;
    begin
      I := 'texto';
    end;

    end.

    ''';
  NOEXISTE = '''
    unit UNoExiste;

    interface

    uses
      NoSuchUnitXyz1292;

    implementation

    end.

    ''';
  HOVER_2 = '''
    unit UHover;

    interface

    type
      TCosa = class
      public
        procedure Hola;
      end;

    implementation

    procedure TCosa.Hola;
    begin
    end;

    end.

    ''';

type
  TNotas1292 = class(TPrueba)
  strict private
    function Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
    procedure Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const ElTexto: string; const Unidad: string);
    function Build(const Dproj: string): TJson;
    function Hover(const Path: string; Line: Integer; Character: Integer; Tope: Integer = 180): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TNotas1292.SitioDelExe: string;
begin
  Result := '';
end;

function TNotas1292.Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
begin
  CreaCarpeta(Dir);
  var Ruta := Dir + '\' + Nombre;
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(ElTexto.Replace(#10, #13#10)));
  Result := Ruta;
end;

procedure TNotas1292.Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const ElTexto: string; const Unidad: string);
begin
  var D := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: el proyecto %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  var Ruta := Guarda(D, Unidad, ElTexto);
  var Dproj := D + '\' + Nombre + '.dproj';
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', Ruta]);
  Check(Format('preparacion: %s en %s', [Unidad, Nombre]), not Fallo(R), Copy(R, 1, 200));
  ASale1 := Dproj;
  ASale2 := Ruta;
end;

function TNotas1292.Build(const Dproj: string): TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Dproj], 600));
end;

{ El hover, repetido mientras el motor diga que aun indexa (LSP-025). }
function TNotas1292.Hover(const Path: string; Line: Integer; Character: Integer; Tope: Integer = 180): string;
begin
  var T0 := Segundos;
  var R: string := '';
  while Segundos - T0 < Tope do
  begin
    R := Llama('delphi_hover', ['path', Path, 'line', Line, 'character', Character], 120);
    if not Es(R, SR_LSP_WARMING) then
      Exit(R);
    Sleep(3000);
  end;
  Result := R;
end;

procedure TNotas1292.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  // E2003 'TStringList': la unidad no usa System.Classes (el r07 del dataset)
  // E2010 Incompatible types: 'Integer' and 'string' - un error con citas que no es E2003
  // una unidad que no existe en ninguna parte (F2613 sin candidatas)
  // un tipo declarado: hover sobre su declaracion (linea0 5, `  TCosa = class`) y sobre la linea en blanco (linea0 1)
  // N1
  var Dproj1, Ruta1: string;
  Proyecto(Dproj1, Ruta1, 'PNoDecl', NODECL, 'UNoDecl.pas');
  var J := Build(Dproj1);
  var Nota := J['undeclaredNote'];
  Check('N1 un E2003 (TStringList): el build falla con el E2003 en errors', J['success'].No and
    Alguno(J['errors'].Textos, function(const E: string): Boolean
begin
  Result := E.Contains('E2003') and E.Contains('''TStringList''');
end), J['errors'].Txt);
  Check('N1 ...y undeclaredNote (BUILD-075) nombra TStringList y la busqueda de delphi_docs. ROJO contra el anterior',
    Abre(Nota.Txt, SN_BUILD_UNDECLARED_FMT) and Nota.Trae('''TStringList''') and
    Nota.Trae('delphi_docs command=search query=TStringList'), Nota.Txt);
  // N2
  var Dproj2, Ruta2: string;
  Proyecto(Dproj2, Ruta2, 'POtro', OTRO, 'UOtro.pas');
  J := Build(Dproj2);
  Check('N2 un E2010 (con sus propias citas): sin undeclaredNote - va por el codigo, no por la cita', J['success'].No and
    Alguno(J['errors'].Textos, function(const E: string): Boolean
begin
  Result := E.Contains('E2010');
end) and not J.Trae('undeclaredNote'), Dice([J['errors'].Txt, J['undeclaredNote'].Txt]));
  // N3
  var Dproj3, Ruta3: string;
  Proyecto(Dproj3, Ruta3, 'PNoExiste', NOEXISTE, 'UNoExiste.pas');
  J := Build(Dproj3);
  Nota := J['missingUnitsNote'];
  var Faltan := PorClave(J['missingUnits'].Lista, 'unit', 'sourceFolders');
  Check('N3 una unidad que no existe: missingUnits la trae sin candidatas', Faltan['NoSuchUnitXyz1292'].Vacia,
    J['missingUnits'].Txt);
  Check('N3 ...y BUILD-042 dice que puede no existir y que delphi_docs da la real. ROJO contra el anterior',
    Abre(Nota.Txt, SN_BUILD_MISSING_UNITS_NOTE) and Nota.Trae('the unit may not exist') and
    Nota.Trae('delphi_docs command=search'), Nota.Txt);
  // N4
  var Dproj: string;
  var Uhover: string;
  Proyecto(Dproj, Uhover, 'PHover', HOVER_2, 'UHover.pas');
  J := Build(Dproj);
  Check('N4 (preparacion) el proyecto del hover compila, y sin undeclaredNote', J['success'].Si and
    not J.Trae('undeclaredNote'), Copy(J.Txt, 1, 300));
  var R := Hover(Uhover, 5, 3);
  Check('N4 hover sobre la DECLARACION de un tipo (TCosa = class) contesta: la nota vieja decia que no',
    not SinRespuesta(R) and not Es(R, SR_LSP_WARMING) and R.Contains('TCosa') and not Es(R, SN_LSP_HINT_HOVER_USAGES),
    Copy(R, 1, 300));
  R := Hover(Uhover, 1, 0);
  Check('N4 un null (linea en blanco) lleva LSP-024 diciendo lo mismo que la descripcion: "may return null". ROJO ' +
      'contra el anterior ("not on declarations")', Es(R, SN_LSP_HINT_HOVER_USAGES) and R.Contains('may return null') and
    not R.Contains('not on declarations'), Cola(R, 300));
end;

initialization
  Apunta('notas_1292', 'notas de build y hover (1.29.2, C6/C7/C8)', TNotas1292);

end.
