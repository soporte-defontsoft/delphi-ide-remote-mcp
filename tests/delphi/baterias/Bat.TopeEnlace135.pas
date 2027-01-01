unit Bat.TopeEnlace135;

{ Z6#7 de las revisiones de la 1.35 (W3f): el tope de 8 MB de delphi_search lo saltaba un enlace
  simbolico de FICHERO. El tope se media con TFile.GetSize, que da el tamano del propio enlace (0), y
  la lectura sigue el enlace: un .pas de 15 MB nombrado directamente se salta (SEARCH-006), y por
  sub\enlace.pas se leia ENTERO (medido el 17-dic con sonda_z6_7.py: acierto en la linea 400.001).
  Ahora el tope mide lo que se LEE (Lsp.ShaCache.HuellaDeFichero con ehDetras, EL lector del tamano:
  lo de detras del enlace); el presupuesto de los forms que van al renderizador tenia la misma forma y
  usa lo mismo.

    T1 control: el .pas de ~15 MB en la carpeta se salta y se dice (SEARCH-006), como siempre.
    T2 el enlace a el, en una subcarpeta: tambien se salta y se dice; la aguja NO sale.
       ROJA contra el build sin el arreglo: la aguja sale por sub\enlace.pas (leido entero).
    T3 control: un enlace a un fichero pequeno se lee como siempre (su aguja sale).

  Un enlace simbolico de fichero pide el modo desarrollador o el privilegio: sin el, la bateria lo dice
  y no mide.

  De tests\python\test_tope_enlace_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: W3f, el tope de delphi_search y un enlace de fichero';

type
  TTopeEnlace135 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TTopeEnlace135.Mide;
begin
  var SUB := Jaula + '\sub';
  CreaCarpeta(SUB);
  var Grande := Jaula + '\grande.pas';
  var Relleno := '';
  for var I := 0 to 399999 do
    Relleno := Relleno + Format('// relleno %.8d ...................'#10, [I]);
  EscribeCrudo(Grande, Relleno + '// AGUJA_GRANDE'#10);
  var Pequeno := Jaula + '\pequeno.txt';
  EscribeDos(Pequeno, '// AGUJA_PEQUENA'#10);
  try
    Exige(Symlink(SUB + '\enlace.pas', Grande), 'el enlace simbolico');
    Exige(Symlink(SUB + '\enlace_pequeno.pas', Pequeno), 'el enlace simbolico');
  except
    on E: Exception do
    begin
      Writeln(Format('NOTA: esta cuenta no puede crear enlaces simbolicos de fichero (%s): no se mide', [E.Message]));
      NoMide('sin enlaces simbolicos de fichero no hay tope que saltar');
    end;
  end;
  Exige(Length(Crudo(Grande)) > (8 * 1024) * 1024, IntToStr(Length(Crudo(Grande))));
  Arranca([], 300);
  var R := Llama('delphi_search', ['root', Jaula, 'query', 'AGUJA_GRANDE'], 300);
  var J := TJson.De(R);
  var Nota := J['bigFilesNote'];
  Check('T1 control: el .pas de ~15 MB se salta y se dice (SEARCH-006)', Es(Nota.Txt, SN_SEARCH_GRANDES_FMT) and
    Nota.Trae('grande.pas'), Copy(R, 1, 400));
  Check('T2 el enlace a el tambien se salta y se dice: la aguja NO sale (antes, leido entero)', (J['total'].Num = 0) and
    Nota.Trae('enlace.pas'), Copy(R, 1, 400));
  R := Llama('delphi_search', ['root', Jaula, 'query', 'AGUJA_PEQUENA'], 300);
  J := TJson.De(R);
  Check('T3 control: un enlace a un fichero pequeno se lee como siempre (su aguja sale)', (J['total'].Num = 1) and
    R.Contains('enlace_pequeno.pas'), Copy(R, 1, 400));
end;

initialization
  Apunta('tope_enlace_135', '1.35: W3f, el tope de delphi_search y un enlace de fichero', TTopeEnlace135);

end.
