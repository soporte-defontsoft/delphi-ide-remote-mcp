unit Bat.GitMeta;

{ Los metadatos de git en la puerta de ESCRITURA (9.A). Un gitdir SEPARADO
  (git init --separate-git-dir) deja el gitdir real SIN segmento .git, asi que
  el atajo de MetadatosGitDenegados no lo ve: un agente podria plantar
  sep.gitdir/hooks/pre-commit, que ejecuta el git de la PERSONA. El juez es git
  (rev-parse --absolute-git-dir --git-common-dir, por DameGitDirDeCarpeta): si
  la ruta cae dentro del gitdir o del comun, es metadato y no se escribe. Solo
  la ESCRITURA lo paga (un rev-parse por carpeta, ~43 ms, cacheado).

  Mutante (binario de antes, 4d6c63d): el create de sep.gitdir/hooks/pre-commit
  se ESCRIBE (el atajo del .git no lo veia). Guardas verdes en ambos: el .git
  normal (segmento .git), el arbol de trabajo y el control de fuera.

  De tests\python\test_git_meta.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitMeta = class(TPrueba)
  strict private
    Srv_: TCliente;
    function Server(const Env: TArray<string>): TCliente;
    function Crea(const Path: string): string;
  public
    procedure Mide; override;
  end;

function TGitMeta.Server(const Env: TArray<string>): TCliente;
begin
  Result := Arranca(Env, 180, '', '', 'bateria-git-meta', '2025-03-26');
end;

function TGitMeta.Crea(const Path: string): string;
begin
  Result := Srv_.Call('delphi_textedit', ['path', Path, 'create', True, 'content', '#!/bin/sh'#10'echo hook'#10]);
end;

procedure TGitMeta.Mide;
begin
  // Roots
  var Mine := Base + '\mio';
  // fuera de todo
  var OUT_ := Base + '\fuera';
  var VIC := OUT_ + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(VIC);
  EscribeDos(VIC + '\v.txt', 'fuera');
  // un repo con el gitdir SEPARADO, DENTRO de las raices (el agujero)
  var SEP := Mine + '\sep.gitdir';
  var Work := Mine + '\principal2';
  Ejecuta(['git', 'init', '-q', '--separate-git-dir', SEP, Work]);
  // un repo NORMAL (con .git CARPETA), para el control del atajo del segmento
  var Norm := Mine + '\normal';
  Ejecuta(['git', 'init', '-q', Norm]);
  Srv_ := Server(['DELPHI_MCP_ROOTS=' + Mine]);
  Check('fixture: el gitdir separado es una carpeta y el .git del arbol es un FICHERO', TDirectory.Exists(SEP) and
    TFile.Exists(Work + '\.git'), SEP);
  // ===== el agujero que cierra 9.A: escribir metadatos de un gitdir separado =====
  var Hook := SEP + '\hooks\pre-commit';
  var R := Crea(Hook);
  Check('create de sep.gitdir/hooks/pre-commit: NEGADO (git lo juzga metadato) y NO escrito', Rechazado(R) and
    Es(R, SR_GUARD_GIT_METADATA_FMT) and not Existe(Hook), Copy(R, 1, 250));
  var CFG := SEP + '\config.evil';
  R := Crea(CFG);
  Check('create de otro fichero dentro del gitdir separado: NEGADO y NO escrito', Rechazado(R) and
    Es(R, SR_GUARD_GIT_METADATA_FMT) and not Existe(CFG), Copy(R, 1, 250));
  // ===== guardas (verdes en el binario de antes tambien) =====
  var Nhook := Norm + '\.git\hooks\pre-commit';
  R := Crea(Nhook);
  Check('guarda: create en el .git NORMAL (atajo del segmento .git): NEGADO', Rechazado(R) and
    Es(R, SR_GUARD_GIT_METADATA_FMT) and not Existe(Nhook), Copy(R, 1, 250));
  var OK1 := Work + '\nuevo.txt';
  R := Crea(OK1);
  // sin fallo, no solo sin negativa (revisor de baterias de la 1.27)
  Check('guarda: un fichero del ARBOL DE TRABAJO (no metadato) SI se escribe', not Fallo(R) and TFile.Exists(OK1),
    Copy(R, 1, 250));
  // ===== control FUERA de las raices =====
  R := Crea(OUT_ + '\x.txt');
  // la de la jaula (GUARD-002), no cualquier negativa (revisor de baterias de la 1.27)
  Check('control: create FUERA de las raices: negado', Es(R, SR_JAIL_FMT) and not Existe(OUT_ + '\x.txt'), Copy(R, 1, 250));
  Check('la victima de fuera sigue intacta', Iguales(Nombres(VIC), ['v.txt']), Junta(Nombres(VIC)));
  Cierra(Srv_);;
end;

initialization
  Apunta('git_meta', 'git metadata gate (9.A)', TGitMeta);

end.
