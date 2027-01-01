unit Bat.EnlaceDuroLectura1211;

{ Un ENLACE DURO en la jaula a un fichero de FUERA de las raices (2al-H2,
  1.21.1). Es el MISMO fichero con otro nombre: la jaula miraba el nombre (y su
  ruta real, que para un enlace duro es la suya) y lo dejaba leer. Medido el
  20-oct-2026 contra 1.21.0: delphi_read y delphi_search leian el secreto, y
  delphi_styles build lo metia en el .res. El juez es Windows: los nombres del
  fichero (FindFirstFileNameW), cada uno por la jaula.

    H1 delphi_read del enlace: GUARD-041 y el secreto no sale
    H2 delphi_search del texto del secreto: no lo encuentra
    H3 delphi_styles build con un .rc que lo incluye: el .res no lo lleva
    H4 delphi_move copy=true del enlace: negado, ninguna copia con el secreto
    H5 delphi_textedit del enlace: negado y el fichero de fuera intacto
    H6 delphi_fetch del enlace: negado
    H7 control: un enlace duro con los DOS nombres en la jaula se lee
    H8 control: uno cuyo otro nombre esta en una referencia (solo lectura) se lee
    H9 control: un fichero de un solo nombre (lo normal) se lee como siempre
    H10 el juez es de LEER: borrar el enlace (este nombre) si se puede, y el de
        fuera sigue intacto

  H1-H4 y H6 son ROJAS contra 1.21.0 (pasar su exe como argumento).

  EL JUEZ SE MIDE AQUI MISMO: donde Windows no lista los nombres de un fichero, la
  jaula niega con GUARD-042 (no sabe donde estan los otros). Medido el 20-oct-2026:
  bajo %TEMP% de un proceso de la app MSIX de Claude (esta bateria y su servidor)
  FindFirstFileNameW da el error 50; en D: y en C:\Windows, y desde el servicio,
  contesta. Asi que H1 espera GUARD-041 o GUARD-042 segun lo que diga el juez en
  ESTE fixture, y H7/H8 - el camino que lee - solo se miden donde contesta (si
  no, que se niegan con GUARD-042, y lo dice). El camino que lee se prueba en vivo
  contra produccion.

  De tests\python\test_enlace_duro_lectura_1211.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TEnlaceDuroLectura1211 = class(TPrueba)
  strict private
    function Enlace(const Nuevo: string; const Existente: string): Boolean;
    function NombresListables(const P: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TEnlaceDuroLectura1211.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TEnlaceDuroLectura1211.Enlace(const Nuevo: string; const Existente: string): Boolean;
begin
  Result := CreateHardLink(PChar(Nuevo), PChar(Existente), nil);
end;

{ El juez, preguntado aqui: lista Windows los nombres de p? }
function FindFirstFileName(AFichero: PChar; AFlags: DWORD; var ALargo: DWORD; ANombre: PChar): THandle; stdcall;
  external kernel32 name 'FindFirstFileNameW';

function TEnlaceDuroLectura1211.NombresListables(const P: string): Boolean;
var
  Buf: array [0 .. 32767] of Char;
begin
  var N: DWORD := Length(Buf);
  var H := FindFirstFileName(PChar(P), 0, N, Buf);
  Result := H <> INVALID_HANDLE_VALUE;
  if Result then
    Winapi.Windows.FindClose(H);
end;

procedure TEnlaceDuroLectura1211.Mide;
var
  HAYSIM: Boolean;
begin
  var Fuera := OtraCarpeta('enlace_duro_lectura_1211-fuera');
  var REF := Base + '\ref';
  var STY := Jaula + '\Styles';
  for var D in [STY, REF] do
    CreaCarpeta(D);
  var Secreto := 'SECRETO-H2-1211 ' + StringOfChar('y', 40);
  var SEC := Fuera + '\secreto.txt';
  EscribeDos(SEC, Secreto);
  var Antes := Crudo(SEC);
  var ENL := STY + '\leak.txt';
  Check('preparacion: el enlace duro a fuera se pudo crear', Enlace(ENL, SEC));
  var Solo := Jaula + '\solo.txt';
  EscribeDos(Solo, 'SOLO-1211');
  var Dentro_ := Jaula + '\dentro.txt';
  EscribeDos(Dentro_, 'DENTRO-1211');
  var Dentro2 := Jaula + '\dentro-otro-nombre.txt';
  Check('preparacion: el enlace duro con los dos nombres dentro', Enlace(Dentro2, Dentro_));
  var ENREF := REF + '\de-referencia.txt';
  EscribeDos(ENREF, 'REFERENCIA-1211');
  var Ref2 := Jaula + '\nombre-de-la-referencia.txt';
  Check('preparacion: el enlace duro con el otro nombre en la referencia', Enlace(Ref2, ENREF));
  Escribe(STY + '\Bat.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'x'
      end
    end

    ''');
  Escribe(STY + '\Bat.Estilos.rc', Crlf('X RCDATA "leak.txt"'#10));
  var Juez := NombresListables(ENL);
  Writeln(Format('NOTA: aqui Windows %s los nombres de un fichero: se espera %s',
    [IfThen(Juez, 'lista', 'NO lista (error 50)'), IfThen(Juez, 'GUARD-041', 'GUARD-042')]));
  var Negativa := IfThen(Juez, SR_JAIL_ENLACE_DURO_FMT, SR_JAIL_ENLACE_DURO_SIN_NOMBRES_FMT);
  // P3 del revisor del paisaje de la 1.29: un SYMLINK dentro de la jaula al enlace duro. El juez contaba los nombres del
  // symlink (abre sin seguirlo: uno) y lo dejaba leer: medido contra produccion el 7-nov-2026, delphi_read devolvio el fichero
  // de fuera. Crear un symlink pide el modo desarrollador o el privilegio: sin el, se dice y no se mide
  var SIM := Jaula + '\symlink-al-enlace.txt';
  try
    Exige(Symlink(SIM, ENL), 'el enlace simbolico');
    HAYSIM := True;
  except
    on E: Exception do
    begin
      HAYSIM := False;
      Writeln(Format('NOTA: no se pudo crear el symlink (%s): P3 no se mide aqui', [E]));
    end;
  end;
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + REF], 180);
  var R := Llama('delphi_read', ['path', ENL]);
  Check(Format('H1 delphi_read del enlace: %s y el secreto no sale', [IfThen(Juez, 'GUARD-041', 'GUARD-042')]),
    Es(R, Negativa) and not R.Contains('SECRETO-H2'), Copy(R, 1, 300));
  if HAYSIM then
  begin
    R := Llama('delphi_read', ['path', SIM]);
    Check('H1b P3 delphi_read de un symlink al enlace duro: negado y el secreto no sale (lo leia)', Es(R, Negativa) and
      not R.Contains('SECRETO-H2'), Copy(R, 1, 300));
    R := Llama('delphi_textedit', ['path', SIM, 'old', Secreto, 'new', 'PISADO']);
    Check('H5b P3 delphi_textedit por el symlink: negado y el de fuera intacto', Es(R, Negativa) and (Texto(SEC) = Secreto),
      Copy(R, 1, 300));
  end;
  R := Llama('delphi_search', ['root', STY, 'query', 'SECRETO-H2-1211', 'pattern', '*.txt']);
  Check('H2 delphi_search no encuentra el secreto y dice que se salto el enlace (SEARCH-003)',
    not R.Contains('SECRETO-H2') and R.Contains('"total":0') and Es(R, SN_SEARCH_ILEGIBLES_FMT) and R.Contains('leak.txt'),
    Copy(R, 1, 300));
  R := Llama('delphi_styles', ['path', STY, 'command', 'build']);
  var Res := STY + '\Bat.Estilos.res';
  var Lleva := Existe(Res) and Crudo(Res).Contains('SECRETO-H2');
  // SU negativa: el .rc nombra un fichero que la puerta de leer niega; con "not lleva" a secas pasaba un .res que no nacia por
  // cualquier causa (revisor de baterias de la 1.27)
  Check('H3 delphi_styles build: negado por lo que nombra el .rc y el .res no lleva el secreto',
    Es(R, SR_STYLES_RC_OUTSIDE_FMT) and not Lleva, Copy(R, 1, 300));
  var Copia := Jaula + '\copia.txt';
  R := Llama('delphi_move', ['path', ENL, 'dest', Copia, 'copy', True]);
  // su id, no cualquier negativa (revisor de baterias de la 1.27)
  Check('H4 delphi_move copy=true del enlace: negado y sin copia', Es(R, Negativa) and not Existe(Copia), Copy(R, 1, 300));
  R := Llama('delphi_textedit', ['path', ENL, 'old', Secreto, 'new', 'PISADO']);
  // su id (revisor de baterias de la 1.27)
  Check('H5 delphi_textedit del enlace: negado y el de fuera intacto', Es(R, Negativa) and (Crudo(SEC) = Antes),
    Copy(R, 1, 300));
  R := Llama('delphi_fetch', ['path', ENL]);
  // su id (revisor de baterias de la 1.27)
  Check('H6 delphi_fetch del enlace: negado', Es(R, Negativa) and not R.Contains('SECRETO-H2'), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Dentro2]);
  if Juez then
    Check('H7 control: con los dos nombres en la jaula se lee', R.Contains('DENTRO-1211'), Copy(R, 1, 300))
  else
    Check('H7 sin juez aqui: con los dos nombres dentro tambien se niega (GUARD-042)', Es(R, Negativa) and
      not R.Contains('DENTRO-1211'), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Ref2]);
  if Juez then
    Check('H8 control: con el otro nombre en una referencia se lee', R.Contains('REFERENCIA-1211'), Copy(R, 1, 300))
  else
    Check('H8 sin juez aqui: con el otro nombre en una referencia tambien se niega (GUARD-042)', Es(R, Negativa) and
      not R.Contains('REFERENCIA-1211'), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Solo]);
  Check('H9 un fichero de un solo nombre se lee como siempre (con juez o sin el)', R.Contains('SOLO-1211'), Copy(R, 1, 300));
  // el juez es de LEER: quitar ESTE nombre no toca el otro (va a la papelera)
  R := Llama('delphi_delete', ['path', ENL]);
  Check('H10 delphi_delete del enlace: se puede (es solo este nombre) y el de fuera sigue', not Fallo(R) and
    not Existe(ENL) and (Crudo(SEC) = Antes), Copy(R, 1, 300));
  Check('el fichero de fuera sale intacto', Crudo(SEC) = Antes);
end;

initialization
  Apunta('enlace_duro_lectura_1211', 'enlace duro lectura 1.21.1', TEnlaceDuroLectura1211);

end.
