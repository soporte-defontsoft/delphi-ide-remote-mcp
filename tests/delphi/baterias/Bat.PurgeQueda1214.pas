unit Bat.PurgeQueda1214;

{ FILE-011 dice lo que queda cuando una purga no termina (1.21.4). En el NAS (19-oct-2026)
  "not empty" no decia que dentro quedaba una entrada que Windows listaba pero no dejaba
  abrir (un borrado pendiente, retenido por el handle de un motor). Aqui, en NTFS: un
  fichero de la copia abierto por otro proceso no se deja borrar (sharing violation) y la
  purga lo nombra.

    Q1  delete de una carpeta con un fichero: a la papelera, con su copia nombrada
    Q2  purge de la copia con el fichero ABIERTO por esta bateria: FILE-011 y
        "Left inside: f.txt"
    Q3  cerrado el fichero, purge: OK y la copia desaparece

  Q2 es ROJA contra 1.21.3 (sin "Left inside").

  De tests\python\test_purge_queda_1214.py. }

interface

implementation

uses
  System.SysUtils, System.Classes, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPurgeQueda1214 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TPurgeQueda1214.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  var Dir := Base + '\datos';
  CreaCarpeta(Dir);
  EscribeDos(Dir + '\f.txt', 'x'#10);
  var R := Llama('delphi_delete', ['path', Dir]);
  var M := TRegEx.Match(R, 'copy: (\S+)');
  Check('Q1 delete de la carpeta: a la papelera, con su copia nombrada', Es(R, SK_FILE_BORRADO_PAPELERA_FMT) and M.Success,
    Copy(R, 1, 300));
  var Copia: string;
  if M.Success then
    Copia := RutaReal(M.Groups[1].Value)
  else
    Copia := '';
  var Abierto := TFileStream.Create(Copia + '\f.txt', fmOpenRead or fmShareDenyNone);
  try
    R := Llama('delphi_delete', ['path', Copia, 'purge', True]);
    Check('Q2 purge con f.txt abierto por otro proceso: FILE-011 y "Left inside: f.txt"', Rechazado(R) and
      Es(R, SR_FILE_PURGE_FAILED_FMT) and R.Contains('Left inside') and R.Contains('f.txt'), Copy(R, 1, 400));
  finally
    Abierto.Free;
  end;
  R := Llama('delphi_delete', ['path', Copia, 'purge', True]);
  Check('Q3 cerrado el fichero, la purga termina y la copia desaparece', not Fallo(R) and not Existe(Copia), Copy(R, 1, 200));
end;

initialization
  Apunta('purge_queda_1214', 'purge queda 1214', TPurgeQueda1214);

end.
