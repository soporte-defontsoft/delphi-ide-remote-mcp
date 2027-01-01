unit Bat.UnidadesServidas135;

{ W17 de la 1.35 (el completo de Qwen4 por Hermes): la nota WS-002 de delphi_workspace
  ponia "srvd:, srvc:, ..." de ejemplo y las instrucciones del initialize "(srvd: paths are
  its disks)", escritos a mano. En la VM no hay srvd:, y un agente que copiaba el ejemplo
  caia en CFG-006. Las dos dicen ahora las unidades que sirve LA SESION, por EL compositor
  de esa lista (Lsp.Mascara.UnidadesServidas), el mismo que la da en CFG-006.

  El juez de "las que sirve" es ese otro llamador, CFG-006 (la negativa de una unidad que
  no se sirve): la bateria no escribe ninguna letra de esta maquina, salvo la de su propia
  jaula.

    U1  una sesion con su jaula en la unidad del TEMP, sin zona de biblioteca ni vault:
        las instrucciones nombran esa unidad y ninguna otra (ROJO contra b3855afd: srvd:). La de RAD Studio va tambien
        si es otra: activeDelphiRoot y las rutas del compilador viajan con ella (medido con el TEMP en D:, 1.38)
    U2  la nota WS-002 de esa sesion, igual (ROJO: "srvd:, srvc:, ...")
    U3  las dos listas son la de CFG-006 (un compositor)
    U4  con la zona de biblioteca (lo de siempre): las tres listas, la misma

  De tests\python\test_unidades_servidas_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TUnidadesServidas135 = class(TPrueba)
  strict private
    Cfg006: string;
    Instr: string;
    Nota: string;
    Suya, Suyas: string;
    procedure Listas(out ASale1: string; out ASale2: string; out ASale3: string; out ASale4: TJson; out ASale5: TJson; const Srv: TCliente; const Etiqueta_: string);
  public
    procedure Mide; override;
  end;

{ (instrucciones, nota WS-002, CFG-006): la lista de unidades de cada una, o None. }
procedure TUnidadesServidas135.Listas(out ASale1: string; out ASale2: string; out ASale3: string; out ASale4: TJson; out ASale5: TJson; const Srv: TCliente; const Etiqueta_: string);
begin
  var InstrLeido := TJson.De(Srv.Inicio)['result']['instructions'];
  var M := TRegEx.Match(InstrLeido.Txt, '\A(?:' + Instr + ')');
  var LInstr: string;
  if M.Success then
    LInstr := M.Groups[1].Value
  else
    LInstr := '';
  var Ws := TJson.De(Srv.Call('delphi_workspace', []));
  var NotaLeido := Ws['note'];
  // la de la jaula y, si es otra, la de RAD Studio
  Suyas := Suya;
  var DelIde := Copy(Ws['activeDelphiRoot'].Txt, 1, Pos('\', Ws['activeDelphiRoot'].Txt + '\') - 1);
  if (DelIde <> '') and (DelIde <> Suya) then
    Suyas := Suyas + ', ' + DelIde;
  M := TRegEx.Match(NotaLeido.Txt, Nota);
  var LNota: string;
  if M.Success then
    LNota := M.Groups[1].Value
  else
    LNota := '';
  // una unidad que ninguna sesion sirve: srv0: es el centinela del nombrador
  var R := Srv.Call('delphi_read', ['path', 'srv0:\x.pas']);
  M := TRegEx.Match(IfThen(TJson.De(R)['error'].Algo, TJson.De(R)['error'].Txt, R), Cfg006);
  var LCfg: string;
  if M.Success then
    LCfg := M.Groups[2].Value
  else
    LCfg := '';
  Writeln(Format('  (%s) instrucciones=%s nota=%s cfg006=%s', [Etiqueta_, Repr(LInstr), Repr(LNota), Repr(LCfg)]));
  ASale1 := LInstr;
  ASale2 := LNota;
  ASale3 := LCfg;
  ASale4 := InstrLeido;
  ASale5 := NotaLeido;
end;

procedure TUnidadesServidas135.Mide;
begin
  // la unidad virtual de la jaula: srvc:
  Suya := Virtual(ExtractFileDrive(Jaula)).ToLower;
  Instr := '(?s)' + PatronDeFormato(SD_SERVER_INSTRUCTIONS_FMT);
  Nota := '(?s)' + PatronDeFormato(SN_WORKSPACE_NOTE_FMT);
  Cfg006 := '(?s)' + PatronDeFormato(SR_UNIT_UNKNOWN_FMT);
  Arranca(['DELPHI_MCP_LIBRARY_ZONE=0']);
  var LInstr: string;
  var LNota: string;
  var LCfg: string;
  var InstrLeido: TJson;
  var NotaLeido: TJson;
  Listas(LInstr, LNota, LCfg, InstrLeido, NotaLeido, Srv, 'sin biblioteca');
  Check('(preparacion) sin vault: las instrucciones no traen el suyo', not InstrLeido.Trae('vault_read'),
    Copy(InstrLeido.Txt, 1, 200));
  Check('U1 sin biblioteca ni vault, las instrucciones nombran la unidad de su jaula y ninguna otra (ROJO contra ' +
      'b3855afd: "srvd: paths are its disks")', LInstr = Suyas, Dice([LInstr, Suyas, Copy(InstrLeido.Txt, 1, 200)]));
  Check('U2 ...y la nota WS-002 tambien (ROJO contra b3855afd: "srvd:, srvc:, ...")', LNota = Suyas,
    Dice([LNota, Suyas, Copy(NotaLeido.Txt, 1, 300)]));
  Check('U3 las dos son la lista de CFG-006: un compositor', (LInstr = LNota) and (LNota = LCfg) and (LCfg <> ''),
    Dice([LInstr, LNota, LCfg]));
  Arranca([], 120, '', CopiaExe(Base + '\srv2', []));
  Listas(LInstr, LNota, LCfg, InstrLeido, NotaLeido, Srv, 'con biblioteca');
  Check('U4 con la zona de biblioteca, las tres listas son la misma, y llevan la de su jaula', (LInstr = LNota) and
    (LNota = LCfg) and (LCfg <> '') and MatchStr(Suya, LCfg.Split([', '])), Dice([LInstr, LNota, LCfg]));
end;

initialization
  Apunta('unidades_servidas_135', 'las unidades que sirve la sesion (W17 de la 1.35)', TUnidadesServidas135);

end.
