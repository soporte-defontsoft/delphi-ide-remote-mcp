unit Bat.Alias83;

{ E2E battery: los LUGARES por su alias 8.3, y lo que se pisa o se borra
  ENTERO (sexta revision, 28-sep-2026).

  A1  la raiz de OTRO workspace anidada en la mia, por su alias corto: no se
      borra (se borraba y se purgaba para siempre); y al reves, declarada en
      8.3 y nombrada larga
  A2  una carpeta que CONTIENE un ReadOnlyPaths, por su alias: no se borra
  A3  el vault dentro de la raiz, por su alias: ni se edita ni se borra
  A4  borrar una unit por su alias 8.3: como un operador, el .dpr queda igual, y
      la nota (FILE-046) nombra su proyecto por la ruta larga igual que si se
      hubiera nombrado larga (antes de V19 la sacaba; el .dpr seguia listandola
      por el alias: F1026 en el build)
  A34 un proyecto de un ReadOnlyPaths DENTRO de la raiz que lista una unit mia:
      borrarla o moverla lo nombra en la nota (FILE-046, MOVE-023) y no lo toca;
      el paseo de la nota baja tambien por lo que solo se lee
  B1  changeset delete tras dos ediciones del dia: la papelera guarda lo
      ULTIMO (la copia diaria era la de la manana)
  B2  upload sobre un fichero editado hoy: la copia sellada es la de antes
      de la subida
  A6  vault_read cuenta las lineas como delphi_read (sin la fantasma)
  A7  un clone que falla no borra una carpeta vacia que ya estaba; uno
      rechazado no deja la suya
  A8  una ruta en 8.3 con punto final o ::$DATA: la negativa de la anomalia,
      y nada creado (alargarla le quitaba el punto y creaba "$DATA")
  A9  el vault de OTRO workspace, anidado en esta raiz: ni se edita ni se
      borra con este token (solo se miraba el vault del activo)
  A11 las tools vault_* por el alias 8.3: el fichero de gobierno y la
      carpeta excluida siguen siendolo
  A12 copy=true y delphi_package de una carpeta con el vault de OTRO
      workspace: el vault no va (los otros recorredores ya lo saltaban)
  A13 una raiz declarada por su ruta de red (UNC) NO se carga, aunque el recurso
      exista y responda: su token da 403 SYS-034, cerrado (desde la 1.9.0 un sitio se declara con
      su letra; antes se leia por su forma larga y por la corta, y \\srvhost\
      volvia a su host); y el UNC de una carpeta de MI raiz sigue fuera
  (A5 y A10, la purga del arranque y las __delphi-temp de una referencia, de
      un vault y de un ReadOnlyPaths, salieron con esa purga en la 1.23: V31;
      test_purga_temporales mide que el arranque no toca las de una raiz)

  Si el volumen no da nombres 8.3, los A se dicen NOTA y no se miden.

  De tests\python\test_alias83.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, Lsp.Papelera, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TAlias83 = class(TPrueba)
  strict private
    Cli: TCliente;
    function Unc(const P: string): string;
    procedure Llama_(out ASale1: TJson; out ASale2: TJson; out ASale3: string; const Tool: string; const Args: array of const);
    procedure Niega(const Nombre: string; const Tool: string; const Args: array of const; const Constante: string; const Sigue: string);
  public
    procedure Mide; override;
  end;

{ La misma carpeta por el recurso administrativo local (\\localhost\C$\...). }
function TAlias83.Unc(const P: string): string;
begin
  Result := Format('\\localhost\%s$%s', [Copy(P, 1, 1), P.Substring(2)]);
end;

procedure TAlias83.Llama_(out ASale1: TJson; out ASale2: TJson; out ASale3: string; const Tool: string; const Args: array of const);
begin
  var R := Mensaje(Tool, Obj(Args), 300);
  ASale1 := R['result'];
  ASale2 := ASale1['structuredContent'];
  ASale3 := TextoDe(R);
end;

procedure TAlias83.Niega(const Nombre: string; const Tool: string; const Args: array of const; const Constante: string; const Sigue: string);
begin
  var Res: TJson;
  var Sc: TJson;
  var TLeido: string;
  Llama_(Res, Sc, TLeido, Tool, Args);
  Check(Nombre, Res['isError'].Si and Abre(TLeido, Constante) and Existe(Sigue),
    Format('%s | %s', [Copy(TLeido, 1, 220), BoolToStr(Existe(Sigue), True)]));
end;

procedure TAlias83.Mide;
var
  Antes: string;
  Res: TJson;
  Sc: TJson;
  TLeido: string;
begin
  var Exedir := ExtractFileDir(Exe);
  // los lugares, con nombres LARGOS que tienen alias 8.3 raiz de otro ws, declarada LARGA
  var Otra := Jaula + '\otherworkspaceroot';
  // raiz de otro ws, declarada CORTA
  var Otra2 := Jaula + '\anotherworkspaceroot';
  var Cont := Jaula + '\subfolderlong';
  // ReadOnlyPaths
  var Vendor := Cont + '\vendor';
  // el vault, dentro de la raiz
  var Vault := Jaula + '\knowledgevault';
  var Refc := Jaula + '\containerlong';
  // ReadOnlyRoots, declarada CORTA
  var REF := Refc + '\reference';
  for var D in [Otra, Otra2, Vendor, Vault, REF] do
  begin
    CreaCarpeta(D);
    EscribeDos(D + '\dato.txt', 'no me borres'#10);
  end;
  EscribeDos(Vault + '\AGENTS-VAULT.md', '# reglas'#10);
  // A9: el vault de OTRO workspace y un ReadOnlyPaths suyo, anidados aqui A12: la carpeta que lo contiene
  var Conotro := Jaula + '\conotro';
  var VaultOtro := Conotro + '\vaultdeotro';
  CreaCarpeta(VaultOtro);
  EscribeDos(Conotro + '\propio.txt', 'propio'#10);
  EscribeDos(VaultOtro + '\AGENTS-VAULT.md', '# de otro'#10);
  var ROOtro := Otra + '\soloconsulta';
  CreaCarpeta(ROOtro);
  // A11: la carpeta excluida
  CreaCarpeta(Vault + '\.obsidian');
  // A13: una raiz escrita por su ruta de red (por su alias 8.3 si lo tiene)
  var Uncdir := Base + '\uncrootfolder';
  CreaCarpeta(Uncdir);
  EscribeDos(Uncdir + '\f.txt', 'por unc'#10);
  var Hayunc := TDirectory.Exists(Unc(Uncdir));
  var UNCDecl := Unc(UnoUOtro(Corta(Uncdir), Uncdir));
  var Hay83 := Todos([Otra, Otra2, Cont, Vault, REF], function(const P: string): Boolean
begin
  Result := (Corta(P) <> '') and (ExtractFileName(Corta(P)).ToLower <> ExtractFileName(P).ToLower);
end);
  var TOK := 'a83';
  var Tok2 := 'otro';
  var Tok3 := 'unc';
  var Port := PuertoLibre;
  // A11: las tools vault_* escriben
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.A83]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]),
    Format('ReadOnlyPaths=%s', [Vendor]), Format('ReadOnlyRoots=%s', [UnoUOtro(Corta(REF), REF)]),
    Format('VaultPath=%s', [Vault]), 'VaultReadOnly=0', 'GitRemotes=127.0.0.1', '', '[Workspace.Otro]',
    Format('Token=%s', [Tok2]), Format('Roots=%s;%s', [Otra, UnoUOtro(Corta(Otra2), Otra2)]),
    Format('ReadOnlyPaths=%s', [ROOtro]), Format('VaultPath=%s', [VaultOtro]), '', '[Workspace.Unc]',
    Format('Token=%s', [Tok3]), Format('Roots=%s', [UNCDecl]), '']));
  ArrancaHttp(Port);
  Cli := Cliente(Port, TOK, 180, 'alias83');
  if not Hay83 then
    Writeln('NOTA: A1-A3 y A11 sin medir: este volumen no da nombres 8.3')
  else
  begin
    // A1 la raiz de otro workspace: declarada larga y nombrada corta...
    Niega('A1 la raiz de OTRO workspace por su alias 8.3 no se borra', 'delphi_delete', ['path', Corta(Otra)],
      SR_MUDANZA_PROTEGIDA_FMT, Otra);
    Niega('A1 ...ni se mueve', 'delphi_move', ['path', Corta(Otra), 'dest', Jaula + '\movida'], SR_MUDANZA_PROTEGIDA_FMT, Otra);
    // ...y declarada corta y nombrada larga (el comparador de dentro)
    Niega('A1 ...y declarada en 8.3, por su nombre largo, tampoco', 'delphi_delete', ['path', Otra2], SR_MUDANZA_PROTEGIDA_FMT,
      Otra2);
    // A2 lo que CONTIENE un ReadOnlyPaths
    Niega('A2 una carpeta que contiene un ReadOnlyPaths, por su alias, no se borra', 'delphi_delete', ['path', Corta(Cont)],
      SR_MUDANZA_PROTEGIDA_FMT, Vendor);
    // A12 (A6 de la 1.37) lo mismo con la carpeta de encima sin permiso de listar: el nombre largo de la entrada no salia y la
    // raiz de otro workspace no se reconocia (ROJO contra la 1.36.2)
    var COtra := Corta(Otra);
    var CCont := Corta(Cont);
    Ilegible(ExtractFileDir(Otra), True);
    try
      Niega('A12 la raiz de otro workspace en 8.3 bajo una carpeta que no se deja listar: no se mueve', 'delphi_move',
        ['path', COtra, 'dest', Jaula + '\movida'], SR_MUDANZA_PROTEGIDA_FMT, Otra);
      Niega('A12 ...ni se borra', 'delphi_delete', ['path', COtra], SR_MUDANZA_PROTEGIDA_FMT, Otra);
    finally
      Ilegible(ExtractFileDir(Otra), False);
    end;
    Ilegible(ExtractFileDir(Cont), True);
    try
      Niega('A12 ...ni lo que contiene un ReadOnlyPaths', 'delphi_delete', ['path', CCont], SR_MUDANZA_PROTEGIDA_FMT, Vendor);
    finally
      Ilegible(ExtractFileDir(Cont), False);
    end;
    // A3 el vault
    var AV := Corta(Vault) + '\AGENTS-VAULT.md';
    Llama_(Res, Sc, TLeido, 'delphi_textedit', ['path', AV, 'old', '# reglas', 'new', '# otras']);
    Check('A3 el vault por su alias no se edita con las tools de codigo', Res['isError'].Si and
      Abre(TLeido, SR_VAULT_NOT_CODE) and (Texto(Vault + '\AGENTS-VAULT.md') = '# reglas'#10), Copy(TLeido, 1, 220));
    Niega('A3 ...ni se borra', 'delphi_delete', ['path', Corta(Vault)], SR_VAULT_NOT_CODE, Vault + '\AGENTS-VAULT.md');
    // A11 las tools vault_* por el alias 8.3: comparaban el TEXTO
    var AVC := ExtractFileName(Corta(Vault + '\AGENTS-VAULT.md'));
    Llama_(Res, Sc, TLeido, 'vault_append', ['path', AVC, 'content', 'intruso']);
    Check(Format('A11 vault_append por el alias del fichero de gobierno (%s): VAULT governance', [AVC]), Res['isError'].Si and
      Abre(TLeido, SR_VAULT_GOVERNANCE) and (Texto(Vault + '\AGENTS-VAULT.md') = '# reglas'#10), Copy(TLeido, 1, 200));
    var OBC := ExtractFileName(Corta(Vault + '\.obsidian'));
    if (OBC <> '') and (OBC.ToLower <> '.obsidian') then
    begin
      Llama_(Res, Sc, TLeido, 'vault_create', ['path', OBC + '/x.md', 'content', '# x']);
      Check(Format('A11 vault_create en .obsidian por su alias (%s): carpeta excluida', [OBC]), Res['isError'].Si and
        Abre(TLeido, SR_VAULT_ESTA_CARPETA_EXCLUIDA_BACKUPS_FMT) and not Existe(Vault + '\.obsidian\x.md'),
        Copy(TLeido, 1, 200));
    end
    else
      Writeln(Format('NOTA: A11 .obsidian sin medir: no tiene alias 8.3 (%s)', [Repr(OBC)]));
  end;
  // A4 una unit por su alias 8.3: su proyecto sale en la nota, no se toca
  var Proy := Jaula + '\proy';
  Llama_(Res, Sc, TLeido, 'delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', Proy]);
  var DPR := Proy + '\App.dpr';
  Llama_(Res, Sc, TLeido, 'delphi_create', ['kind', 'unit', 'name', 'UProveedorModelo', 'project', Proy + '\App.dproj']);
  var Unit_ := Proy + '\UProveedorModelo.pas';
  Check('A4 fixture: la unit se crea y el .dpr la lista', Existe(Unit_) and Texto(DPR).Contains('UProveedorModelo'),
    Copy(TLeido, 1, 200));
  // lo que la nota dice del proyecto: su .dpr por la ruta larga y la unit que lista (el proyecto se cuenta una vez, por su
  // .dpr: remove-unit arregla tambien el .dproj)
  var NotaDPR := Format('%s (1 %s)', [Virtual(Larga(DPR)), SF_CRUZA_UNITS]).ToLower;
  var UC := Corta(Unit_);
  if Existe(Unit_) and (UC <> '') and (ExtractFileName(UC).ToLower <> 'uproveedormodelo.pas') then
  begin
    Antes := Crudo(DPR);
    Llama_(Res, Sc, TLeido, 'delphi_delete', ['path', UC]);
    Check('A4 borrar una unit por su alias 8.3: borrada, el .dpr igual y la nota nombra el .dpr por su ruta larga',
      not (Res['isError'].Algo) and not Existe(Unit_) and (Crudo(DPR) = Antes) and
      Es(TLeido, SN_REFERENCIAS_A_LO_BORRADO_FMT) and TLeido.ToLower.Contains(NotaDPR), Cola(TLeido, 900));
  end
  else
    Writeln(Format('NOTA: A4 sin medir: la unit no tiene alias 8.3 (%s)', [Repr(UC)]));
  // A4 control: otra unit del mismo proyecto, borrada por su nombre LARGO
  Llama_(Res, Sc, TLeido, 'delphi_create', ['kind', 'unit', 'name', 'UProveedorLargo', 'project', Proy + '\App.dproj']);
  var Unit2 := Proy + '\UProveedorLargo.pas';
  Antes := Crudo(DPR);
  Llama_(Res, Sc, TLeido, 'delphi_delete', ['path', Unit2]);
  Check('A4 control: por su nombre largo, lo mismo', not (Res['isError'].Algo) and not Existe(Unit2) and
    (Crudo(DPR) = Antes) and Es(TLeido, SN_REFERENCIAS_A_LO_BORRADO_FMT) and TLeido.ToLower.Contains(NotaDPR),
    Cola(TLeido, 900));
  // A34 un .dpr del ReadOnlyPaths (VENDOR, dentro de la raiz) lista una unit mia por relativa: la nota baja tambien por lo que
  // solo se lee. El .dpr lo planta la bateria (la tool no escribe ahi) y queda byte a byte
  var Vdpr := Vendor + '\Vendor.dpr';
  for var N in ['UParaVendor', 'UParaVendor2'] do
    EscribeDos(Proy + '\' + N + '.pas', Format('unit %s;'#10'interface'#10'implementation'#10'end.'#10, [N]));
  EscribeDos(Vdpr, '''
    program Vendor;
    uses
      UParaVendor in '..\..\proy\UParaVendor.pas',
      UParaVendor2 in '..\..\proy\UParaVendor2.pas';
    begin
    end.

    ''');
  Antes := Crudo(Vdpr);
  var NotaVdpr := Format('%s (1 %s)', [Virtual(Larga(Vdpr)), SF_CRUZA_UNITS]).ToLower;
  Llama_(Res, Sc, TLeido, 'delphi_delete', ['path', Proy + '\UParaVendor.pas']);
  Check('A34 borrar una unit que lista un proyecto de un ReadOnlyPaths: la nota lo nombra y queda igual',
    not (Res['isError'].Algo) and not Existe(Proy + '\UParaVendor.pas') and Es(TLeido, SN_REFERENCIAS_A_LO_BORRADO_FMT) and
    TLeido.ToLower.Contains(NotaVdpr) and (Crudo(Vdpr) = Antes), Cola(TLeido, 900));
  Llama_(Res, Sc, TLeido, 'delphi_move', ['path', Proy + '\UParaVendor2.pas', 'dest', Jaula + '\UParaVendor2.pas']);
  Check('A34 ...y moverla: MOVE-023 lo nombra y queda igual', not (Res['isError'].Algo) and
    Existe(Jaula + '\UParaVendor2.pas') and Es(TLeido, SN_REFERENCIAS_CRUZAN_FMT) and TLeido.ToLower.Contains(NotaVdpr) and
    (Crudo(Vdpr) = Antes), Cola(TLeido, 900));
  // A8 alargar una ruta NUNCA cambia a que fichero se refiere: la forma canonica quita el punto final y deshace ::$DATA. En
  // .txt, para que no la pare la negativa de los .pas (TEXT-001) por otro motivo. Solo con un ~ en la ruta se alarga: sin
  // alias, NOTA (no se mediria nada)
  if Corta(Cont).Contains('~') then
  begin
    var Filas1: TArray<TArray<string>> := [
      ['Evade.txt.', SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT],
      ['Evade3.txt::$DATA', SR_GUARD_RUTA_CONTIENE_FUERA_UNIDAD_FMT]];
    for var Fila in Filas1 do
    begin
      var Sufijo := Fila[0];
      var Motivo := Fila[1];
      Niega(Format('A8 %s por el alias 8.3: la negativa de la anomalia', [Sufijo]), 'delphi_textedit',
        ['path', Corta(Cont) + '\' + Sufijo, 'create', True, 'content', 'x'], Motivo, Cont);
    end;
    Check('A8 ...y nada creado en la carpeta', LosQue(Nombres(Cont), function(const F: string): Boolean
begin
  Result := (F.StartsWith('Evade') or F.StartsWith('$DATA'));
end) = nil, Junta(Nombres(Cont)));
  end
  else
    Writeln(Format('NOTA: A8 sin medir: la carpeta no tiene alias 8.3 (%s)', [Repr(Corta(Cont))]));
  // A9 el vault de OTRO workspace, anidado en esta raiz: tampoco es de las tools de codigo (solo se miraba el del activo)
  var AVO := VaultOtro + '\AGENTS-VAULT.md';
  Llama_(Res, Sc, TLeido, 'delphi_textedit', ['path', AVO, 'old', '# de otro', 'new', '# mio']);
  Check('A9 el vault de otro workspace no se edita con este token', Res['isError'].Si and Abre(TLeido, SR_VAULT_NOT_CODE) and
    (Texto(AVO) = '# de otro'#10), Copy(TLeido, 1, 200));
  Niega('A9 ...ni se borra', 'delphi_delete', ['path', VaultOtro], SR_VAULT_NOT_CODE, AVO);
  var VOC := Corta(VaultOtro);
  if (VOC <> '') and (ExtractFileName(VOC).ToLower <> 'vaultdeotro') then
  begin
    Llama_(Res, Sc, TLeido, 'delphi_textedit', ['path', VOC + '\AGENTS-VAULT.md', 'old', '# de otro', 'new', '# mio']);
    Check(Format('A9 ...ni por su alias 8.3 (%s)', [ExtractFileName(VOC)]), Res['isError'].Si and
      Abre(TLeido, SR_VAULT_NOT_CODE) and (Texto(AVO) = '# de otro'#10), Copy(TLeido, 1, 200));
    Niega('A9 ...ni se borra por su alias', 'delphi_delete', ['path', VOC], SR_VAULT_NOT_CODE, AVO);
  end
  else
    Writeln(Format('NOTA: A9 por alias sin medir: el vault de otro no tiene alias 8.3 (%s)', [Repr(VOC)]));
  // A12 copiar o empaquetar la carpeta que contiene el vault de OTRO workspace: lo propio va, el vault no (octava revision)
  var Copia := Jaula + '\copiaotro';
  Llama_(Res, Sc, TLeido, 'delphi_move', ['path', Conotro, 'dest', Copia, 'copy', True]);
  Check('A12 copy=true de una carpeta con el vault de otro: lo propio si, el vault no', not (Res['isError'].Algo) and
    Existe(Copia + '\propio.txt') and not Existe(Copia + '\vaultdeotro'), Copy(TLeido, 1, 250));
  var ZA := Jaula + '\conotro.zip';
  Llama_(Res, Sc, TLeido, 'delphi_package', ['dir', Conotro, 'outfile', ZA]);
  var LosNombres: TArray<string>;
  if Existe(ZA) then
    LosNombres := NombresDelZip(ZA)
  else
    LosNombres := nil;
  Check('A12 ...y delphi_package tampoco lo mete en el zip', not (Res['isError'].Algo) and
    Alguno(LosNombres, function(const N: string): Boolean
begin
  Result := N.EndsWith('propio.txt');
end) and not Alguno(LosNombres, function(const N: string): Boolean
begin
  Result := N.Contains('vaultdeotro');
end), Format('%s | %s', [Copy(TLeido, 1, 160), Junta(LosNombres)]));
  // A13 una raiz declarada por su ruta de red NO se carga (1.9.0: un sitio se declara con su letra), aunque el recurso exista
  // y responda: su workspace queda cerrado. Y el UNC de una carpeta de MI raiz sigue fuera.
  var St := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Port]), EnJson(Obj(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize',
    'params', Obj(['protocolVersion', '2025-06-18', 'capabilities', Obj([]), 'clientInfo', Obj(['name', 'alias83-unc', 'version', '1'])])])),
    TOK3).Codigo;
  if Hayunc then
  begin
    // (con el recurso contestando: que no se carga no es porque no este) (403 SYS-034 desde J9 de la 1.18.2: el token es el
    // bueno y su workspace esta cerrado; era 401)
    Check(Format('A13 una raiz declarada por su ruta de red (%s) no se carga: su token da 403 (SYS-034, cerrado)', [UNCDecl]),
      St = 403, IntToStr(St));
    var R := Cli.Call('delphi_read', ['path', Unc(Conotro) + '\propio.txt'], 120);
    Check('A13 ...y el UNC de una carpeta de mi raiz sigue fuera (GUARD-002)', Abre(R, SR_JAIL_FMT), Copy(R, 1, 200));
  end
  else
    Writeln(Format('NOTA: A13 (el UNC de una carpeta de la raiz) sin medir: %s no responde', [Unc(Conotro)]));
  // A6 vault_read: la nota de 3 lineas es de 3 (salia de 4, con un 4| vacio)
  Escribe(Vault + '\nota.md', '''
    # t
    uno
    dos

    ''');
  Llama_(Res, Sc, TLeido, 'vault_read', ['path', 'nota.md']);
  Check('A6 vault_read: 3 lineas, sin la fantasma del salto final', TLeido.Contains('3|dos') and not TLeido.Contains(#10'4|'),
    Copy(TLeido, 1, 300));
  // A7 el clone: una carpeta vacia que YA estaba no se borra al fallar (la raiz vacia de otro workspace se borraba), y uno
  // rechazado no deja la suya
  var PRE := Jaula + '\ya_estaba_vacia';
  CreaCarpeta(PRE);
  Llama_(Res, Sc, TLeido, 'delphi_git', ['repo', PRE, 'command', 'clone', 'message', 'http://127.0.0.1:1/x.git']);
  // (revisor de baterias, 18-oct-2026) que LLEGO a git y fallo alli: asi corre la limpieza de un clone fallido; cualquier
  // isError tambien valia
  Check('A7 un clone que falla no borra la carpeta vacia que ya estaba', Res['isError'].Si and LlegoAGit(TLeido) and
    TDirectory.Exists(PRE), Copy(TLeido, 1, 200));
  var Nueva := Jaula + '\no_se_crea';
  Llama_(Res, Sc, TLeido, 'delphi_git', ['repo', Nueva, 'command', 'clone', 'message', 'ftp://127.0.0.1/x.git']);
  Check('A7 ...y uno rechazado por su URL no deja su carpeta', Res['isError'].Si and
    Abre(TLeido, SR_GIT_CLONE_URLS_ACCEPTED) and not Existe(Nueva), Copy(TLeido, 1, 200));
  // B1 changeset delete tras dos ediciones del dia
  var T := Jaula + '\t.txt';
  Escribe(T, 'v1 manana'#10);
  var Sobra37: TJson;
  var Sobra38: TJson;
  var Sobra39: string;
  Llama_(Sobra37, Sobra38, Sobra39, 'delphi_textedit', ['path', T, 'old', 'v1 manana', 'new', 'v2']);
  var Sobra40: TJson;
  var Sobra41: TJson;
  var Sobra42: string;
  Llama_(Sobra40, Sobra41, Sobra42, 'delphi_textedit', ['path', T, 'old', 'v2', 'new', 'v3 TRABAJO DE TODO EL DIA']);
  Llama_(Res, Sc, TLeido, 'delphi_changeset', ['command', 'begin']);
  var Cid := IdDeChangeset(TLeido);
  var Sobra43: TJson;
  var Sobra44: TJson;
  var Sobra45: string;
  Llama_(Sobra43, Sobra44, Sobra45, 'delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', T]);
  var Sobra46: TJson;
  var Sobra47: TJson;
  var Sobra48: string;
  Llama_(Sobra46, Sobra47, Sobra48, 'delphi_changeset', ['command', 'preview', 'id', Cid]);
  Llama_(Res, Sc, TLeido, 'delphi_changeset', ['command', 'commit', 'id', Cid]);
  var LasCopias := Cada(Copias(Jaula, 't.txt', CAJON_BORRADOS), function(F: string): string
begin
  Result := Texto(F);
end);
  Check('B1 changeset delete tras dos ediciones: la papelera guarda lo ULTIMO', not Existe(T) and
    Alguno(LasCopias, function(const C: string): Boolean
begin
  Result := C.Contains('v3 TRABAJO');
end), Format('%s | %s', [Copy(TLeido, 1, 200), Junta(LasCopias)]));
  // B2 upload sobre un fichero editado hoy
  var U := Jaula + '\u.txt';
  Escribe(U, 'a'#10);
  var Sobra49: TJson;
  var Sobra50: TJson;
  var Sobra51: string;
  Llama_(Sobra49, Sobra50, Sobra51, 'delphi_textedit', ['path', U, 'old', 'a', 'new', 'b']);
  var Sobra52: TJson;
  var Sobra53: TJson;
  var Sobra54: string;
  Llama_(Sobra52, Sobra53, Sobra54, 'delphi_textedit', ['path', U, 'old', 'b', 'new', 'c de la tarde']);
  Llama_(Res, Sc, TLeido, 'delphi_upload', ['path', U, 'chunkbase64', DeUtf8(EnBase64('nuevo'#10))]);
  LasCopias := Cada(Copias(Jaula, 'u.txt', CAJON_SUSTITUIDOS), function(F: string): string
begin
  Result := Texto(F);
end);
  Check('B2 upload sobre un fichero editado hoy: la copia sellada es la de antes de subir', (Texto(U) = 'nuevo'#10) and
    Alguno(LasCopias, function(const C: string): Boolean
begin
  Result := C.Contains('c de la tarde');
end), Format('%s | %s', [Copy(TLeido, 1, 200), Junta(LasCopias)]));
end;

initialization
  Apunta('alias83', 'test_alias83', TAlias83);

end.
