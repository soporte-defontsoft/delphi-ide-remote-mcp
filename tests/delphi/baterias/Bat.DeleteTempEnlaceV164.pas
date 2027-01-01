unit Bat.DeleteTempEnlaceV164;

{ V164 (1.23.1): delphi_delete in a server temporary is judged by the REAL
  path, not the text (the inverse of V112).

  A delete under __delphi-temp is a PERMANENT delete (nothing is restored from a
  temporary). EnTemporal used LongCanonical, which does not resolve junctions, so
  a __delphi-temp that is a junction to <root>\src (or a junction inside an old
  __delphi-temp) made delphi_delete <root>\__delphi-temp\Main.pas wipe
  src\Main.pas for good, with no trash copy. Now the temp branch judges the real
  path: if it is not really inside a temporary (a link to a live file), it is
  refused (FILE-053) - the live file is deleted, recoverably, by its own path.

    T1 a junction __delphi-temp -> src, delete a file through it: refused
       FILE-053, src\Main.pas STILL THERE (RED against 06f59ce: wiped, no copy)
    T2 (control) a real __delphi-temp file is still permanently deleted (FILE-012)

  De tests\python\test_delete_temp_enlace_v164.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Papelera, Lsp.Texts;

type
  TDeleteTempEnlaceV164 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TDeleteTempEnlaceV164.Mide;
begin
  var SRC := Jaula + '\src';
  CreaCarpeta(SRC);
  EscribeDos(SRC + '\Main.pas', 'unit Main;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  var LNK := Jaula + '\' + TEMPORALES;
  // __delphi-temp -> src (una union a algo vivo)
  Exige(Junction(LNK, SRC), 'el junction');
  Arranca([], 300);
  try
    // T1: un fichero vivo a traves de una union __delphi-temp -> src
    var R := Llama('delphi_delete', ['path', LNK + '\Main.pas']);
    var Sigue := TFile.Exists(SRC + '\Main.pas');
    var LasCopias := Copias(Jaula, 'Main.pas', CAJON_BORRADOS, True);
    Check('T1 borrar un fichero vivo por una union __delphi-temp se niega (FILE-053) y src\Main.pas sigue; nada se ' +
        'pierde sin copia', Rechazado(R) and Es(R, SR_FILE_DELETE_TEMP_ENLACE_FMT) and Sigue and (LasCopias = nil),
      Dice([Copy(R, 1, 160), Format('sigue=%s', [BoolToStr(Sigue, True)]), Junta(LasCopias)]));
    // T2 control: un temporal de VERDAD se borra para siempre (sin union)
    var Tmp := Jaula + '\proj\' + TEMPORALES + '\cap';
    CreaCarpeta(Tmp);
    EscribeCrudo(Tmp + '\x.png', #$0089'PNG'#13#10#26#10 + StringOfChar('0', 32));
    var R2 := Llama('delphi_delete', ['path', Tmp + '\x.png']);
    Check('T2 control: un fichero de un temporal REAL se borra de verdad (FILE-012), sin papelera',
      Abre(R2, SN_FILE_DELETE_TEMP_FMT) and not TFile.Exists(Tmp + '\x.png'), Copy(R2, 1, 160));
  finally
    Cierra(Srv);
    if TDirectory.Exists(LNK) then
    begin
      // quita el ENLACE, no src
      Borra(LNK);
    end;
  end;
end;

initialization
  Apunta('delete_temp_enlace_v164', 'V164 delete temp jail battery', TDeleteTempEnlaceV164);

end.
