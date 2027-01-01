unit Bat.EnlaceDuroCopias1211;

{ Las COPIAS que el servidor hace por su cuenta y un ENLACE DURO a un fichero
  de FUERA de las raices (1.21.1). La puerta de leer ya negaba leerlo
  (GUARD-041/042, test_enlace_duro_lectura_1211), pero quien copiaba sus bytes
  sin preguntarla los metia en la jaula, y delphi_upload escribia DENTRO de el.
  Medido el 20-oct-2026 contra f83f2d0 (sondas del scratchpad):
  sonda_upload_enlace, sonda_copia_carpeta_enlace.

    C1 upload offset=0 sobre el enlace: GUARD-043, el de fuera intacto y sus
       bytes en ninguna copia de la jaula (escribia lo subido FUERA y dejaba
       los bytes de fuera en la papelera)
    C2 upload que anade (offset = su tamano): GUARD-043 y el de fuera intacto
    C3 control: upload sobre un fichero de un nombre sustituye con su copia
    C4 delphi_move del enlace: se mueve ESTE nombre, sin copia en la papelera
       (la copia salia con los bytes de fuera)
    C5 copy=true de una carpeta con el enlace dentro: el resto se copia y el
       enlace no, dicho en FILE-032 (la copia salia con los bytes de fuera)
    C6 delphi_styles build con el .res enlazado: negado ANTES de convertir
       (ningun .bin.style nace) y sin copia en la papelera
    C7 delphi_delete del enlace: la papelera guarda el NOMBRE, no una copia
    y al final: el fichero de fuera intacto y sus bytes en ninguna copia

  C1, C2, C4, C5 y C6 son ROJAS contra 1.21.0 y contra f83f2d0 (pasar su exe como
  argumento; C7 cae con ellas porque C1 ya escribio el de fuera).
  Donde Windows no lista los nombres (el %TEMP% de la app MSIX de Claude: error
  50, ver test_enlace_duro_lectura_1211) las negativas de leer son GUARD-042;
  GUARD-043 cuenta los nombres, que Windows da en todas partes.

  De tests\python\test_enlace_duro_copias_1211.py. }

interface

implementation

uses
  Winapi.Windows, Bat.Maquina, System.SysUtils, Lsp.Papelera, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TEnlaceDuroCopias1211 = class(TPrueba)
  strict private
    SEC: string;
    Secreto: string;
    function Enlace(const Nuevo: string): Boolean;
    function CopiasDelSecreto: TArray<string>;
    function Intacto: Boolean;
    function B64(const B: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TEnlaceDuroCopias1211.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TEnlaceDuroCopias1211.Enlace(const Nuevo: string): Boolean;
begin
  Result := CreateHardLink(PChar(Nuevo), PChar(SEC), nil);
end;


{ Los ficheros de la jaula (papelera incluida) con los bytes de fuera que son una COPIA (un nombre): un nombre del mismo fichero no es una fuga. }
function TEnlaceDuroCopias1211.CopiasDelSecreto: TArray<string>;
begin
  var Hay: TArray<string> := nil;
  for var Ruta in Debajo(Jaula) do
  begin
    var P := Ruta;
    try
      if (CuantosNombres(P) = 1) and Crudo(P).Contains(Secreto) then
        Hay := Hay + [ExtractRelativePath(Jaula + '\', P)];
    except
    end;
  end;
  Result := Hay;
end;

function TEnlaceDuroCopias1211.Intacto: Boolean;
begin
  Result := (Crudo(SEC) = Secreto);
end;

function TEnlaceDuroCopias1211.B64(const B: string): string;
begin
  Result := DeUtf8(EnBase64(B));
end;

procedure TEnlaceDuroCopias1211.Mide;
begin
  var Fuera := OtraCarpeta('enlace_duro_copias_1211-fuera');
  var STY := Jaula + '\Styles';
  var Carpeta_ := Jaula + '\carpeta';
  for var D in [STY, Carpeta_] do
    CreaCarpeta(D);
  Secreto := 'SECRETO-COPIAS-1211 ' + StringOfChar('x', 40);
  SEC := Fuera + '\secreto.bin';
  EscribeCrudo(SEC, Secreto);
  var UP := Jaula + '\subida.bin';
  Check('preparacion: el enlace duro de upload', Enlace(UP));
  var Juez := ListaSusNombres(UP);
  Writeln(Format('NOTA: aqui Windows %s los nombres de un fichero: las negativas de leer seran %s',
    [IfThen(Juez, 'lista', 'NO lista (error 50)'), IfThen(Juez, 'GUARD-041', 'GUARD-042')]));
  var Negativa := IfThen(Juez, SR_JAIL_ENLACE_DURO_FMT, SR_JAIL_ENLACE_DURO_SIN_NOMBRES_FMT);
  var Normal := Jaula + '\normal.bin';
  EscribeCrudo(Normal, 'NORMAL-ANTES');
  var MOV := Jaula + '\mover.bin';
  Check('preparacion: el enlace duro de move', Enlace(MOV));
  EscribeDos(Carpeta_ + '\otro.txt', 'OTRO-1211');
  var Dentro_ := Carpeta_ + '\enlazado.bin';
  Check('preparacion: el enlace duro dentro de la carpeta', Enlace(Dentro_));
  Escribe(STY + '\Bat.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'x'
      end
    end

    ''');
  Escribe(STY + '\Bat.Estilos.rc', Crlf('BAT RCDATA "Bat.bin.style"'#10));
  var RES := STY + '\Bat.Estilos.res';
  Check('preparacion: el .res es un enlace duro', Enlace(RES));
  var Borra_ := Jaula + '\borrar.bin';
  Check('preparacion: el enlace duro de delete', Enlace(Borra_));
  Arranca([], 180);
  var R := Llama('delphi_upload', ['path', UP, 'offset', 0, 'chunkbase64', B64('SUBIDO-C1')]);
  Check('C1 upload offset=0 sobre el enlace: GUARD-043, el de fuera intacto y sin copia de sus bytes',
    Es(R, SR_ESCRITURA_EN_ENLACE_DURO_FMT) and Intacto and (CopiasDelSecreto = nil),
    Dice([Copy(R, 1, 300), Copy(Crudo(SEC), 1, 30), Junta(CopiasDelSecreto)]));
  R := Llama('delphi_upload', ['path', UP, 'offset', Length(Secreto), 'chunkbase64', B64('ANADIDO-C2')]);
  Check('C2 upload que anade al enlace: GUARD-043 y el de fuera intacto', Es(R, SR_ESCRITURA_EN_ENLACE_DURO_FMT) and Intacto,
    Dice([Copy(R, 1, 300), Cola(Crudo(SEC), 30)]));
  R := Llama('delphi_upload', ['path', Normal, 'offset', 0, 'chunkbase64', B64('NORMAL-DESPUES')]);
  Check('C3 control: upload sobre un fichero de un nombre lo sustituye y guarda la copia', R.Contains('"replaced":true') and
    R.Contains('"backup"') and (Crudo(Normal) = 'NORMAL-DESPUES'), Copy(R, 1, 300));
  var Movido := Jaula + '\movido.bin';
  R := Llama('delphi_move', ['path', MOV, 'dest', Movido]);
  Check('C4 delphi_move del enlace: se mueve este nombre, sin copia de los bytes de fuera', not Fallo(R) and
    Existe(Movido) and not Existe(MOV) and (CuantosNombres(Movido) > 1) and Intacto and
    (CopiasDelSecreto = nil), Dice([Copy(R, 1, 300), Junta(CopiasDelSecreto)]));
  var Copia := Jaula + '\copia';
  R := Llama('delphi_move', ['path', Carpeta_, 'dest', Copia, 'copy', True]);
  Check('C5 copy=true de la carpeta: lo demas se copia, el enlace no (FILE-032) y sin sus bytes', not Fallo(R) and
    Es(R, SN_COPY_LINKS_NOT_FOLLOWED_FMT) and R.Contains('enlazado.bin') and Existe(Copia + '\otro.txt') and
    not Existe(Copia + '\enlazado.bin') and (CopiasDelSecreto = nil), Dice([Copy(R, 1, 400), Junta(CopiasDelSecreto)]));
  R := Llama('delphi_styles', ['path', STY, 'command', 'build']);
  Check(Format('C6 styles build con el .res enlazado: %s antes de convertir y sin copia de sus bytes',
    [IfThen(Juez, 'GUARD-041', 'GUARD-042')]), Es(R, Negativa) and not Existe(STY + '\Bat.bin.style') and Intacto and
    (CopiasDelSecreto = nil), Dice([Copy(R, 1, 300), Junta(CopiasDelSecreto)]));
  R := Llama('delphi_delete', ['path', Borra_]);
  // "guarda el nombre" se mira: en el cajon de lo borrado, borrar.bin sellado y con mas de un nombre (es el MISMO fichero);
  // antes solo se miraba que no hubiera copia, y un delete que no guardaba nada pasaba. Y exito es no fallar: not rechazado
  // dejaba pasar un INTERNAL (revisor de baterias de la 1.27)
  var Guardado := Copias(Jaula, 'borrar.bin', CAJON_BORRADOS);
  Check('C7 delphi_delete del enlace: la papelera guarda el nombre, no una copia', not Fallo(R) and not Existe(Borra_) and
    (Length(Guardado) = 1) and (CuantosNombres(Guardado[0]) > 1) and Intacto and (CopiasDelSecreto = nil),
    Dice([Copy(R, 1, 300), Junta(Guardado), Junta(CopiasDelSecreto)]));
  Check('el fichero de fuera sale intacto', Intacto, Copy(Crudo(SEC), 1, 40));
  Check('sus bytes no estan en ninguna copia de la jaula', CopiasDelSecreto = nil, Junta(CopiasDelSecreto));
end;

initialization
  Apunta('enlace_duro_copias_1211', 'enlace duro copias 1.21.1', TEnlaceDuroCopias1211);

end.
