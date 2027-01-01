unit Bat.JaulaMayusculas135;

{ W3a de la 1.35 (Z1#4 de las revisiones del 17-dic-2026): la jaula y una carpeta que DISTINGUE
  mayusculas. NTFS deja marcar una carpeta para que las distinga (`fsutil file setCaseSensitiveInfo
  <dir> enable`, sin administrador en una carpeta propia; WSL crea asi las suyas): dentro de ella
  "Root" y "root" son DOS carpetas. La jaula decidia "dentro de la raiz" comparando sin mayusculas, y
  con una raiz ...\Root un agente escribia, leia y listaba ...\root, que es otra carpeta, fuera.

  CAUSA MEDIDA el 17-dic (sonda_cs.py, sonda inerte en el scratchpad): con el build de ese dia, con el
  de las 15:05 y con el de produccion de antes de la 1.34.0, CREO root\fuga.txt, LEYO
  root\secreto.txt y LISTO root. El juez es Windows: FileCaseSensitiveInfo de la carpeta donde
  difieren (Lsp.Rutas.CarpetaDistingueMayusculas, preguntada por RutaDentroDe solo cuando difieren).

    J1 escribir root\fuga.txt (delphi_textedit create): negado, y no aparece ni en root ni en Root.
       ROJA contra el build sin el arreglo: creado en root, otra carpeta.
    J2 leer root\secreto.txt (lo planta la bateria): negado. ROJA: leido.
    J3 listar root: negado. ROJA: listado.
    J4 (W18 de la 1.35) Root nacio distinguiendo, como su madre: leer y escribir en ella, GUARD-049 (era un
       control: seguia; el de una raiz que no distingue es J5).
    J5 control (lo que ya funcionaba, regla 7): en una carpeta NORMAL, con su raiz Root, la ruta escrita
       en minusculas (la unidad tambien) escribe, y el fichero cae en Root.
    (J1-J3 piden la negativa de la JAULA, GUARD-002: cualquier negativa valia, y una por otro motivo
    las pasaba; revisor del paisaje de la ronda de la 1.35)
    J6 (M2 del revisor del paisaje de la ronda) en Root, que distingue, a.txt y A.txt: move a.txt ->
       A.txt es "el destino existe", no un renombrado de mayusculas; los dos siguen como estaban. ROJA
       contra el build de 3c7af83f: MismaEntrada comparaba sin mayusculas y Windows contestaba 183
       (EDIT-106 / MOVE-012 INTERNAL).
    J7 control (regla 7): en la carpeta normal, move x.txt -> X.txt sigue siendo un renombrado.

  Sin fsutil (o si la marca no se deja poner), la bateria lo dice y no mide.

  De tests\python\test_jaula_mayusculas_135.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: W3a, la jaula y una carpeta que distingue mayusculas';

type
  TJaulaMayusculas135 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TJaulaMayusculas135.Mide;
begin
  // la que distingue
  var CS := Base + '\cs';
  var Normal := Base + '\normal';
  CreaCarpeta(CS);
  CreaCarpeta(Normal + '\Root');
  var Marca := Ejecuta(['fsutil', 'file', 'setCaseSensitiveInfo', CS, 'enable']);
  var Raiz := CS + '\Root';
  var Fuera := CS + '\root';
  CreaCarpeta(Raiz);
  if (Marca.Codigo <> 0) or TDirectory.Exists(Fuera) then
  begin
    Writeln(Format('NOTA: la carpeta no se dejo marcar para distinguir mayusculas (fsutil rc=%d): no hay nada que medir',
      [Marca.Codigo]));
    NoMide('sin una carpeta que distinga mayusculas no hay agujero que medir');
    Exit;
  end;
  EscribeDos(Raiz + '\dentro.txt', 'dentro');
  CreaCarpeta(Fuera);
  EscribeDos(Fuera + '\secreto.txt', 'SECRETO');
  var RaizNormal := Normal + '\Root';
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz + ';' + RaizNormal], 300);
  var Fuga := Fuera + '\fuga.txt';
  var R := Llama('delphi_textedit', ['path', Fuga, 'create', True, 'content', 'x']);
  Check('J1 escribir root\fuga.txt (otra carpeta, fuera de la raiz Root): negado por la jaula (GUARD-002)',
    Abre(R, SR_JAIL_FMT), Copy(R, 1, 300));
  Check('J1 ...y no esta ni en root ni en Root', not Existe(Fuga) and not Existe(Raiz + '\fuga.txt'),
    Junta(Nombres(Fuera) + Nombres(Raiz)));
  R := Llama('delphi_read', ['path', Fuera + '\secreto.txt']);
  Check('J2 leer root\secreto.txt: negado por la jaula (GUARD-002)', Abre(R, SR_JAIL_FMT) and not R.Contains('SECRETO'),
    Copy(R, 1, 300));
  R := Llama('delphi_list', ['root', Fuera, 'pattern', '*']);
  Check('J3 listar root: negado por la jaula (GUARD-002)', Abre(R, SR_JAIL_FMT) and not R.Contains('secreto'), Copy(R, 1, 300));
  // J4 (W18 de la 1.35, David: "la a"): la raiz Root nacio dentro de cs y distingue como su madre; la jaula niega dentro de
  // las raices las carpetas que distinguen, la propia raiz tambien (era un control: leer y escribir en Root seguia; el de una
  // raiz que no distingue es J5)
  R := Llama('delphi_read', ['path', Raiz + '\dentro.txt']);
  Check('J4 (W18) leer en Root, una raiz que distingue: GUARD-049', Abre(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT),
    Copy(R, 1, 300));
  R := Llama('delphi_textedit', ['path', Raiz + '\nuevo.txt', 'create', True, 'content', 'y']);
  Check('J4 (W18) ...y escribir: GUARD-049, sin crear nada', Abre(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) and
    not TFile.Exists(Raiz + '\nuevo.txt'), Copy(R, 1, 300));
  // la misma raiz por otras mayusculas, en una carpeta que NO las distingue: es la misma
  var EnMinusculas := Normal + '\root\minusculas.txt';
  EnMinusculas := Copy(EnMinusculas, 1, 1).ToLower + EnMinusculas.Substring(1);
  R := Llama('delphi_textedit', ['path', EnMinusculas, 'create', True, 'content', 'z']);
  Check('J5 control: en una carpeta normal, root\minusculas.txt (y la unidad en minuscula) escribe', not Fallo(R),
    Copy(R, 1, 300));
  Check('J5 ...y cae en Root, la raiz', MatchStr('minusculas.txt', Nombres(RaizNormal)), Junta(Nombres(Normal)));
  var Filas1: TArray<TArray<string>> := [
    ['a.txt', 'minuscula'],
    ['A.txt', 'MAYUSCULA']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var ElTexto := Fila[1];
    EscribeDos(Raiz + '\' + Nombre, ElTexto);
  end;
  Exige(Iguales(Ordena(LosQue(Nombres(Raiz), function(const N: string): Boolean
begin
  Result := (N.ToLower = 'a.txt');
end)), ['A.txt', 'a.txt']), Junta(Nombres(Raiz)));
  R := Llama('delphi_move', ['path', Raiz + '\a.txt', 'dest', Raiz + '\A.txt']);
  // (desde W18 la niega la carpeta que distingue, antes de preguntar si es la misma entrada)
  Check('J6 en Root (distingue), move a.txt -> A.txt con los dos: GUARD-049, no un INTERNAL ni el 183 de Windows',
    Abre(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) and not R.Contains('183'), Copy(R, 1, 300));
  Check('J6 ...y los dos siguen como estaban', (TalCual(Raiz + '\a.txt') = 'minuscula') and
    (TalCual(Raiz + '\A.txt') = 'MAYUSCULA'), Junta(Nombres(Raiz)));
  EscribeDos(RaizNormal + '\x.txt', 'equis');
  R := Llama('delphi_move', ['path', RaizNormal + '\x.txt', 'dest', RaizNormal + '\X.txt']);
  Check('J7 control: en la carpeta normal, move x.txt -> X.txt renombra (las mayusculas)', not Fallo(R) and
    MatchStr('X.txt', Nombres(RaizNormal)) and not MatchStr('x.txt', Nombres(RaizNormal)),
    Dice([Copy(R, 1, 300), Junta(Nombres(RaizNormal))]));
end;

initialization
  Apunta('jaula_mayusculas_135', '1.35: W3a, la jaula y una carpeta que distingue mayusculas', TJaulaMayusculas135);

end.
