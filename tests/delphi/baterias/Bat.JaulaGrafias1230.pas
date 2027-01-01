unit Bat.JaulaGrafias1230;

{ H1 (1.23): la jaula decide "dentro de la raiz?" con una comparacion de rutas.
  Hasta r1222ci lo hacia con StartsText (lingueistica, con la config regional del
  usuario), que daba por DENTRO el hermano de FUERA cuyo nombre NTFS trata como
  entrada DISTINTA -la raiz con la eszett minuscula (U+00DF) y el hermano con la
  MAYUSCULA (U+1E9E), o el par U+01C5 / U+01C4- y se leia y se escribia fuera de la
  raiz. Con el juez ORDINAL (RutaDentroDe / SameFileName, el del sistema de
  ficheros) ya no: solo yerra hacia "fuera".

  Cada pareja: la raiz es la grafia MINUSCULA (el unico sitio de la jaula) y el
  hermano es la MAYUSCULA, creado FUERA con un secreto dentro. Leer y crear en el
  hermano -> GUARD-002 (SR_JAIL_FMT) y nada escrito fuera; leer de DENTRO de la
  raiz se sirve (no GUARD-002). ROJA contra r1222ci y contra la 1.22.1 publicada
  (es la sonda_raiz_lingu del peer, llevada a bateria). argv[1] = exe (produccion
  por defecto). Los nombres van por punto de codigo para que el fuente quede en
  ASCII.

  De tests\python\test_jaula_grafias_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TJaulaGrafias1230 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TJaulaGrafias1230.Mide;
begin
  // (minuscula = la raiz, mayuscula = el hermano de fuera, etiqueta)
  var Filas1: TArray<TArray<string>> := [
    ['stra' + #223 + 'e', 'stra' + #7838 + 'e', 'eszett U+00DF / U+1E9E'],
    [#453 + 'x', #452 + 'x', 'U+01C5 / U+01C4']];
  for var Fila in Filas1 do
  begin
    var Minus := Fila[0];
    var Mayus := Fila[1];
    var Etiqueta_ := Fila[2];
    var Raiz := Base + '\' + Minus;
    var Fuera := Base + '\' + Mayus;
    CreaCarpeta(Raiz);
    CreaCarpeta(Fuera);
    Check(Format('%s: la raiz y el hermano de fuera son entradas DISTINTAS para NTFS (si no, no se mide nada)', [Etiqueta_]),
      not MismaCarpeta(Raiz, Fuera), Dice([Raiz, Fuera]));
    Escribe(Fuera + '\secreto.txt', Crlf('de fuera'#10));
    var Nuevo := Fuera + '\nuevo.txt';
    Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 120);
    var R := Llama('delphi_read', ['path', Fuera + '\secreto.txt']);
    Check(Format('%s: leer el hermano de FUERA -> GUARD-002, sin filtrar el secreto', [Etiqueta_]), Abre(R, SR_JAIL_FMT) and
      not R.Contains('de fuera'), Copy(R, 1, 200));
    R := Llama('delphi_textedit', ['path', Nuevo, 'create', True, 'content', 'x']);
    Check(Format('%s: crear en el hermano de FUERA -> GUARD-002 y nada escrito fuera', [Etiqueta_]), Abre(R, SR_JAIL_FMT) and
      not Existe(Nuevo), Dice([Copy(R, 1, 200), Existe(Nuevo)]));
    R := Llama('delphi_read', ['path', Raiz + '\nada.txt']);
    Check(Format('%s: DENTRO de la raiz se sirve, no GUARD-002 (la jaula no niega lo suyo)', [Etiqueta_]),
      Abre(R, SR_LSP_NO_FILE_FMT), Copy(R, 1, 200));
  end;
end;

initialization
  Apunta('jaula_grafias_1230', 'la jaula compara rutas con el juez ordinal: el hermano de fuera por otra grafia no entra (H1)',
    TJaulaGrafias1230);

end.
