unit Bat.RenameSearchPath137;

{ 1.37.0: lo NUESTRO que un rename encuentra por el search path, sin que nadie lo liste (revisor de la r3, 22-dic-2026;
  cada caso, medido antes de tocar). O cambia y compila, o se niega diciendo donde: nunca aplicado y el proyecto roto.

    T1 un uso en una carpeta de SOLO LECTURA: references lo ensena, y el preview ya dice que ese fichero no se escribe
       (RENAME-028). ROJO en la r3 y en la 1.36.2: aplicado, sin nombrarla, E2003
    T2 el override de una hija a traves de una unidad intermedia que no escribe el nombre: cambia. ROJO: aplicado, E2137
    T3 una cadena con el nombre en una unidad que no nombra la del simbolo: ni lo niega ni cambia, es una mencion.
       ROJO en la r3 (RENAME-020)
    T4 un uso en un .inc de una carpeta del search path: se niega (el motor no lo confirma). ROJO: aplicado, E2003
    T5 la raiz de un modulo de datos, con un form que nadie lista atado a el (DataSource = DM.DS1): cambia tambien.
       ROJO: se quedaba en DM.DS1, sin decirlo
    T6 saber que compila el proyecto cuesta decimas. ROJO en la r4 (1,6 s en cada rename y cada references de un proyecto
       de tres unidades, 0,2 en la 1.36.2): por cada carpeta de la Library del IDE se comparaban las ~60, en el disco. Lo
       vio la comparacion de tiempos de la puerta, ninguna bateria: todas median que acertara. Se mide con references:
       desde la 1.38 un preview compila el proyecto (0,5 s del compilador), y con el tope de 1 s salia roja al azar

  De tests\python\test_rename_search_path_137.py. }

interface

implementation

uses
  System.SysUtils, System.Math, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  SUMA = '''
    unit %s;
    interface
    function Suma(A, B: Integer): Integer;
    implementation
    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;
    end.

    ''';

type
  TRenameSearchPath137 = class(TPrueba)
  strict private
    J: string;
    function Guarda(const Ruta: string; const ElTexto: string): string;
    function Funcion(const Ruta: string; const Usa: string; const Expresion: string; const Nombre: string = 'G'; const Tipo: string = 'Integer'): string;
    procedure Proyecto(out ASale1: string; out ASale2: string; const N: string; const Dpr: string; const Busca: TArray<string>);
    function Compila(const Proy: string): TJson;
    procedure Renombra(out ASale1: TJson; out ASale2: string; const Que: string; const Proy: string; const F: string; Linea: Integer; Col: Integer; const Nuevo: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenameSearchPath137.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TRenameSearchPath137.Guarda(const Ruta: string; const ElTexto: string): string;
begin
  var P := J + '\' + Ruta;
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, AUtf8(ElTexto.Replace(#10, #13#10)));
  Result := P;
end;

function TRenameSearchPath137.Funcion(const Ruta: string; const Usa: string; const Expresion: string; const Nombre: string = 'G'; const Tipo: string = 'Integer'): string;
begin
  var N := ChangeFileExt(ExtractFileName(Ruta), '');
  Result := Guarda(Ruta, Format('unit %s;'#10'interface'#10'function %s: %s;'#10'implementation'#10'%sfunction %s: ' +
      '%s;'#10'begin'#10'  Result := %s;'#10'end;'#10'end.'#10,
    [N, Nombre, Tipo, (if Usa <> '' then Format('uses %s;'#10, [Usa]) else ''), Nombre, Tipo, Expresion]));
end;

procedure TRenameSearchPath137.Proyecto(out ASale1: string; out ASale2: string; const N: string; const Dpr: string; const Busca: TArray<string>);
begin
  Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', J + '\' + N], 180);
  var F := Guarda(N + '\' + N + '.dpr', Format('program %s;'#10'{$APPTYPE CONSOLE}'#10'%s', [N, Dpr]));
  var Proy := J + '\' + N + '\' + N + '.dproj';
  for var B in Busca do
    Llama('delphi_config', ['command', 'add-searchpath', 'project', Proy, 'path', '..\' + B], 300);
  ASale1 := Proy;
  ASale2 := F;
end;

function TRenameSearchPath137.Compila(const Proy: string): TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Proy, 'platform', 'Win64'], 600))['success'];
end;

procedure TRenameSearchPath137.Renombra(out ASale1: TJson; out ASale2: string; const Que: string; const Proy: string; const F: string; Linea: Integer; Col: Integer; const Nuevo: string);
begin
  var Antes := Compila(Proy);
  var R := Llama('delphi_rename_symbol', ['path', F, 'line', Linea, 'character', Col, 'newname', Nuevo, 'mode', 'apply'], 900);
  var JLeido := TJson.De(R);
  var Ya := Compila(Proy);
  Check(Format('%s: nunca aplicado y roto', [Que]), Antes.Si and Ya.Si,
    Dice([Antes.Txt, JLeido['applied'].Txt, Ya.Txt, Cola(R, 700)]));
  ASale1 := JLeido;
  ASale2 := R;
end;

procedure TRenameSearchPath137.Mide;
var
  R: string;
begin
  var LA_BASE := Larga(Base);
  J := LA_BASE + '\jail';
  var Fijo := J + '\Fijo';
  CreaCarpeta(Fijo);
  Arranca(['DELPHI_MCP_ROOTS=' + J, 'DELPHI_MCP_READONLY_PATHS=' + Fijo], 600);
  // T1
  Guarda('NucleoUno\UBase.pas', Format(SUMA, ['UBase']));
  var Uso := Funcion('Fijo\UExtra.pas', 'UBase', 'Suma(1, 2)');
  var Proy: string;
  var Dpr: string;
  Proyecto(Proy, Dpr, 'AppUno', '''
    uses UBase, UExtra;
    begin
      Writeln(Suma(3, 4) + G);
    end.

    ''', ['NucleoUno', 'Fijo']);
  for var X := 0 to 5 do
  begin
    R := Llama('delphi_references', ['path', Dpr, 'line', 4, 'character', 11], 600);
    if not Es(R, SR_LSP_ENGINE_STOPPED) then
      Break;
  end;
  Check('T1 references: el uso en una carpeta de solo lectura (ROJO: ni una palabra)',
    (TJson.De(R)['confirmed'].Txt).Contains('UExtra.pas'), Copy(R, 1, 600));
  R := Llama('delphi_rename_symbol', ['path', Dpr, 'line', 4, 'character', 11, 'newname', 'Mas'], 900);
  var JLeido := TJson.De(R);
  Check('T1 ...el PREVIEW ya dice que no, y que fichero (RENAME-028)', JLeido['applicable'].No and
    Es(JLeido['blockers'].Txt, SR_RENAME_RAIZ_NO_ESCRIBE_FMT) and JLeido['blockers'].Txt.Contains('UExtra.pas'), Cola(R, 700));
  Renombra(JLeido, R, 'T1 un uso en una carpeta de solo lectura (ROJO: E2003)', Proy, Dpr, 4, 11, 'Mas');
  Check('T1 ...y no se escribe nada', JLeido['applied'].No and TalCual(Uso).Contains('Suma(1, 2)') and
    TalCual(Dpr).Contains('Suma(3, 4)'), Cola(R, 500));
  // T2
  Guarda('NucleoDos\UBasc.pas', '''
    unit UBasc;
    interface
    type
      TBase = class
        procedure Pinta; virtual;
      end;
    implementation
    procedure TBase.Pinta;
    begin
    end;
    end.

    ''');
  var Medio := Guarda('Negocio\UMedio.pas', '''
    unit UMedio;
    interface
    uses UBasc;
    type
      TMedio = class(TBase)
        X: Integer;
      end;
    implementation
    end.

    ''');
  var Hija := Guarda('Negocio\UHija.pas', '''
    unit UHija;
    interface
    uses UMedio;
    type
      THija = class(TMedio)
        procedure Pinta; override;
      end;
    implementation
    procedure THija.Pinta;
    begin
    end;
    end.

    ''');
  Proyecto(Proy, Dpr, 'AppDos', '''
    uses UBasc, UHija;
    var
      B: TBase;
    begin
      B := THija.Create;
      B.Pinta;
    end.

    ''', ['NucleoDos', 'Negocio']);
  var Foto := Crudo(Medio);
  Renombra(JLeido, R, 'T2 un override a traves de una unidad que no escribe el nombre (ROJO: E2137)', Proy, Dpr, 7, 5,
    'Dibuja');
  Check('T2 ...cambia en la hija, y la intermedia ni un byte', JLeido['applied'].Si and
    (Veces('Dibuja', TalCual(Hija)) = 2) and not TalCual(Hija).Contains('Pinta') and (Crudo(Medio) = Foto), Cola(R, 700));
  // T3
  Guarda('NucleoTres\UBasTres.pas', Format(SUMA, ['UBasTres']));
  var Suelta := Funcion('Prosa\USuelta.pas', '', '''Suma''', 'T', 'string');
  Proyecto(Proy, Dpr, 'AppTres', '''
    uses UBasTres, USuelta;
    begin
      Writeln(Suma(3, 4), T);
    end.

    ''', ['NucleoTres', 'Prosa']);
  Renombra(JLeido, R, 'T3 una cadena de una unidad que no tiene que ver', Proy, Dpr, 4, 11, 'Mas');
  Check('T3 ...no lo niega (ROJO: RENAME-020), se queda, y se dice que es una mencion (RENAME-007)', JLeido['applied'].Si and
    TalCual(Suelta).Contains('''Suma''') and (JLeido['mentionsCount'].Num(0) >= 1) and
    Es(JLeido['warnings'].Txt, SN_RENAME_MENTIONS_FMT), Cola(R, 900));
  // T4
  Guarda('NucleoCuatro\UBasCuatro.pas', Format(SUMA, ['UBasCuatro']));
  Guarda('Trozos\UTrozo.inc', '''
    function Usa: Integer;
    begin
      Result := Suma(3, 1);
    end;

    ''');
  Proyecto(Proy, Dpr, 'AppCuatro', '''
    uses UBasCuatro;
    {$I UTrozo.inc}
    begin
      Writeln(Suma(3, 4) + Usa);
    end.

    ''', ['NucleoCuatro', 'Trozos']);
  Renombra(JLeido, R, 'T4 un uso en un .inc de una carpeta del search path (ROJO: E2003)', Proy, Dpr, 5, 11, 'Mas');
  Check('T4 ...negado, con el fichero en "unverified"', JLeido['applied'].No and
    JLeido['unverified'].Txt.Contains('UTrozo.inc'), Cola(R, 700));
  // T5
  var D := J + '\AppCinco';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'AppCinco', 'dir', D], 180);
  Proy := D + '\AppCinco.dproj';
  Guarda('AppCinco\UDM.pas', '''
    unit UDM;
    interface
    uses System.Classes, Data.DB;
    type
      TDM = class(TDataModule)
        DS1: TDataSource;
      end;
    var
      DM: TDM;
    implementation
    {$R *.dfm}
    end.

    ''');
  var Dm := Guarda('AppCinco\UDM.dfm', '''
    object DM: TDM
      Height = 150
      Width = 215
      object DS1: TDataSource
        Left = 8
        Top = 8
      end
    end

    ''');
  Llama('delphi_config', ['command', 'add-unit', 'project', Proy, 'path', D + '\UDM.pas'], 300);
  Guarda('Vistas\UVista.pas', '''
    unit UVista;
    interface
    uses System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.DBCtrls, UDM;
    type
      TVista = class(TForm)
        DBEdit1: TDBEdit;
      end;
    var
      Vista: TVista;
    implementation
    {$R *.dfm}
    end.

    ''');
  var Vista := Guarda('Vistas\UVista.dfm', '''
    object Vista: TVista
      Left = 0
      Top = 0
      object DBEdit1: TDBEdit
        Left = 8
        Top = 8
        Width = 121
        Height = 21
        DataSource = DM.DS1
        TabOrder = 0
      end
    end

    ''');
  Llama('delphi_config', ['command', 'add-searchpath', 'project', Proy, 'path', '..\Vistas'], 300);
  var XLeido := D + '\AppCinco.dpr';
  EscribeCrudo(XLeido, AUtf8(StringReplace(TalCual(XLeido), 'uses'#13#10, 'uses'#13#10'  UVista,'#13#10, [])));
  var Antes := Compila(Proy);
  R := Llama('delphi_designer', ['command', 'set', 'path', Dm, 'component', 'DM', 'prop', 'Name', 'value', 'Datos'], 300);
  JLeido := TJson.De(R);
  Check('T5 el Name de un modulo de datos: el form del search path que lo nombra cambia tambien (ROJO: DM.DS1, sin decirlo)',
    Antes.Si and JLeido['applied'].Si and TalCual(Vista).Contains('DataSource = Datos.DS1') and R.Contains('UVista.dfm') and
    Compila(Proy).Si, Dice([Antes.Txt, Copy(R, 1, 700)]));
  // T6 (el mejor de cuatro: la carga de la maquina suma, nunca resta)
  Proyecto(Proy, Dpr, 'AppSeis', '''
    uses UBase;
    begin
      Writeln(Suma(3, 4));
    end.

    ''', ['NucleoUno']);
  // (segundos, si acerto) de cada uno: solo cuenta el tiempo de uno que contesto bien (M07, auditoria de la 1.37)
  var Tardo: TArray<string> := nil;
  var Mejor: Double := 99;
  for var X := 0 to 3 do
  begin
    var T0 := Segundos;
    R := Llama('delphi_references', ['path', Dpr, 'line', 4, 'character', 11], 600);
    var Seg := Segundos - T0;
    var Acerto := TJson.De(R)['confirmed'].Txt.Contains('AppSeis.dpr');
    if Acerto then
      Mejor := Min(Mejor, Seg);
    Tardo := Tardo + [Junta([Format('%.2f', [Seg]), BoolToStr(Acerto, True)])];
  end;
  Check('T6 references en caliente, por debajo de 1 s (ROJO en la r4: 1,6 el mejor; ahora, 0,4)',
    Mejor < 1.0, Dice([Junta(Tardo), Cola(R, 400)]));
end;

initialization
  Apunta('rename_search_path_137', '1.37.0: lo nuestro que un rename encuentra por el search path', TRenameSearchPath137);

end.
