unit Bat.BorrarLote1231;

{ V67 de la 1.23.1: un borrado con comodin se recupera de UNA llamada.

  delphi_delete con un comodin (Form1.*) decia, por cada copia, "To recover it:
  delphi_move with path=that copy"; para un lote eran N llamadas. Sugerencia del
  dirigido de Qwen3.8 Flash Next en Hermes (26-oct). Ahora, si el patron de su
  cajon de la papelera (la mascara + "-*", que delphi_move devuelve a su nombre)
  recoge EXACTAMENTE las copias del lote - lo pregunta EL lector de los comodines,
  el mismo del move -, la respuesta lo da (FILE-052); si recogeria otras copias
  del dia, no lo ofrece.

    L1 tres ficheros con UMain.*: FILE-052 con un path de la papelera UMain.*-*
    L2 ...ese move los devuelve los tres con su nombre
    L3 con una copia ANTERIOR del dia que casa con la mascara: sin FILE-052
    C1 control: un borrado de UN fichero, sin FILE-052 (su "To recover it" basta)

  De tests\python\test_borrar_lote_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBorrarLote1231 = class(TPrueba)
  strict private
    DIR: string;
    Nombres_: TArray<string>;
    procedure Planta;
    function PatronDe(const R: string): TArray<string>;
  public
    procedure Mide; override;
  end;

procedure TBorrarLote1231.Planta;
begin
  for var N in Nombres_ do
    Escribe(DIR + '\' + N, Crlf(Format('contenido de %s'#10, [N])));
end;

function TBorrarLote1231.PatronDe(const R: string): TArray<string>;
begin
  // la llamada que da FILE-052, tal cual (con sus unidades virtuales: el servidor las entiende de vuelta)
  var M := TRegEx.Match(R, 'path=(\S+) dest=(\S+) \(');
  if M.Success then
    Result := [M.Groups[1].Value, M.Groups[2].Value]
  else
    Result := ['', ''];
end;

procedure TBorrarLote1231.Mide;
begin
  DIR := Jaula + '\app';
  CreaCarpeta(DIR);
  Arranca([], 120);
  Nombres_ := ['UMain.pas', 'UMain.dfm', 'UMain.txt'];
  Planta;
  var R := Llama('delphi_delete', ['path', DIR + '\UMain.*']);
  var Pat: string;
  var Dest: string;
  if Es(R, SN_FILE_RECUPERA_LOTE_FMT) then
  begin
    Pat := PatronDe(R)[0];
    Dest := PatronDe(R)[1];
  end;
  Check('L1 tres con UMain.*: FILE-052 con un path de la papelera que acaba en UMain.*-* (ROJO contra 1.23.x)',
    not Fallo(R) and Pat.EndsWith('UMain.*-*') and Pat.Contains(PAPELERA), Cola(R, 700));
  var M: string;
  if Pat <> '' then
    M := Llama('delphi_move', ['path', Pat, 'dest', Dest])
  else
    M := '';
  var Vuelven := Todos(Nombres_, function(const N: string): Boolean
begin
  Result := TFile.Exists(DIR + '\' + N);
end);
  Check('L2 ...ese move los devuelve los tres con su nombre', (Pat <> '') and Vuelven and not Fallo(M),
    Dice([Copy(M, 1, 400), Junta(Nombres(DIR))]));
  // una copia ANTERIOR del dia que casa con la mascara: el patron recogeria de mas
  if not Vuelven then
    Planta;
  Llama('delphi_delete', ['path', DIR + '\UMain.txt']);
  Escribe(DIR + '\UMain.txt', Crlf('otra vez'#10));
  R := Llama('delphi_delete', ['path', DIR + '\UMain.*']);
  Check('L3 con una copia anterior del dia que casa con la mascara: sin FILE-052 (recogeria de mas)', not Fallo(R) and
    not Es(R, SN_FILE_RECUPERA_LOTE_FMT) and (Veces(Etiqueta(SK_FILE_BORRADO_PAPELERA_FMT), R) = 3), Cola(R, 600));
  Escribe(DIR + '\Suelto.pas', Crlf('x'#10));
  R := Llama('delphi_delete', ['path', DIR + '\Suelto.pas']);
  Check('C1 control: UN fichero, sin FILE-052 (su "To recover it" basta)', not Fallo(R) and
    not Es(R, SN_FILE_RECUPERA_LOTE_FMT) and Es(R, SK_FILE_BORRADO_PAPELERA_FMT), Copy(R, 1, 400));
end;

initialization
  Apunta('borrar_lote_1231', 'delphi_delete: un lote se recupera de una llamada 1.23.1 (V67)', TBorrarLote1231);

end.
