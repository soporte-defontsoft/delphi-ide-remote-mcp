unit Bat.PreviewEntero136;

{ F01 de la auditoria externa de la 1.35 (GPT Astra 6.3): un segundo preview que fallaba a medias (un fichero
  que otro proceso tenia en exclusiva) dejaba el visto bueno del primero con las huellas a medio rehacer, y el
  commit solo comprobaba las que quedaban. Medido en produccion: un delete borro sin FILE_CHANGED un fichero que
  cambio despues del unico preview limpio. Ahora el preview se apaga al entrar, toma las huellas de todo el lote
  antes de mirar y las publica enteras; el commit exige las de cada ruta. (F02, la vista y la huella de lecturas
  distintas, lo cierra el mismo cambio: las huellas antes de mirar y otra vez al acabar; una carrera con el preview
  no se puede fijar en una bateria.)

    P1 lote edit a + delete b; preview limpio; segundo preview con b cogido en exclusiva -> falla; se suelta, otro
       cambia b; commit -> NO entra (CHSET de no previsto) y b sigue, con lo suyo (ROJO contra la 1.35.0: borrado)
    P2 control: preview limpio y commit sin nadie mas -> COMMIT COMPLETE
    P3 control: un stage despues del preview lo invalida -> commit no entra

  De tests\python\test_preview_entero_136.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPreviewEntero136 = class(TPrueba)
  strict private
    procedure LosFicheros(out ASale1: string; out ASale2: string; const Dir: string);
    function Cs(const Kw: array of const): string;
    function Nuevo(const A: string; const B: string): string;
  public
    procedure Mide; override;
  end;

procedure TPreviewEntero136.LosFicheros(out ASale1: string; out ASale2: string; const Dir: string);
begin
  var D := Jaula + '\' + Dir;
  CreaCarpeta(D);
  var A := D + '\a.txt';
  var B := D + '\b.txt';
  EscribeCrudo(A, 'alfa uno'#13#10'alfa dos'#13#10);
  EscribeCrudo(B, 'beta uno'#13#10'beta dos'#13#10);
  ASale1 := A;
  ASale2 := B;
end;

function TPreviewEntero136.Cs(const Kw: array of const): string;
begin
  Result := Llama('delphi_changeset', Kw, 120);
end;

function TPreviewEntero136.Nuevo(const A: string; const B: string): string;
begin
  var T := Cs(['command', 'begin']);
  var Cid: string;
  if T.Contains('CHANGESET ') then
    Cid := (T.Split(['CHANGESET '])[1]).Split([' '])[0]
  else
    Cid := '';
  Cs(['command', 'stage', 'id', Cid, 'ops', Lista([Obj(['kind', 'edit', 'path', A, 'old', 'alfa dos', 'new', 'alfa DOS']),
    Obj(['kind', 'delete', 'path', B])])]);
  Result := Cid;
end;

procedure TPreviewEntero136.Mide;
begin
  Arranca;
  var A: string;
  var B: string;
  LosFicheros(A, B, 'p1');
  var Cid := Nuevo(A, B);
  var P1 := Cs(['command', 'preview', 'id', Cid]);
  // GENERIC_READ, sin compartir nada
  var H := Cogido(B);
  var P2: string;
  try
    P2 := Cs(['command', 'preview', 'id', Cid]);
  finally
    H.Free;
  end;
  Agrega(B, 'GUARDADO EXTERNO'#13#10);
  var St := Cs(['command', 'status', 'id', Cid]);
  var R := Cs(['command', 'commit', 'id', Cid]);
  Check('P1 tras un segundo preview que fallo, el commit NO entra y b sigue con lo suyo (ROJO contra la 1.35.0: lo ' +
      'borraba sin FILE_CHANGED)', P1.Contains('"unresolved":0') and Fallo(P2) and Abre(R, SR_CHANGESET_NOT_PREVIEWED) and
    Existe(B) and Crudo(B).EndsWith('GUARDADO EXTERNO'#13#10),
    Dice([Copy(P1, 1, 200), Copy(P2, 1, 300), Copy(St, 1, 300), Copy(R, 1, 300)]));
  LosFicheros(A, B, 'p2');
  Cid := Nuevo(A, B);
  var P := Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('P2 control: preview limpio y commit sin nadie mas -> COMMIT COMPLETE', P.Contains('"unresolved":0') and
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and not Existe(B) and (Crudo(A) = 'alfa uno'#13#10'alfa DOS'#13#10),
    Dice([Copy(P, 1, 200), Copy(R, 1, 300)]));
  LosFicheros(A, B, 'p3');
  Cid := Nuevo(A, B);
  Cs(['command', 'preview', 'id', Cid]);
  var C := ExtractFileDir(A) + '\c.txt';
  Cs(['command', 'stage', 'id', Cid, 'ops', Lista([Obj(['kind', 'create', 'path', C, 'content', 'nuevo'#13#10])])]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('P3 control: un stage despues del preview lo invalida -> commit no entra', Abre(R, SR_CHANGESET_NOT_PREVIEWED) and
    Existe(B) and not Existe(C), Copy(R, 1, 300));
end;

initialization
  Apunta('preview_entero_136', 'el preview de un changeset aprueba el lote entero o nada (F01 de la auditoria externa ' +
      'de la 1.35)', TPreviewEntero136);

end.
