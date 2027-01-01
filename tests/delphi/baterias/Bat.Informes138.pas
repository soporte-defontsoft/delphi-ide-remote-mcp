unit Bat.Informes138;

{ 1.38: lo que contaron los agentes en sus informes del 25 y el 26-dic-2026, y que cabe en una prueba corta. Los demas,
  cada uno con los suyos: la tanda de insert con una clase sin paquete, T17 de test_insert_juntas_138; la propiedad de un
  Delphi viejo, W15 de test_build_lista_blanca_1212; los plazos, test_plazo_con_latidos_138.

    D1 delphi_diagnostics de una unidad con 120 errores y un aviso: 50 en la respuesta, la cuenta de todos entera y la nota
       que lo dice (ROJO sin el arreglo: una unidad real contesto 194.000 caracteres)
    D2 ...los errores delante: el aviso, que va en la primera rutina, no quita el sitio a ninguno
    D3 (guarda) con pocos, todos y sin nota
    C1 delphi_build verbosity=verbose con out=: la cola de la respuesta es la corta (ROJO: 36 KB, una linea sola de 23)
    C2 (guarda) sin out=, la de siempre
    B1 una unidad con el BOM dos veces: delphi_read lo dice (ROJO sin el arreglo: audit=clean)
    B2 ...insert y check-binding del form de esa unidad: DSGN-282, que lo nombra, y nada escrito (ROJO: DSGN-077 "la clase no
       esta declarada", y unidades que faltan y estan)
    B3 ...lint no da por buena esa unidad (ROJO: "its .pas matches it")
    B4 ...y se quita con lo que dice el mensaje: la linea 1 por ella misma (ROJO: EDIT-092). Queda como nacio, byte a byte
    B5, B6 ...tambien con la marca en el ancla o con tres, y con ella en medio del fichero (revisor de la 1.38)
    M1 un TMenuItem sin parent=: DSGN-210, que dice que lo repita con el suyo, y nada escrito (con su menu entra desde la
       1.39: test_insert_dentro_139)
    M2 un TTimer con parent= un panel: DSGN-208, que dice donde va, y nada escrito
    S1 create kind=unit suelta dice que add-unit vale con un .dpr sin .dproj, y vale

  De tests\python\test_informes_138.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TInformes138 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string; Malas: Integer): string;
    function LeeUno(const P: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TInformes138.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Una unidad con un aviso (una variable sin usar) en su primera rutina y MALAS llamadas a lo que no existe. }
function TInformes138.Unidad(const Nombre: string; Malas: Integer): string;
begin
  var Ls: TArray<string> := [Format('unit %s;', [Nombre]), '', 'interface', '', 'procedure Todo;', '', 'implementation', '',
    'procedure Aviso;', 'var', '  SinUsar: Integer;', 'begin', 'end;', '', 'procedure Todo;', 'begin', '  Aviso;'];
  Ls := Ls + CadaNumero(0, Malas - 1, function(I: Integer): string
begin
  Result := Format('  NoExiste%d;', [I]);
end);
  Result := string.Join(#13#10, Ls + ['end;', '', 'end.', '']);
end;

function TInformes138.LeeUno(const P: string): string;
begin
  Exit(Crudo(P));
end;

procedure TInformes138.Mide;
var
  R: string;
begin
  var Tope := EnteroDelFuente('Server/Mcp.Tools.DelphiExtra.pas', 'TOPE_DIAGNOSTICOS');
  var BOM := 'ï»¿';
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', Jaula + '\app']);
  var P_2 := Jaula + '\app';
  var Form := P_2 + '\UMain.dfm';
  var PAS := P_2 + '\UMain.pas';
  Check('fixture: el proyecto', not Fallo(R) and TFile.Exists(Form), Copy(R, 1, 200));
  // D: el diagnostico
  var LosN1: TArray<string> := ['UMuchas', 'UPocas'];
  var LosMalas1: TArray<Integer> := [120, 3];
  for var N1 := 0 to 1 do
  begin
    var N := LosN1[N1];
    var Malas := LosMalas1[N1];
    R := Llama('delphi_create', ['kind', 'unit', 'name', N, 'project', P_2 + '\App.dproj', 'content', Unidad(N, Malas)]);
    Check(Format('fixture: %s', [N]), not Fallo(R), Copy(R, 1, 200));
  end;
  var J := TJson.De(Llama('delphi_diagnostics', ['path', P_2 + '\UMuchas.pas'], 300));
  var Ds := J['diagnostics'];
  var Total := J['errors'].Num(0) + J['warnings'].Num(0) + J['hints'].Num(0);
  Check(Format('D1 120 errores: %d en la respuesta, la cuenta entera y su nota (ROJO sin el arreglo)', [Tope]),
    (Length(Ds.Lista) = Tope) and (J['errors'].Num(0) >= 120) and (Total > J['errors'].Num) and
    Es(J['diagnosticsNote'].Txt, SN_DIAG_CORTADOS_FMT) and J['diagnosticsNote'].Trae(IntToStr(Total)),
    Dice([Length(Ds.Lista), J['errors'].Txt, J['warnings'].Txt, J['hints'].Txt, J['diagnosticsNote'].Txt]));
  Check('D2 ...y son errores todos, en el orden del fichero', Todos(Ds.Lista, function(const D: TJson): Boolean
begin
  Result := (D['severity'].Num = 1);
end) and Iguales(Cada(Ds.Lista, function(const D: TJson): string
begin
  Result := D['line'].Txt;
end), Ordena(Cada(Ds.Lista, function(const D: TJson): string
begin
  Result := D['line'].Txt;
end))), Junta(Copy(Cada(Ds.Lista, function(const D: TJson): string
begin
  Result := Junta([D['line'].Txt, D['severity'].Txt]);
end), 0, 8)));
  J := TJson.De(Llama('delphi_diagnostics', ['path', P_2 + '\UPocas.pas'], 300));
  Check('D3 (guarda) con pocos, todos y sin nota',
    (Length(J['diagnostics'].Lista) = J['errors'].Num(0) + J['warnings'].Num(0) + J['hints'].Num(0)) and
    (J['errors'].Num(0) + J['warnings'].Num(0) + J['hints'].Num(0) >= 4) and not J.Trae('diagnosticsNote'),
    Copy(J.Txt, 1, 400));
  // C: el build con out=
  var LOG := P_2 + '\build.log';
  var LosSale2: TArray<Boolean> := [False, True];
  var LosArgs2: TArray<TJson> := [Dic([]), Dic(['out', LOG])];
  for var N2 := 0 to 1 do
  begin
    var Sale := LosSale2[N2];
    var Args := LosArgs2[N2];
    R := Llama('delphi_build', Con(Dic(['project', P_2 + '\App.dproj', 'target', 'Build', 'verbosity', 'verbose']), Args), 300);
    var LaCola := (TJson.De(R)['outputTail'].Txt).Split([#10]);
    var Larga_ := Largo(LaCola);
    if Sale then
      Check('C1 verbose con out=: la cola corta (25 lineas de unos 300 caracteres como mucho) y el log entero en su fichero',
        (1 < Length(LaCola)) and (Length(LaCola) <= 25) and (Larga_ < 340) and (Length(Crudo(LOG)) > 20000) and
        R.Contains('"logfile"'), Dice([Length(LaCola), Larga_, Copy(R, 1, 300)]))
    else
      Check('C2 (guarda) verbose sin out=: la cola larga, con sus lineas enteras', (Length(LaCola) > 25) and (Larga_ > 1000),
        Dice([Length(LaCola), Larga_]));
  end;
  // M: el parent= de uno no visual
  R := Llama('delphi_designer', ['command', 'insert', 'path', Form, 'items',
    Lista([Obj(['classname', 'TPopupMenu', 'component', 'Menu1']), Obj(['classname', 'TPanel', 'component', 'Panel1'])])]);
  Check('fixture: un menu y un panel', not Fallo(R), Copy(R, 1, 300));
  var Antes: TArray<string> := [LeeUno(Form), LeeUno(PAS)];
  R := Llama('delphi_designer', ['command', 'insert', 'path', Form, 'classname', 'TMenuItem', 'component', 'Item1']);
  Check('M1 un TMenuItem sin parent=: DSGN-210, que dice parent=, nada escrito', Abre(R, SR_DESIGNER_NO_VISUAL_DENTRO_FMT) and
    R.Contains('parent=') and Iguales([LeeUno(Form), LeeUno(PAS)], Antes), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'insert', 'path', Form, 'classname', 'TTimer', 'component', 'Reloj', 'parent',
    'Panel1']);
  Check('M2 un TTimer con parent= un panel: DSGN-208, que dice donde va, nada escrito',
    Abre(R, SR_DESIGNER_NO_VISUAL_EN_EL_FORM_FMT) and R.Contains('insert it without parent=') and
    R.Contains('inside Panel1') and Iguales([LeeUno(Form), LeeUno(PAS)], Antes), Copy(R, 1, 600));
  // B: el BOM dos veces
  var Nacio := LeeUno(PAS);
  EscribeCrudo(PAS, BOM + Nacio);
  R := Llama('delphi_read', ['path', PAS, 'toline', 2]);
  Check('B1 delphi_read dice que hay otro BOM (ROJO sin el arreglo: audit=clean)', R.Contains('secondBOM=yes'),
    Dice([Copy(R, 1, 400)]));
  for var CmdB in TArray<string>.Create('insert', 'check-binding') do
  begin
    R := Llama('delphi_designer', (if CmdB = 'insert' then Obj(['command', CmdB, 'classname', 'TButton', 'path', Form]) else
      Obj(['command', CmdB, 'path', Form])));
    Check(Format('B2 %s: DSGN-282, nada escrito (ROJO sin el arreglo)', [CmdB]), Abre(R, SR_DESIGNER_UNIDAD_OTRO_BOM_FMT) and
      (LeeUno(Form) = Antes[0]) and (LeeUno(PAS) = BOM + Nacio), Copy(R, 1, 400));
  end;
  R := Llama('delphi_designer', ['command', 'lint', 'path', Form]);
  Check('B3 lint lo dice (ROJO sin el arreglo: CLEAN)', Es(R, SR_DESIGNER_UNIDAD_OTRO_BOM_FMT) and
    not Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', PAS, 'old', 'unit UMain;', 'new', 'unit UMain;']);
  Check('B4 la linea 1 por ella misma lo quita: el fichero queda como nacio, byte a byte (ROJO sin el arreglo)',
    not Fallo(R) and (LeeUno(PAS) = Nacio), Dice([Copy(R, 1, 300), Copy(LeeUno(PAS), 1, 20)]));
  var Filas3: TArray<TArray<string>> := [
    ['con la marca en el ancla, copiada de delphi_read', BOM, #$FEFF'unit UMain;'],
    ['con tres marcas', DupeString(BOM, 2), 'unit UMain;']];
  for var Fila in Filas3 do
  begin
    var Que := Fila[0];
    var Marcas := Fila[1];
    var Ancla := Fila[2];
    EscribeCrudo(PAS, Marcas + Nacio);
    R := Llama('delphi_edit', ['path', PAS, 'old', Ancla, 'new', 'unit UMain;']);
    Check(Format('B5 %s: igual (revisor de la 1.38; ROJO en 7c8eadcc)', [Que]), not Fallo(R) and (LeeUno(PAS) = Nacio),
      Dice([Copy(R, 1, 300), Copy(LeeUno(PAS), 1, 20)]));
  end;
  // la marca en una linea que no es la primera no hace repetida un ancla que solo esta una vez tal cual
  EscribeCrudo(PAS, StringReplace(Nacio, 'implementation'#13#10,
    'implementation'#13#10'ï»¿const UnaA = 1;'#13#10'const UnaA = 1;'#13#10, []));
  R := Llama('delphi_edit', ['path', PAS, 'old', 'const UnaA = 1;', 'new', 'const UnaB = 1;']);
  Check('B6 la marca en medio del fichero: el ancla es la linea que es ella tal cual (ROJO en 7c8eadcc: EDIT-077)',
    not Fallo(R) and LeeUno(PAS).Contains('ï»¿const UnaA = 1;'#13#10'const UnaB = 1;'), Copy(R, 1, 300));
  EscribeCrudo(PAS, Nacio);
  // S: la unidad suelta y el .dpr sin .dproj
  var D := Jaula + '\suelto';
  CreaCarpeta(D);
  EscribeDos(D + '\Pruebas.dpr', '''
    program Pruebas;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils;

    begin
    end.

    ''');
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'USuelta', 'dir', D]);
  var R2 := Llama('delphi_config', ['command', 'add-unit', 'project', D + '\Pruebas.dpr', 'path', D + '\USuelta.pas']);
  Check('S1 la unidad suelta dice que add-unit vale con un .dpr sin .dproj, y vale', Abre(R, SN_CREATE_UNIT_SUELTA_FMT) and
    R.Contains('.dpr that has none') and not Fallo(R2) and LeeUno(D + '\Pruebas.dpr').Contains('USuelta in ''USuelta.pas'''),
    Dice([Copy(R, 1, 400), Copy(R2, 1, 300)]));
end;

initialization
  Apunta('informes_138', 'informes 1.38', TInformes138);

end.
