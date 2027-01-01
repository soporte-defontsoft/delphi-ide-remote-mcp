unit Bat.PurgaBordes1184;

{ 2g de la 1.18.x (1.18.4): los bordes de la purga que no tenian bateria
  (revisor propio del punto 2 de la 1.18.1; 4.8 los evaluo el 13-oct: no son un
  escape). GUARDAS: verdes ya en la 1.18.3; vigilan que siga asi.

    G1 un repo cuyo .git es un FICHERO (gitdir: hacia FUERA de las raices), a
       la papelera y purgado: se va entero, y lo de detras del gitdir sale
       intacto (un fichero .git se borra como fichero; no se sigue)
    G2 un repo dentro de una __delphi-temp: delphi_delete lo borra DE VERDAD
       (de una temporal no se restaura nada), sin restos
    G3 ...pero con un enlace en su .git hacia fuera de las raices, se niega
       (el juicio de los enlaces de los metadatos se queda al borrar, David
       11-oct) y la victima sale intacta
    G4 (ronda 2 de Hermes de la 1.31.1) la papelera de una carpeta borrada entera
       viaja dentro de su copia; purgar la ultima copia de dentro recoge tambien la
       copia de la carpeta, ya vacia, y su marca de dueno (.by): no queda papelera.
       La recogida se paraba en la papelera de dentro (ROJO contra 9f659ad4)

  De tests\python\test_purga_bordes_1184.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPurgaBordes1184 = class(TPrueba)
  strict private
    function Foto(const D: string): string;
  public
    procedure Mide; override;
  end;

function TPurgaBordes1184.Foto(const D: string): string;
begin
  Result := '';
  for var F in Debajo(D) do
    Result := Result + F.Substring(Length(D)) + #0 + Crudo(F) + #0;
end;

procedure TPurgaBordes1184.Mide;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  // lo de detras del gitdir, FUERA de las raices
  var Gitdir := Fuera + '\realgit';
  CreaCarpeta(Gitdir);
  EscribeDos(Gitdir + '\HEAD', 'ref: refs/heads/main'#10);
  var Victima := Fuera + '\victima';
  CreaCarpeta(Victima);
  EscribeDos(Victima + '\secreto.txt', 'no se toca');
  var Antes := Foto(Fuera);
  Arranca;
  var R := Jaula + '\R';
  CreaCarpeta(R);
  EscribeDos(R + '\.git', Format('gitdir: %s'#10, [Gitdir]));
  EscribeDos(R + '\a.txt', 'a');
  var RLeido := Llama('delphi_delete', ['path', R]);
  var Copia := Cada(LosQue(Lineas(RLeido), function(const Ln: string): Boolean
begin
  Result := Ln.Contains('copy:');
end), function(Ln: string): string
begin
  Result := (EnDos(Ln, 'copy:')[1]).Trim;
end);
  var Ok := False;
  if Copia <> nil then
  begin
    var R2 := Llama('delphi_delete', ['path', Copia[0], 'purge', True]);
    Ok := not Existe(RutaReal(Copia[0]));
    RLeido := RLeido + ' || ' + R2;
  end;
  Check('G1 un .git FICHERO con gitdir: hacia fuera: el repo se purga entero y lo de fuera sale intacto', Ok and
    (Foto(Fuera) = Antes), Copy(RLeido, 1, 500));
  var T := Jaula + '\' + TEMPORALES + '\agente\repo';
  CreaCarpeta(ExtractFileDir(T));
  Haz(['git', 'init', '-q', T]);
  EscribeDos(T + '\b.txt', 'b');
  RLeido := Llama('delphi_delete', ['path', T]);
  Check('G2 un repo dentro de una __delphi-temp se borra de verdad, sin restos', not Existe(T) and
    not RLeido.Contains(PAPELERA), Copy(RLeido, 1, 300));
  var T3 := Jaula + '\' + TEMPORALES + '\agente\repo3';
  Haz(['git', 'init', '-q', T3]);
  Haz(['cmd', '/c', 'mklink', '/J', T3 + '\.git\enlace', Victima]);
  RLeido := Llama('delphi_delete', ['path', T3]);
  Check('G3 ...con un enlace en su .git hacia fuera: negado (GUARD-033) y la victima intacta',
    Es(RLeido, SR_GUARD_GIT_METADATA_FMT) and TDirectory.Exists(T3) and (Foto(Fuera) = Antes),
    Dice([Copy(RLeido, 1, 300), (Foto(Fuera) = Antes)]));
  var D_2 := Jaula + '\D';
  CreaCarpeta(D_2);
  EscribeDos(D_2 + '\x.txt', 'x');
  Llama('delphi_delete', ['path', D_2 + '\x.txt']);
  Llama('delphi_delete', ['path', D_2]);
  var PAP := Jaula + '\' + PAPELERA;
  var Dentro := LosQue(Debajo(PAP), function(const Ruta2: string): Boolean
begin
  Result := ExtractFileName(Ruta2).StartsWith('x.txt-') and not ExtractFileName(Ruta2).EndsWith('.by');
end);
  if Dentro <> nil then
    RLeido := Llama('delphi_delete', ['path', Dentro[0], 'purge', True])
  else
    RLeido := 'sin copia dentro';
  var Quedan := Cada(Debajo(PAP) + Debajo(PAP, True), function(Ruta3: string): string
begin
  Result := ExtractRelativePath(Jaula + '\', Ruta3);
end);
  Check('G4 purgar la ultima copia dentro de una carpeta borrada entera recoge su copia vacia y su .by: no queda papelera',
    (Length(Dentro) = 1) and not Fallo(RLeido) and not Existe(PAP), Dice([Copy(RLeido, 1, 200), Junta(Copy(Quedan, 0, 8))]));
end;

initialization
  Apunta('purga_bordes_1184', 'bordes de la purga 1184', TPurgaBordes1184);

end.
