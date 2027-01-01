unit Bat.RenderJaula118;

{ Puerta previa del renderizador: literal entero, relativo, lista, item y state.
  Solo cobayas DUMMY. Claude ejecuta esta bateria; el mutante retira la llamada
  a LiteralesDeRenderDenegados en CorreEnSuContenedor, recompila Win64 y debe
  ponerla roja.

  Desde V65 de la 1.24 el ayudante corre en un contenedor: lo de fuera de las raices
  no lo alcanza (lo mide el AVI de fuera, que no abre), y la puerta solo mira lo que
  el contenedor SI lee, las carpetas del sistema, y por el TEXTO: la misma respuesta
  exista el fichero o no. Lo que dijera otra cosa seria un oraculo de existencia.

  De tests\python\test_render_jaula_118.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts,
  Bat.Ide;

{$TEXTBLOCK LF}

type
  TRenderJaula118 = class(TPrueba)
  strict private
    SIS: string;
    F: string;
    Srv_: TCliente;
    procedure Write(const S: string);
    function Form(const S: string): string;
    function Literal(const S: string): string;
    function Preview(const N: string; const State: string = ''): string;
    function Ok(const Sale: string): Boolean;
    procedure Denied(const N: string; const Sale: string; const Prop: string);
    function SinAbrir(const Sale: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderJaula118.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

procedure TRenderJaula118.Write(const S: string);
begin
  EscribeDos(F, S);
end;

function TRenderJaula118.Form(const S: string): string;
begin
  Result := '''
    object Dummy: TDummy
     ClientWidth = 160
     ClientHeight = 100

    ''' + S + #10'end'#10;
end;

function TRenderJaula118.Literal(const S: string): string;
begin
  Result := '''' + S.Replace('''', '''''') + '''';
end;

function TRenderJaula118.Preview(const N: string; const State: string = ''): string;
begin
  Result := Srv_.Call('delphi_designer', ['command', 'preview', 'path', F, 'out', Jaula + '\' + N + '.png', 'inline', 'false',
    'state', State]);
end;

function TRenderJaula118.Ok(const Sale: string): Boolean;
begin
  try
    Exit(MatchStr(TJson.Cargado(Sale)['framework'].Txt, ['vcl', 'fmx']));
  except
    Exit(False);
  end;
end;

procedure TRenderJaula118.Denied(const N: string; const Sale: string; const Prop: string);
begin
  Check(N + ' se niega antes del ayudante', Es(Sale, SR_DESIGNER_LITERAL_FUERA_FMT) and Sale.Contains(Prop),
    Copy(Sale, 1, 400));
  Check(N + ' no muestra valor', not RutaReal(Sale).Contains(SIS) and not Sale.Contains('win.ini'), Copy(Sale, 1, 400));
end;

function TRenderJaula118.SinAbrir(const Sale: string): Boolean;
begin
  // lo intento y no llego: el contenedor no lo deja leer. Por el id del catalogo y el form que nombra; el motivo es el texto
  // de la VCL (Cannot open AVI) en el idioma de sus recursos, y que es el AVI lo dice el control: el mismo form con el AVI
  // junto a el se dibuja
  Result := Es(Sale, SR_DESIGNER_RENDER_FALLO_FMT) and Sale.Contains(ExtractFileName(F));
end;

procedure TRenderJaula118.Mide;
var
  N: string;
  Sale: string;
begin
  var OUT_ := Base + '\DUMMY-outside';
  CreaCarpeta(OUT_);
  var Avi := OUT_ + '\DUMMY.avi';
  SacaFichero('Render/Pruebas/DUMMY/DUMMY.avi', Avi);
  // lo que el contenedor si leeria, y uno que no existe en el mismo sitio
  var Windir := GetEnvironmentVariable('WINDIR');
  SIS := Windir + '\win.ini';
  var SISNO := Windir + '\no-existe-v65.ini';
  Check('fixture win.ini existe y su gemelo no', TFile.Exists(SIS) and not Existe(SISNO));
  var Inside := Jaula + '\DUMMY.avi';
  CopiaFichero(Avi, Inside);
  Srv_ := Arranca([], 110);
  F := Jaula + '\DUMMY.dfm';
  var Template := FuenteEntero('Render/Pruebas/DUMMY/DUMMY-path.dfm').Replace(#13#10, #10);
  // el AVI RELATIVO junto al form: se le copia con el form, porque alli donde esta el contenedor no lo alcanza (V65 de la
  // 1.24)
  Write(Template);
  var R := Preview('relativo-propio');
  Check('control AVI relativo junto al form: se dibuja (viaja con el form)', Ok(R), Copy(R, 1, 400));
  // ...tambien en una subcarpeta; y uno que sube de la carpeta del form no viaja
  var Sub := Jaula + '\res';
  CreaCarpeta(Sub);
  CopiaFichero(Avi, Sub + '\DUMMY.avi');
  Write(Template.Replace('DUMMY.avi', 'res\DUMMY.avi'));
  R := Preview('relativo-sub');
  Check('control AVI en una subcarpeta del form: se dibuja, en su sitio', Ok(R), Copy(R, 1, 400));
  // por su ruta entera ni el propio: el contenedor no lee las raices, y un componente que abre lo que le dicen no puede. Es el
  // precio de V65
  Write(Template.Replace('DUMMY.avi', Inside));
  R := Preview('inside');
  Check('un AVI por su ruta entera, aunque sea de la raiz: no lo abre, y lo dice', SinAbrir(R), Copy(R, 1, 400));
  // LO QUE MIDE LA JAULA: el AVI de fuera no se abre, y se intento
  Write(Template.Replace('DUMMY.avi', Avi));
  R := Preview('outside');
  Check('AVI exterior: el ayudante lo intenta y el contenedor no lo deja', SinAbrir(R), Copy(R, 1, 400));
  Check('AVI exterior: la respuesta no nombra la carpeta de fuera', not RutaReal(R).Contains(Avi) and
    not R.Contains('DUMMY-outside'), Copy(R, 1, 400));
  Write(Template.Replace('DUMMY.avi', SIS));
  Denied('un fichero del sistema', Preview('sistema'), 'FileName');
  // ...y el mismo form en BINARIO (1.5 de la lista de medidas, V51 de la 1.23): la puerta lo lee por el lector existente
  // (TStyleDoc, tambien el binario) y lo niega igual; de control, el binario con el AVI propio
  var LosN1: TArray<string> := ['binario de sistema', 'binario propio'];
  var LosRuta1: TArray<string> := [SIS, 'DUMMY.avi'];
  var LosNiega1: TArray<Boolean> := [True, False];
  for var N1 := 0 to 1 do
  begin
    N := LosN1[N1];
    var Ruta := LosRuta1[N1];
    var Niega := LosNiega1[N1];
    Write(Template.Replace('DUMMY.avi', Ruta));
    var Conv := Srv_.Call('delphi_designer', ['command', 'to-binary', 'path', F]);
    // en disco va con la envoltura de recurso que escribe el IDE: TPF0 en la cabecera, no en el byte 0
    Check(N + ' (fixture): el form paso a binario', Copy(Crudo(F), 1, 64).Contains('TPF0'), Copy(Conv, 1, 300));
    Sale := Preview(N.Replace(' ', '-'));
    if Niega then
      Denied(N, Sale, 'FileName')
    else
      Check('control ' + N + ': el binario con el AVI propio se dibuja', Ok(Sale), Copy(Sale, 1, 400));
  end;
  // EL ORACULO (V65): un Caption que nombra un fichero de fuera se dibuja exista o no; uno del sistema se niega exista o no.
  // La respuesta no dice si esta
  var NoEsta := OUT_ + '\no-existe-v65.txt';
  Write(Form(' Caption = ' + Literal(Avi)));
  var A := Preview('existe');
  Write(Form(' Caption = ' + Literal(NoEsta)));
  var B := Preview('no-existe');
  Check('sin oraculo: un literal de fuera se dibuja exista o no', Ok(A) and Ok(B), Dice([Copy(A, 1, 300), Copy(B, 1, 300)]));
  Write(Form(' Caption = ' + Literal(SIS)));
  A := Preview('sis-existe');
  Write(Form(' Caption = ' + Literal(SISNO)));
  B := Preview('sis-no-existe');
  Check('sin oraculo: uno del sistema se niega exista o no, con el mismo texto', Es(A, SR_DESIGNER_LITERAL_FUERA_FMT) and
    (A = B), Dice([Copy(A, 1, 300), Copy(B, 1, 300)]));
  // el ayudante resuelve un relativo desde su carpeta, la de esta llamada en nuestra casa: subiendo desde ahi llegaria a
  // Windows
  var CasaEtapa := Base + '\srv\' + TEMPORALES + '\designer\x';
  N := 'absoluto';
  var V := Literal(SIS);
  Write(Form(' Caption = ' + V));
  Denied(N, Preview(N), 'Caption');
  N := 'escapes';
  V := '';
  for var C in SIS do
    V := V + '#' + IntToStr(Ord(C));
  Write(Form(' Caption = ' + V));
  Denied(N, Preview(N), 'Caption');
  N := 'relativo';
  V := Literal(ExtractRelativePath(CasaEtapa + '\', SIS));
  Write(Form(' Caption = ' + V));
  Denied(N, Preview(N), 'Caption');
  N := 'trozos';
  V := Literal(Copy(SIS, 1, Length(SIS) div 2)) + ' +'#10'   ' + Literal(SIS.Substring(Length(SIS) div 2));
  Write(Form(' Caption = ' + V));
  Denied(N, Preview(N), 'Caption');
  Write(Form(' object Memo1: TMemo'#10' Lines.Strings = ('#10' ' + Literal(SIS) + #10' )'#10' end'));
  Denied('lista', Preview('list'), 'Lines.Strings');
  // V109 de la 1.23.1: la lista como la ESCRIBE EL IDE, con el ')' detras del ultimo elemento. La de arriba lo pone en su
  // propia linea y pasaba por la forma de la fixture: el ultimo elemento (y el unico) no se juzgaba y el form se dibujaba
  // (medido en produccion con un TListBox)
  var Filas2: TArray<TArray<string>> := [
    ['lista del IDE, el unico', Literal(SIS) + ')'],
    ['lista del IDE, el ultimo de dos', '''primero'''#10' ' + Literal(SIS) + ')'],
    ['lista del IDE, el ultimo en trozos', '''primero'''#10' ' + Literal(Copy(SIS, 1, Length(SIS) div 2)) + ' +'#10'   ' +
      Literal(SIS.Substring(Length(SIS) div 2)) + ')']];
  for var Fila in Filas2 do
  begin
    N := Fila[0];
    var Cuerpo := Fila[1];
    Write(Form(' object Memo1: TMemo'#10' Lines.Strings = ('#10' ' + Cuerpo + #10' end'));
    Denied(N, Preview(N.Replace(' ', '-').Replace(',', '')), 'Lines.Strings');
  end;
  Write(Form('''
     object Memo1: TMemo
     Lines.Strings = (
     'uno'
     'dos')
     end
    '''));
  Check('control lista del IDE sin rutas: se dibuja', Ok(Preview('lista-normal')));
  Write(Form(' object Grid1: TGridPanel'#10' ColumnCollection = <'#10' item'#10' Value = 1.0'#10' DUMMY = ' + Literal(SIS) +
    #10' end>'#10' end'));
  Denied('item', Preview('item'), 'DUMMY');
  Write(Form(''));
  Denied('state', Preview('state', 'Dummy.Caption=' + SIS), 'Dummy.Caption');
  Write(Form(' Caption = ''Texto ordinario'''));
  Check('control texto no ruta funciona', Ok(Preview('normal')));
  // un texto cualquiera no es una ruta, aunque lleve lo que una ruta no puede llevar (TPath.GetExtension lanzaba con un |:
  // DSGN-116, medido contra un form real)
  Write(Form(' Caption = ''a|b<c>:d?.txt'''));
  R := Preview('raro');
  Check('control un texto con caracteres que una ruta no lleva se dibuja', Ok(R), Copy(R, 1, 300));
  // El mismo literal en un hermano inline, no solo en la form pedida.
  var Child := Jaula + '\DUMMY-child.dfm';
  EscribeDos(Child, 'object Child: TDummyChild'#10' Caption = ' + Literal(SIS) + #10'end'#10);
  Write(Form(' inline F: TDummyChild'#10' end'));
  Denied('hermano', Preview('sibling'), 'Caption');
  Borra(Child);
  // El presupuesto se cuenta antes de cargar y suma los hermanos - los de un form que toma una clase de su carpeta (aqui, un
  // frame inline): los hermanos van a demanda (D4 de la 1.35), y a uno que no los usa ni se le copian ni se le juzgan
  Write(Form(' inline F: TDummyChild'#10' end'));
  EscribeDos(Child, 'object Child: TDummyChild'#10' Caption = ' + Literal(StringOfChar('X', (16 * 1024) * 1024)) + #10'end'#10);
  Sale := Preview('budget-sibling');
  Check('presupuesto previo del hermano', Es(Sale, SR_DESIGNER_LITERAL_TOPE_FMT), Copy(Sale, 1, 350));
  Borra(Child);
  var Other := Jaula + '\DUMMY-other.dfm';
  for var Sibling in [Child, Other] do
  begin
    EscribeDos(Sibling, 'object Child: TDummyChild'#10' Caption = ' + Literal(StringOfChar('X', (9 * 1024) * 1024)) +
      #10'end'#10);
  end;
  Sale := Preview('budget-total');
  Check('presupuesto suma hermanos individualmente menores', Es(Sale, SR_DESIGNER_LITERAL_TOPE_FMT), Copy(Sale, 1, 350));
  Write(Form(' Caption = ''DUMMY control'''));
  Sale := Preview('budget-no-los-usa');
  Check('...y a un form que no toma nada de su carpeta, esos hermanos no le cuentan: se dibuja (D4 de la 1.35; ROJO ' +
      'contra 41e0f2fd: el tope)', Ok(Sale), Copy(Sale, 1, 350));
  Borra(Child);
  Borra(Other);
  Write(Form(' object Image1: TImage'#10' Picture.Data = {'#10 + DupeString(DupeString('00', 64) + #10, 131072) +
    '}'#10' end'));
  Sale := Preview('budget-blob');
  Check('presupuesto previo de la form', Es(Sale, SR_DESIGNER_LITERAL_TOPE_FMT), Copy(Sale, 1, 350));
  Write(Form(' Caption = ''DUMMY control'''));
  Check('control pequeno despues de rechazos', Ok(Preview('budget-after')));
  Check('servidor vivo', not Fallo(Srv_.Call('delphi_list', ['root', Jaula])));
  // una carpeta donde la sesion no puede escribir (una referencia, un ReadOnlyPaths): el codigo de diseno de los paquetes
  // escribe RELATIVO al cwd (revisor del 2af, M3), y el cwd es siempre la carpeta de la llamada: el AVI relativo se carga, y
  // la carpeta queda como estaba
  var RO := Jaula + '\solo';
  CreaCarpeta(RO);
  CopiaFichero(Avi, RO + '\DUMMY.avi');
  var Fro := RO + '\DUMMY.dfm';
  EscribeDos(Fro, Template);
  var AntesRo := Nombres(RO);
  var Srv2: TCliente := Arranca(['DELPHI_MCP_READONLY_PATHS=' + RO], 110);
  R := Srv2.Call('delphi_designer', ['command', 'preview', 'path', Fro]);
  Check('en una carpeta de solo lectura: el AVI relativo se dibuja, y nada cambia alli', Ok(R) and
    Iguales(Nombres(RO), AntesRo), Dice([Copy(R, 1, 300), Junta(Nombres(RO))]));
  Recoge;
  Check('BASE borrada con el exe', not Existe(Base));
end;

initialization
  Apunta('render_jaula_118', 'render jaula 118', TRenderJaula118);

end.
