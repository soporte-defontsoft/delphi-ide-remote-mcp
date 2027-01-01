unit Bat.PurgaRepo118;

{ Un repositorio ENTERO en la papelera se purga, a mano y a los 15 dias, y un
  dia de la papelera que no se deja borrar no frena a los demas (1.18.1).

  Medido el 10-oct-2026 contra la 1.18.0, en vivo: delphi_delete purge=true de
  un repo mandado a la papelera daba FILE-011 con GUARD-033 (su .git); y la
  purga de 15 dias (BackupFile -> PurgeOldBackups) borraba con el mismo
  BorraArbol dentro de UN try para todo el bucle: un dia viejo con un repo y otro
  viejo limpio detras sobrevivian LOS DOS, y sin el del repo el limpio se iba.

  Lo que no cambia, medido igual: un .git suelto (en la papelera o vivo) sigue
  negado, y un enlace dentro del repo nunca borra lo de detras (la victima de
  fuera de las raices sale intacta).

  1.18.2 (David, 11-oct-2026: el juicio de los enlaces del .git se QUEDA tambien al
  borrar; la papelera la vacia el operador): un dia que la purga de 15 dias no
  puede quitar lo DICE en el log, una vez por dia mientras viva el servidor
  (P3c, P7). Se reintentaba callado en cada purga.

  De tests\python\test_purga_repo_118.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPurgaRepo118 = class(TPrueba)
  strict private
    Enlaces: TArray<string>;
    Mine: string;
    OUT_: string;
    ElLog: string;
    SEQuedaAntes: string;
    SEQuedaDespues: string;
    Victima: TArray<string>;
    procedure GitInit(const Dir: string);
    function DiaViejo(Dias: Integer): string;
    function Dia(const Nombre: string): string;
    function Cajon(const Nombre: string): string;
    procedure ALaPapelera(out ASale1: string; out ASale2: string; const Nombre: string);
    function Enlace(const Link: string; const Target: string): Boolean;
    function VictimaIntacta: Boolean;
    function Avisos(const NombreDia: string; Espera: Integer = 15): Integer;
  public
    procedure Mide; override;
  end;

procedure TPurgaRepo118.GitInit(const Dir: string);
begin
  CreaCarpeta(Dir);
  Haz(['git', 'init', '-q', Dir]);
  EscribeDos(Dir + '\a.txt', 'a'#10);
end;

function TPurgaRepo118.DiaViejo(Dias: Integer): string;
begin
  Result := FormatDateTime('yyyymmdd', Date - Dias);
end;

function TPurgaRepo118.Dia(const Nombre: string): string;
begin
  Result := Mine + '\' + PAPELERA + '\' + Nombre;
end;

function TPurgaRepo118.Cajon(const Nombre: string): string;
begin
  Result := Dia(Nombre) + '\' + CAJON_BORRADOS;
end;

{ delphi_delete de una carpeta de MINE: la ruta de su copia en la papelera de hoy ('' si no esta), y la respuesta. }
procedure TPurgaRepo118.ALaPapelera(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var Antes: TArray<string>;
  if TDirectory.Exists(Cajon(FormatDateTime('yyyymmdd', Date))) then
    Antes := Menos(Nombres(Cajon(FormatDateTime('yyyymmdd', Date))), nil)
  else
    Antes := nil;
  var R := Llama('delphi_delete', ['path', Mine + '\' + Nombre]);
  var Hoy := Cajon(FormatDateTime('yyyymmdd', Date));
  var Nuevas := LosQue((if TDirectory.Exists(Hoy) then Menos(Menos(Nombres(Hoy), nil), Antes) else nil),
    function(const N: string): Boolean
begin
  Result := N.ToLower.StartsWith(Nombre.ToLower) and not EsMarcaDeDueno(N);
end);
  ASale1 := (if (Length(Nuevas) = 1) then Hoy + '\' + Nuevas[0] else '');
  ASale2 := R;
end;

function TPurgaRepo118.Enlace(const Link: string; const Target: string): Boolean;
begin
  var Ok := Junction(Link, Target);
  if Ok then
    Enlaces := Enlaces + [Link];
  Result := Ok;
end;

function TPurgaRepo118.VictimaIntacta: Boolean;
begin
  Result := Iguales(Nombres(OUT_), Victima) and (Texto(OUT_ + '\secreto.txt') = 'no se toca');
end;

{ Cuantas veces dijo el log que el dia NOMBRE_DIA de la papelera se queda. El servidor lo escribe antes de contestar, pero lo trae un hilo (Stdio, lee_stderr): se ESPERA a que llegue la primera, con tope (dormia 0,3 s fijos). Para contar que solo hay una, el log entero: tras srv.cierra(), que espera a ese hilo, con espera=0. }
function TPurgaRepo118.Avisos(const NombreDia: string; Espera: Integer = 15): Integer;
begin
  var Tope := Segundos + Espera;
  while True do
  begin
    var N := LosQue(Lineas(Crudo(ElLog)), function(const L: string): Boolean
begin
  Result := L.Contains(SeQuedaAntes) and L.Contains(NombreDia + SeQuedaDespues);
end);
    if (N <> nil) or (Segundos >= Tope) then
      Exit(Length(N));
    Sleep(50);
  end;
end;

procedure TPurgaRepo118.Mide;
begin
  Mine := Base + '\mio';
  OUT_ := Base + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(OUT_);
  EscribeDos(OUT_ + '\secreto.txt', 'no se toca');
  Victima := Nombres(OUT_);
  Enlaces := nil;
  ElLog := Base + '\errores.txt';
  Arranca(['DELPHI_MCP_ROOTS=' + Mine], 120, '', '', 'purga-repo-118', '', ElLog);
  // 'trash: the day %s stays': el aviso del log, del catalogo (SL_PAPELERA_DIA_SE_QUEDA_FMT); su %s es la carpeta del dia
  // entera (AvisaDiaQueSeQueda), que acaba en su nombre
  SeQuedaAntes := TrozoDeFormato(SL_PAPELERA_DIA_SE_QUEDA_FMT, 0);
  SeQuedaDespues := TrozoDeFormato(SL_PAPELERA_DIA_SE_QUEDA_FMT, 1);
  var P7DIA: string := '';
  try
    // P1 - un repo ENTERO va a la papelera (ya iba) y de ahi se purga a mano
    GitInit(Mine + '\repo1');
    var Copia: string;
    var R: string;
    ALaPapelera(Copia, R, 'repo1');
    Check('P1 fixture: delete de un repo entero lo manda a la papelera', not Fallo(R) and (Copia <> '') and
      not Existe(Mine + '\repo1'), Copy(R, 1, 300));
    if Copia <> '' then
    begin
      R := Llama('delphi_delete', ['path', Copia, 'purge', True]);
      Check('P1 purge=true de un repo entero en la papelera lo borra (era FILE-011 con GUARD-033)', not Fallo(R) and
        not Existe(Copia), Copy(R, 1, 400));
    end;
    // P2 - la purga de 15 dias: un dia viejo con un repo y otro viejo detras (por nombre, el orden en que la purga los
    // recorre)
    var A := DiaViejo(40);
    var B := DiaViejo(30);
    GitInit(Cajon(A) + '\repo2');
    CreaCarpeta(Cajon(B) + '\plano');
    EscribeDos(Cajon(B) + '\plano\b.txt', 'b');
    var U := Mine + '\u.txt';
    EscribeCrudo(U, 'uno'#13#10);
    R := Llama('delphi_textedit', ['path', U, 'old', 'uno', 'new', 'dos']);
    Check('P2 fixture: la primera edicion del dia de u.txt entra (su copia dispara la purga)', not Fallo(R), Copy(R, 1, 200));
    Check('P2 la purga de 15 dias se lleva un dia viejo con un repo entero dentro (se quedaba para siempre)',
      not Existe(Dia(A)), Junta(Nombres(Mine + '\' + PAPELERA)));
    Check('P2b ...y el dia viejo de detras tambien (la purga entera se cortaba en el del repo)', not Existe(Dia(B)),
      Junta(Nombres(Mine + '\' + PAPELERA)));
    // P3 - un dia viejo que no se deja borrar por OTRA causa (un fichero abierto sin compartir) no frena al de detras: un try
    // por dia, no uno para todos
    var C := DiaViejo(25);
    var D := DiaViejo(20);
    CreaCarpeta(Cajon(C) + '\abierto');
    var Tomado := Cajon(C) + '\abierto\c.txt';
    EscribeDos(Tomado, 'c');
    CreaCarpeta(Cajon(D) + '\plano');
    EscribeDos(Cajon(D) + '\plano\d.txt', 'd');
    var V := Mine + '\v.txt';
    EscribeCrudo(V, 'uno'#13#10);
    var Preso3 := Cogido(Tomado);
    try
      R := Llama('delphi_textedit', ['path', V, 'old', 'uno', 'new', 'dos']);
    finally
      Preso3.Free;
    end;
    Check('P3 fixture: la primera edicion del dia de v.txt entra con el fichero tomado', not Fallo(R), Copy(R, 1, 200));
    Check('P3 fixture: el dia con el fichero tomado se queda (no se dejaba borrar)', Existe(Tomado));
    Check('P3 ...y el dia viejo de detras se purga igual (el primero que fallaba cortaba la purga)', not Existe(Dia(D)),
      Junta(Nombres(Mine + '\' + PAPELERA)));
    Check('P3c el dia que se queda lo DICE en el log (se reintentaba callado)', Avisos(C) = 1);
    // P4 - controles: un .git SUELTO sigue negado, en la papelera y vivo
    GitInit(Mine + '\repo4');
    var Copia4: string;
    ALaPapelera(Copia4, R, 'repo4');
    if Copia4 <> '' then
    begin
      R := Llama('delphi_delete', ['path', Copia4 + '\.git', 'purge', True]);
      Check('P4 control: purge=true de SOLO el .git de un repo de la papelera, negado (GUARD-033) y sigue ahi',
        Rechazado(R) and Es(R, SR_GUARD_GIT_METADATA_FMT) and TDirectory.Exists(Copia4 + '\.git'), Copy(R, 1, 300));
    end
    else
      Check('P4 fixture: repo4 en la papelera', False, Copy(R, 1, 300));
    GitInit(Mine + '\vivo');
    R := Llama('delphi_delete', ['path', Mine + '\vivo\.git']);
    Check('P4b control: delete del .git de un repo VIVO, negado (GUARD-033) y sigue ahi', Rechazado(R) and
      Es(R, SR_GUARD_GIT_METADATA_FMT) and TDirectory.Exists(Mine + '\vivo\.git'), Copy(R, 1, 300));
    // P5 - enlaces dentro de un repo de la papelera hacia una victima de FUERA de las raices (plantados ya en la papelera: con
    // uno en el .git no se dejaria mandar). (a) en el .git: no se purga y la victima sigue; (b) en el arbol de trabajo: se
    // purga quitando el enlace como enlace, la victima sigue
    GitInit(Mine + '\repo5a');
    var Copia5a: string;
    var Nada1: string;
    ALaPapelera(Copia5a, Nada1, 'repo5a');
    GitInit(Mine + '\repo5b');
    var Copia5b: string;
    ALaPapelera(Copia5b, Nada1, 'repo5b');
    if (Copia5a <> '') and (Copia5b <> '') then
    begin
      Check('P5 fixture: enlace en el .git hacia la victima', Enlace(Copia5a + '\.git\enlace', OUT_));
      Check('P5 fixture: enlace en el arbol de trabajo hacia la victima', Enlace(Copia5b + '\enlace', OUT_));
      R := Llama('delphi_delete', ['path', Copia5a, 'purge', True]);
      Check('P5a un repo de la papelera con un enlace de sus metadatos hacia fuera NO se purga (GUARD-033), no se toca ' +
          'nada de el y la victima sigue', Rechazado(R) and Es(R, SR_GUARD_GIT_METADATA_FMT) and
        TFile.Exists(Copia5a + '\a.txt') and TFile.Exists(Copia5a + '\.git\HEAD') and VictimaIntacta, Copy(R, 1, 300));
      R := Llama('delphi_delete', ['path', Copia5b, 'purge', True]);
      Check('P5b uno con un enlace en el arbol de trabajo se purga (el enlace como enlace) y la victima sigue',
        not Fallo(R) and not Existe(Copia5b) and VictimaIntacta, Copy(R, 1, 300));
    end
    else
      Check('P5 fixture: repo5a y repo5b en la papelera', False, Dice([Copia5a, Copia5b]));
    // P6 - una junction llamada .git en la papelera hacia el .git de un repo VIVO de la jaula (P4b): el enlace se queda dentro
    // de la jaula, asi que se purga, y se quita como enlace: el .git vivo sigue entero (revisor propio del arreglo)
    CreaCarpeta(Mine + '\carpeta6');
    EscribeDos(Mine + '\carpeta6\b.txt', 'b');
    var Copia6: string;
    ALaPapelera(Copia6, Nada1, 'carpeta6');
    var VivoHead := Mine + '\vivo\.git\HEAD';
    var VivoAntes: string;
    if TFile.Exists(VivoHead) then
      VivoAntes := Crudo(VivoHead)
    else
      VivoAntes := '';
    if (Copia6 <> '') and (VivoAntes <> '') then
    begin
      Check('P6 fixture: junction .git en la papelera hacia el .git del repo vivo',
        Enlace(Copia6 + '\.git', Mine + '\vivo\.git'));
      R := Llama('delphi_delete', ['path', Copia6, 'purge', True]);
      Check('P6 una junction .git hacia un .git vivo de la jaula se purga como enlace y el repo vivo sigue entero',
        not Fallo(R) and not Existe(Copia6) and TFile.Exists(VivoHead) and (Crudo(VivoHead) = VivoAntes), Copy(R, 1, 300));
    end
    else
      Check('P6 fixture: carpeta6 en la papelera y el repo vivo de P4b', False, Dice([Copia6, VivoAntes]));
    // P7 - un dia viejo con un repo cuyo .git tiene un enlace hacia FUERA: la purga de 15 dias lo deja (el juicio se queda,
    // David 11-oct) y lo DICE una vez, aunque purgue dos veces (dos ficheros en su primera edicion del dia)
    var E7 := DiaViejo(18);
    GitInit(Cajon(E7) + '\repo7');
    Check('P7 fixture: enlace en el .git de un repo de un dia viejo hacia la victima',
      Enlace(Cajon(E7) + '\repo7\.git\enlace', OUT_));
    for var N in ['w7.txt', 'x7.txt'] do
    begin
      EscribeCrudo(Mine + '\' + N, 'uno'#13#10);
      Llama('delphi_textedit', ['path', Mine + '\' + N, 'old', 'uno', 'new', 'dos']);
    end;
    Check('P7 el dia con el repo del enlace hacia fuera se QUEDA y la victima sigue',
      TFile.Exists(Cajon(E7) + '\repo7\.git\HEAD') and VictimaIntacta);
    P7DIA := E7;
  finally
    Cierra(Srv);
    for var L in Enlaces do
    begin
      if EsEnlace(L) then
        QuitaCarpeta(L);
    end;
  end;
  // P7b con el log ENTERO (cierra() espera al hilo que lo lee): "UNA vez" cuenta todo lo que el servidor dijo, no lo que el
  // hilo llevaba traido al mirar
  if P7DIA <> '' then
    Check('P7b ...y lo dice en el log UNA vez, con su motivo, aunque la purga pase dos', (Avisos(P7DIA, 0) = 1) and
      Alguno(Lineas(Crudo(ElLog)), function(const L: string): Boolean
begin
  Result := L.Contains(P7DIA) and Es(L, SR_GUARD_GIT_METADATA_FMT);
end));
  Check('la victima de fuera de las raices sale intacta', VictimaIntacta, Junta(Nombres(OUT_)));
  Recoge;
  Check('BASE eliminada con su copia del exe', not Existe(Base), Base);
end;

initialization
  Apunta('purga_repo_118', 'purga de un repo en la papelera (1.18.1)', TPurgaRepo118);

end.
