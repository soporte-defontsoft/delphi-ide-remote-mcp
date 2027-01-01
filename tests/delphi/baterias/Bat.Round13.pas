unit Bat.Round13;

{ E2E battery for v0.71.0-beta - round 9 security re-audit (agent sec9).

  What sec9 found after the round-8 trash fixes, and what is pinned here:

    R1  the trash guard matched the literal segment "__delphi-patch", so the NTFS
        8.3 short name "__DELP~1" - which resolves to the SAME directory - walked
        straight past it and reopened writing into another agent's recoverable
        copies (via textedit AND upload). The whole round-8 fix was bypassable
        with an alias. Now every segment guard canonicalises the path first
        (GetLongPathName on the longest existing prefix). The jail itself is left
        on the non-expanded path: a root can legitimately BE a short name
        (ABCDEF~1), and expanding only for the segment guards keeps both honest.
    R2  a file renamed to "<x>.by" had its CONTENT read as an owner name, so a
        planted marker made a folder unpurgeable by anyone and showed invented
        owners. A marker now only owns the copy sitting next to it; an orphan or
        a planted .by marks nothing.
    R3  an agent could not purge its own or an orphan .by, so the trash could
        never be left clean. Now an orphan/own marker is sweepable, and restoring
        a copy with delphi_move takes its marker with it.

    And the counter-tests, because a fix that refuses too much is a bug too:
    the literal-path guards, the jail, and the legitimate delete/restore/purge
    flow all still work.

  De tests\python\test_round13.py. }

interface

implementation

uses
  Bat.Ide, Lsp.Papelera, System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRound13 = class(TPrueba)
  strict private
    procedure Sess(const ANombre: string);
    procedure Pon(const ANombre, ATexto: string);
    function CopiaDe(const ANombre: string): string;
    function PorLaPapelera(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

{ La MISMA sesion, que vuelve a presentarse con otro nombre. }
procedure TRound13.Sess(const ANombre: string);
begin
  Srv.DiceSer(ANombre);
end;

procedure TRound13.Pon(const ANombre, ATexto: string);
begin
  EscribeDos(Jaula + '\' + ANombre, ATexto + #10);
end;

function TRound13.CopiaDe(const ANombre: string): string;
begin
  Result := Copias(Jaula, ANombre, '', True)[0];
end;

{ Rechazado por la guarda de la PAPELERA, no por otra puerta. }
function TRound13.PorLaPapelera(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_GUARD_DEAD_TRASH) and not Es(R, SR_JAIL_FMT);
end;

procedure TRound13.Mide;
var
  R: string;
begin
  Arranca;
  Sess('otro');
  // R1: the 8.3 short-name alias must not dodge the trash guard
  Pon('victima.txt', 'de otro');
  Llama('delphi_delete', ['path', Jaula + '\victima.txt']);
  var Copia_ := CopiaDe('victima.txt');
  var Corto := ExtractFileName(Corta(Jaula + '\' + PAPELERA));
  if Corto.Contains('~') then
  begin
    // SOLO el tramo de la papelera en 8.3, el resto en largo como la raiz. Antes se acortaba la ruta ENTERA: esa ya no casa con
    // la raiz de la jaula, y los tres R1 los paraba la JAULA ("FUERA de los workspaces"), no la guarda de la papelera que dicen
    // medir.
    var Shortcopy := Copia_.Replace(Jaula + '\' + PAPELERA, Jaula + '\' + Corto);
    Exige(Shortcopy <> Copia_, 'la copia no cuelga de ' + Jaula + '\' + PAPELERA + ': ' + Copia_);
    R := Llama('delphi_textedit', ['path', Shortcopy, 'old', 'de otro', 'new', 'HIJACK']);
    Check('R1 textedit via 8.3 (__DELP~1) rechazado', PorLaPapelera(R) and (Crudo(Copia_).Trim = 'de otro'), Copy(R, 1, 160));
    R := Llama('delphi_upload', ['path', Shortcopy, 'chunkbase64', EnBase64('X'), 'offset', 0]);
    Check('R1 upload via 8.3 rechazado', PorLaPapelera(R) and (Crudo(Copia_).Trim = 'de otro'), Copy(R, 1, 160));
    R := Llama('delphi_move', ['path', Jaula + '\victima.txt', 'dest', Shortcopy.Replace('victima.txt-', 'inj-')]);
    Check('R1 move DENTRO de la papelera via 8.3 rechazado', PorLaPapelera(R), Copy(R, 1, 160));
  end
  else
    Writeln('SKIP R1 - el volumen no genera nombres 8.3');
  // the literal path is of course still guarded
  R := Llama('delphi_textedit', ['path', Copia_, 'old', 'de otro', 'new', 'X']);
  Check('R1b la papelera por su nombre literal sigue protegida', PorLaPapelera(R) and (Crudo(Copia_).Trim = 'de otro'), Copy(R, 1, 160));
  // R2: a planted .by must not own anything
  Pon('trampa', 'carpeta con trampa');
  CreaCarpeta(Jaula + '\zona');
  Pon('zona\real.txt', 'mio de otro');
  Llama('delphi_delete', ['path', Jaula + '\zona\real.txt']);
  var Rc := CopiaDe('real.txt');
  // plant a lone .by (no sibling copy) with a fake owner, next to my own copy
  EscribeCrudo(MarcaDe(ExtractFileDir(Rc) + '\plantado'), 'fantasma');
  R := Llama('delphi_delete', ['path', ExtractFileDir(ExtractFileDir(Rc)), 'purge', True]);
  Check('R2 un .by huerfano/plantado NO bloquea la purga de la carpeta', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Rc), Copy(R, 1, 180));
  // R3: orphan / own markers are sweepable; legit restore is clean
  Pon('mio.txt', 'mio');
  Llama('delphi_delete', ['path', Jaula + '\mio.txt']);
  var Mia := CopiaDe('mio.txt');
  Check('R3 al borrar, la copia lleva su marcador', Existe(MarcaDe(Mia)), MarcaDe(Mia));
  R := Llama('delphi_move', ['path', Mia, 'dest', Jaula + '\mio_vuelto.txt']);
  Check('R3 restaurar con move barre el .by (no deja huerfano)', Abre(R, SK_MOVE_MOVIDO_FMT) and not Existe(MarcaDe(Mia)) and
    not Existe(Mia), Copy(R, 1, 120));
  // an orphan .by left around: its owner can purge it
  Pon('x.txt', 'x');
  Llama('delphi_delete', ['path', Jaula + '\x.txt']);
  var Xc := CopiaDe('x.txt');
  // copy gone, marker orphaned
  Borra(Xc);
  R := Llama('delphi_delete', ['path', MarcaDe(Xc), 'purge', True]);
  Check('R3 un .by huerfano se puede purgar', Abre(R, SN_FILE_PURGED_FMT) and not Existe(MarcaDe(Xc)), Copy(R, 1, 150));
  // counter-tests: nothing over-tightened. Still cannot purge someone else's LIVE copy or its marker
  Pon('suyo.txt', 'suyo');
  Sess('alicia');
  Llama('delphi_delete', ['path', Jaula + '\suyo.txt']);
  var Ac := CopiaDe('suyo.txt');
  Sess('otro');
  R := Llama('delphi_delete', ['path', Ac, 'purge', True]);
  Check('contra: no purgo la copia VIVA de otro agente', Rechazado(R) and Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and R.Contains('alicia') and
    Existe(Ac), Copy(R, 1, 180));
  R := Llama('delphi_delete', ['path', MarcaDe(Ac), 'purge', True]);
  Check('contra: ni su marcador vivo', Rechazado(R) and Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and Existe(MarcaDe(Ac)), Copy(R, 1, 180));
  // ...but the owner still can
  Sess('alicia');
  R := Llama('delphi_delete', ['path', Ac, 'purge', True]);
  Check('contra: el dueno SI purga la suya', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Ac), Copy(R, 1, 150));
  // the jail still holds
  R := Llama('delphi_read', ['path', GetEnvironmentVariable('SystemRoot') + '\win.ini']);
  Check('contra: la carcel sigue firme', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 120));
  // a normal delete + restore round trip still works
  Pon('ida.txt', 'ida');
  R := Llama('delphi_delete', ['path', Jaula + '\ida.txt']);
  Check('contra: borrar sigue funcionando', Abre(R, SK_FILE_BORRADO_PAPELERA_FMT), Copy(R, 1, 120));
  R := Llama('delphi_move', ['path', CopiaDe('ida.txt'), 'dest', Jaula + '\ida.txt']);
  Check('contra: restaurar sigue funcionando', Abre(R, SK_MOVE_MOVIDO_FMT) and Existe(Jaula + '\ida.txt'), Copy(R, 1, 120));
end;

initialization
  Apunta('round13', 'round-13 battery', TRound13);

end.
