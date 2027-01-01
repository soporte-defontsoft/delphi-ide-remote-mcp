unit Bat.PurgaEnlaceColgante1182;

{ 2y de la 1.18.2 (medido en produccion el 11-oct): un enlace COLGANTE en la
  papelera no se podia purgar. delphi_delete de un junction lo manda a la
  papelera como enlace (bien); si despues desaparece la carpeta de detras,
  delphi_delete purge=true del enlace contestaba SYS-012 "does not exist" (la
  existencia se preguntaba SIGUIENDO el enlace) y el enlace se quedaba para
  siempre. El juez es el atributo del propio nombre (EsEnlace).

    Y1 purgar el enlace colgante de la papelera: se va (ROJO en produccion: SYS-012)
    Y2 control: purgar un enlace VIVO de la papelera quita el enlace y NO toca lo
       de detras (el fichero del destino sigue)
    Y3 borrar un enlace colgante que NO esta en la papelera: va a ella como
       enlace (SYS-012 "does not exist" y se quedaba: H10 de la revision del
       paisaje de Fable, 26-oct-2026, ROJO contra r1222ch)
    Y4 ...y moverlo: se renombra el enlace (FILE-024, ROJO contra r1222ch)

  De tests\python\test_purga_enlace_colgante_1182.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPurgaEnlaceColgante1182 = class(TPrueba)
  strict private
    function CopiaDe(const R: string): string;
  public
    procedure Mide; override;
  end;

function TPurgaEnlaceColgante1182.CopiaDe(const R: string): string;
begin
  var M := TRegEx.Match(R, 'copy: (\S+)');
  if M.Success then
    Result := RutaReal(M.Groups[1].Value)
  else
    Result := '';
end;

procedure TPurgaEnlaceColgante1182.Mide;
begin
  var Skip: string := '';
  Arranca([], 120);
  for var Nombre in ['d1', 'd2'] do
  begin
    CreaCarpeta(Jaula + '\' + Nombre);
    EscribeDos(Jaula + '\' + Nombre + '\x.txt', 'x');
  end;
  if not (Junction(Jaula + '\J1', Jaula + '\d1') and Junction(Jaula + '\J2', Jaula + '\d2')) then
    Skip := 'no se pudo crear un junction'
  else
  begin
    var C1 := CopiaDe(Llama('delphi_delete', ['path', Jaula + '\J1']));
    var C2 := CopiaDe(Llama('delphi_delete', ['path', Jaula + '\J2']));
    // J1 queda colgante en la papelera
    Borra(Jaula + '\d1');
    var R := Llama('delphi_delete', ['path', C1, 'purge', True]);
    // PURGADO de verdad: not rechazado aceptaba INTERNAL y NO_ANSWER (revisor de baterias, 18-oct-2026)
    Check('Y1 purgar un enlace COLGANTE de la papelera: se va (no SYS-012)', Abre(R, SN_FILE_PURGED_FMT) and (C1 <> '') and
      not EstaElNombre(C1), Dice([Copy(R, 1, 200), C1]));
    R := Llama('delphi_delete', ['path', C2, 'purge', True]);
    Check('Y2 control: purgar un enlace VIVO quita el enlace y NO toca lo de detras', Abre(R, SN_FILE_PURGED_FMT) and
      (C2 <> '') and not EstaElNombre(C2) and Existe(Jaula + '\d2\x.txt'), Dice([Copy(R, 1, 200), C2]));
    // Y3/Y4: colgantes VIVOS (fuera de la papelera), su destino ya borrado
    for var N in ['J3', 'J4'] do
    begin
      CreaCarpeta(Jaula + '\' + 'd' + N);
      Junction(Jaula + '\' + N, Jaula + '\' + 'd' + N);
      Borra(Jaula + '\' + 'd' + N);
    end;
    R := Llama('delphi_delete', ['path', Jaula + '\J3']);
    var C3 := CopiaDe(R);
    Check('Y3 borrar un enlace COLGANTE vivo: a la papelera como enlace (no SYS-012)',
      Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and not EstaElNombre(Jaula + '\J3') and (C3 <> '') and EstaElNombre(C3) and
      not Existe(C3), Dice([Copy(R, 1, 200), C3]));
    R := Llama('delphi_move', ['path', Jaula + '\J4', 'dest', Jaula + '\J4b']);
    Check('Y4 ...y moverlo: se renombra el enlace (no FILE-024)', Abre(R, SK_MOVE_MOVIDO_FMT) and
      not EstaElNombre(Jaula + '\J4') and EstaElNombre(Jaula + '\J4b') and not Existe(Jaula + '\dJ4'), Copy(R, 1, 200));
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('purga_enlace_colgante_1182', 'purga de un enlace colgante 1182 (2y)', TPurgaEnlaceColgante1182);

end.
