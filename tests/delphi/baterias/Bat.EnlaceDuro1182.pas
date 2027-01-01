unit Bat.EnlaceDuro1182;

{ Battery 1.18.2, point 2: a hard link never lets an operation write outside
  the workspace.

  Measured 2026-10-11 live, in production: a folder holding a hard link to a
  file OUTSIDE the roots, sent to the trash and purged, left that file outside
  without its read-only and hidden attributes. The deleter cleared the
  attributes of every file before deleting it, and the attributes of a hard
  link ARE those of the file - the same file, with its other name outside.
  The content was never touched, and a lone read-only hard link was already
  refused (SYS-029); a FOLDER took it along.

    H1 purge a folder holding a hard link to a READ-ONLY + HIDDEN file
       outside: the folder goes from the trash, and the file outside keeps
       its attributes and its bytes
    H2 control: a lone read-only hard link is refused by delphi_delete
       (SYS-029) and nothing changes
    H3 control: a lone hidden hard link, trashed and purged: the file outside
       keeps its attributes (green before: that path never cleared them)

  De tests\python\test_enlace_duro_1182.py. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, Lsp.Papelera, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEnlaceDuro1182 = class(TPrueba)
  strict private
    Fuera: string;
    Oculto: Integer;
    RO: Integer;
    Victimas: TArray<string>;
    procedure Suelta;
    procedure Casos;
    function Victima(const Nombre: string; Atributos: Integer): string;
    function Atributos(const P: string): Integer;
    function Intacta(const P: string; Atrib: Integer): Boolean;
    function EnPapelera(const Patron: string): TArray<string>;
    function Corto(const T: string): string;
  public
    procedure Mide; override;
  end;

procedure TEnlaceDuro1182.Suelta;
begin
  // la victima de solo lectura no se deja borrar: se le quitan los atributos (es nuestra, de la bateria) y despues se va la
  // carpeta entera
  for var V in Victimas do
  begin
    if Existe(V) then
      SetFileAttributes(PChar(V), 128);
  end;
end;

function TEnlaceDuro1182.Victima(const Nombre: string; Atributos: Integer): string;
begin
  var P := Fuera + '\' + Nombre;
  EscribeCrudo(P, 'victima ' + AUtf8(Nombre));
  SetFileAttributes(PChar(P), Atributos);
  Victimas := Victimas + [P];
  Result := P;
end;

function TEnlaceDuro1182.Atributos(const P: string): Integer;
begin
  Result := Integer(GetFileAttributes(PChar(P))) and (RO or Oculto);
end;

function TEnlaceDuro1182.Intacta(const P: string; Atrib: Integer): Boolean;
var
  BytesOk: Boolean;
begin
  BytesOk := (Crudo(P) = 'victima ' + AUtf8(ExtractFileName(P)));
  Result := BytesOk and (Atributos(P) = Atrib);
end;

function TEnlaceDuro1182.EnPapelera(const Patron: string): TArray<string>;
begin
  // la copia, sin su marca de dueno (<copia>.by, la deja la papelera al lado)
  Result := LosQue(Copias(Jaula, Patron, CAJON_BORRADOS), function(const P: string): Boolean
    begin
      Result := not P.EndsWith('.by');
    end);
end;

function TEnlaceDuro1182.Corto(const T: string): string;
begin
  Result := Copy(string.Join(' ', Palabras(T)), 1, 220);
end;

procedure TEnlaceDuro1182.Mide;
begin
  RO := 1;
  Oculto := 2;
  // la unica raiz
  // fuera de todo: la victima
  Fuera := Base + '\fuera';
  for var D in [Jaula, Fuera] do
    CreaCarpeta(D);
  Victimas := nil;
  // atexit es LIFO: suelta antes de borrar
  Arranca([], 300);
  try
    Casos;
  finally
    Suelta;
  end;
end;

procedure TEnlaceDuro1182.Casos;
begin
  // H1: una CARPETA con un enlace duro a un fichero de fuera, +R y oculto
  var V1 := Victima('v1.txt', RO or Oculto);
  var C1 := Jaula + '\carpeta1';
  CreaCarpeta(C1);
  EnlaceDuro(C1 + '\enlace.txt', V1);
  EscribeCrudo(C1 + '\normal.txt', 'normal');
  Check('H1 fixture: el enlace duro comparte los atributos de la victima', Atributos(C1 + '\enlace.txt') = RO or Oculto,
    IntToStr(Atributos(C1 + '\enlace.txt')));
  var R := Llama('delphi_delete', ['path', C1]);
  var Copia := EnPapelera('carpeta1');
  Check('H1 la carpeta va a la papelera', (Length(Copia) = 1) and not Existe(C1), Corto(R));
  if Copia <> nil then
  begin
    R := Llama('delphi_delete', ['path', Copia[0], 'purge', True]);
    Check('H1 la purga de la carpeta no cambia los atributos del fichero de FUERA (+R y oculto)', Intacta(V1, RO or Oculto),
      Format('atributos=%s %s', [IntToStr(Atributos(V1)), Corto(R)]));
    Check('H1b ...y la carpeta se va de la papelera', not Existe(Copia[0]), Corto(R));
  end;
  // H2: un enlace duro +R suelto: SYS-029, nada cambia
  var V2 := Victima('v2.txt', RO);
  var E2 := Jaula + '\enlace2.txt';
  EnlaceDuro(E2, V2);
  R := Llama('delphi_delete', ['path', E2]);
  Check('H2 control: un enlace duro +R suelto se niega (SYS-029) y nada cambia', Es(R, SR_SOLO_LECTURA_ATRIBUTO_FMT), Corto(R));
  Check('H2b ...y la victima sigue intacta', Intacta(V2, RO) and Existe(E2), IntToStr(Atributos(V2)));
  // H3: un enlace duro oculto suelto, a la papelera y purgado
  var V3 := Victima('v3.txt', Oculto);
  var E3 := Jaula + '\enlace3.txt';
  EnlaceDuro(E3, V3);
  Llama('delphi_delete', ['path', E3]);
  Copia := EnPapelera('enlace3.txt');
  if Copia <> nil then
    R := Llama('delphi_delete', ['path', Copia[0], 'purge', True]);
  Check('H3 control: un enlace duro oculto suelto purgado deja la victima intacta', (Length(Copia) = 1) and
    Intacta(V3, Oculto) and not Existe(Copia[0]), Format('copia=%s atributos=%s', [Junta(Copia), IntToStr(Atributos(V3))]));
end;

initialization
  Apunta('enlace_duro_1182', 'hard links: no operation writes outside the workspace through one (1.18.2)', TEnlaceDuro1182);

end.
