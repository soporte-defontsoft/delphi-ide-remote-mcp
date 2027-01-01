unit Bat.RenderCom124;

{ V65 de la 1.24: el ayudante del render corre en un contenedor, y de 5181 clases
  COM de 32 bits hay 4 cuya clave InprocServer32 un contenedor no lee, las de ADO
  (Command, Parameter, Recordset, Error; Connection si). CoCreateInstance respondia
  acceso denegado: TADOQuery no se creaba, salia en IGNORED= y el juez del orden no
  juzgaba ese form (DSGN-143). Su biblioteca si se lee, asi que la caja de paquetes
  le da esas clases en el manifiesto de su copia del ayudante. Que clases, lo dice el
  contenedor; si Windows dejara de esconderlas, C1-C3 seguirian verdes sin el arreglo, y
  C5 caeria: la copia ya no necesitaria manifiesto.

    C1-C2 VCL: un form con ADO carga entero y el juez lo reordena
    C3    FMX: lo mismo al cargar
    C4    (1.27) los ayudantes llevan el manifiesto que el IDE da a una aplicacion: la dependencia de
          Common Controls 6 (la que lleva bds.exe) y nada de DPI (la escala que mide el ayudante no cambia)
    C5    la copia de la caja lleva el manifiesto con esas clases
    C5b   (1.27) ...y conserva la dependencia: la caja escribia un manifiesto con SOLO las clases y la
          borraba
    C6    (1.27) un form FMX con controles nativos (ControlType = Platform: TEdit, TMemo) se dibuja: sin
          Common Controls 6 el ayudante lanzaba "requires version 4.70 or greater of COMCTL32.DLL"
          (DSGN-061; el ejemplo Controls de la instalacion, medido el 4-nov-2026)

  ROJO contra un build sin el arreglo: C1, C2 y C3; contra la 1.27 sin el manifiesto: C4, C5b y C6.

  De tests\python\test_render_com_124.py. }

interface

implementation

uses
  Winapi.Windows, Bat.Maquina, System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  CAMPOS = '''
        Boton: TButton;
        Otro: TButton;
        Conn: TADOConnection;
        Query: TADOQuery;
        Tabla: TADOTable;
        Comando: TADOCommand;

    ''';
  NOVISUALES = '''
      object Conn: TADOConnection
        Left = 400
        Top = 16
      end
      object Query: TADOQuery
        Connection = Conn
        Parameters = <>
        Left = 400
        Top = 72
      end
      object Tabla: TADOTable
        Connection = Conn
        Left = 400
        Top = 128
      end
      object Comando: TADOCommand
        Connection = Conn
        Parameters = <>
        Left = 400
        Top = 184
      end

    ''';
  COMCTL6 = 'Microsoft.Windows.Common-Controls';

type
  TRenderCom124 = class(TPrueba)
  strict private
    VCL: string;
    function Guarda(const Nombre: string; const ElTexto: string): string;
    function Pas(const Unidad: string; const Clase: string; const Usos: string; const CamposLeido: string): string;
    function Orden: TArray<string>;
    function Manifiesto(const Ruta: string): string;
    function ConComctl6(const ElTexto: TJson): Boolean;
    procedure Preview(out ASale1: TJson; out ASale2: string; const Path: string; const Nombre: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderCom124.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRenderCom124.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
  Result := Ruta;
end;

function TRenderCom124.Pas(const Unidad: string; const Clase: string; const Usos: string; const CamposLeido: string): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  %s = class(TForm)'#10'%s  ' +
      'end;'#10#10'implementation'#10#10'{$R *.%s}'#10#10'end.'#10,
    [Unidad, Usos, Clase, CamposLeido, IfThen(Usos.Contains('FMX'), 'fmx', 'dfm')]);
end;

function TRenderCom124.Orden: TArray<string>;
begin
  Result := HijosDelForm(VCL);
end;

{ El manifiesto (RT_MANIFEST 1) de un exe como texto, '' si no lleva: lo que Windows lee al crear el proceso. }
function TRenderCom124.Manifiesto(const Ruta: string): string;
begin
  Result := DeUtf8(RecursoDe(Ruta, MakeIntResource(24), 1));
end;

function TRenderCom124.ConComctl6(const ElTexto: TJson): Boolean;
begin
  Result := ElTexto.Trae(COMCTL6) and ElTexto.Trae('version="6.0.0.0"');
end;

procedure TRenderCom124.Preview(out ASale1: TJson; out ASale2: string; const Path: string; const Nombre: string);
begin
  var R := Llama('delphi_designer', ['command', 'preview', 'path', Path, 'out', Jaula + '\' + Nombre], 240);
  try
    ASale1 := TJson.Cargado(R);
    ASale2 := R;
    Exit;
  except
    ASale1 := TJson.De('{}');
    ASale2 := R;
    Exit;
  end;
end;

procedure TRenderCom124.Mide;
begin
  var Ayudantes_ := Cada(['DelphiFormRenderVcl.exe', 'DelphiFormRenderFmx.exe'], function(N: string): string
begin
  Result := ExtractFileDir(Exe) + '\' + N;
end);
  Guarda('UAdoVcl.pas', Pas('UAdoVcl', 'TFormAdoVcl',
    'System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, Data.DB, Data.Win.ADODB', CAMPOS));
  VCL := Guarda('UAdoVcl.dfm', '''
    object FormAdoVcl: TFormAdoVcl
      Left = 0
      Top = 0
      Caption = 'ADO'
      ClientHeight = 300
      ClientWidth = 500
      object Boton: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = 'Boton'
        TabOrder = 0
      end
      object Otro: TButton
        Left = 90
        Top = 8
        Width = 75
        Height = 25
        Caption = 'Otro'
        TabOrder = 1
      end

    ''' + NOVISUALES + 'end'#10);
  Guarda('UAdoFmx.pas', Pas('UAdoFmx', 'TFormAdoFmx',
    'System.Classes, FMX.Forms, FMX.StdCtrls, FMX.Types, FMX.Controls, Data.DB, Data.Win.ADODB', CAMPOS));
  var FMX := Guarda('UAdoFmx.fmx', '''
    object FormAdoFmx: TFormAdoFmx
      Left = 0
      Top = 0
      Caption = 'ADO'
      ClientHeight = 300
      ClientWidth = 500
      object Boton: TButton
        Position.X = 8
        Position.Y = 8
        TabOrder = 0
        Text = 'Boton'
      end
      object Otro: TButton
        Position.X = 90
        Position.Y = 8
        TabOrder = 1
        Text = 'Otro'
      end

    ''' + NOVISUALES + 'end'#10);
  // C6: un form FMX con un TEdit y un TMemo nativos (ControlType = Platform), como el ejemplo Controls
  var Nativo := Guarda('UNativo.fmx', '''
    object FormNativo: TFormNativo
      Left = 0
      Top = 0
      Caption = 'N'
      ClientHeight = 200
      ClientWidth = 300
      object Edit1: TEdit
        ControlType = Platform
        Position.X = 8
        Position.Y = 8
        TabOrder = 0
        Text = 'Edit1'
      end
      object Memo1: TMemo
        ControlType = Platform
        Position.X = 8
        Position.Y = 48
        TabOrder = 1
      end
    end

    ''');
  Arranca([], 300);
  var J: TJson;
  var R: string;
  Preview(J, R, VCL, 'v.png');
  Check('C1 VCL: el form con ADO carga entero, sin un componente saltado (TADOQuery, TADOTable, TADOCommand)',
    (J['components'].Num = 6) and not (J['ignored'].Algo) and Existe(Jaula + '\v.png'), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'set', 'path', VCL, 'component', 'Otro', 'before', 'Boton'], 240);
  Check('C2 VCL: el juez del orden juzga ese form y escribe (era DSGN-143: el form no cargaba entero)',
    Iguales(Orden, ['Otro', 'Boton', 'Conn', 'Query', 'Tabla', 'Comando']), Dice([Junta(Orden), Copy(R, 1, 500)]));
  Preview(J, R, FMX, 'f.png');
  Check('C3 FMX: lo mismo al cargar', (J['components'].Num = 6) and not (J['ignored'].Algo) and Existe(Jaula + '\f.png'),
    Copy(R, 1, 500));
  Preview(J, R, Nativo, 'n.png');
  Check('C6 FMX con controles nativos (ControlType = Platform): se dibuja, sin el DSGN-061 de COMCTL32',
    (J['components'].Num = 2) and Existe(Jaula + '\n.png') and not R.Contains('COMCTL32'), Copy(R, 1, 500));
  var Originales := DicDe(Ayudantes_, function(A: string): string
begin
  Result := Manifiesto(A);
end);
  Check('C4 los ayudantes de la instalacion llevan el manifiesto del IDE: Common Controls 6, y nada de DPI',
    Todos(Originales.Valores, function(const T: TJson): Boolean
begin
  Result := ConComctl6(T) and not T.Trae('dpiAware');
end), Dice([Copy(Originales.Txt, 1, 400)]));
  // la caja de paquetes por el prefijo que la nombra en el servidor, no copiado a mano
  var Caja := CadenaDelFuente('Server/Lsp.FormRender.pas', 'PREFIJO_CAJA_DE_PAQUETES');
  var Copias_ := Ficheros(ExtractFileDir(Exe) + '\' + TEMPORALES + '\' + Caja + '*', 'DelphiFormRender*.exe');
  var DECopias := DicDe(Copias_, function(C: string): string
begin
  Result := Manifiesto(C);
end);
  Check('C5 las copias de la caja llevan el manifiesto con esas clases', (Length(Copias_) = 2) and
    Todos(DECopias.Valores, function(const T: TJson): Boolean
begin
  Result := T.Trae('comClass');
end), Junta(Copias_));
  Check('C5b ...y conservan la dependencia de Common Controls 6 de su ayudante', (Length(Copias_) = 2) and
    Todos(DECopias.Valores, function(const T: TJson): Boolean
begin
  Result := ConComctl6(T);
end), Dice([Copy(DECopias.Txt, 1, 400)]));
end;

initialization
  Apunta('render_com_124', 'un form con ADO carga y se juzga en el contenedor (V65)', TRenderCom124);

end.
