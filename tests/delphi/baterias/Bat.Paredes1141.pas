unit Bat.Paredes1141;

{ Las paredes de Hermes (1.14.1).

  Tres informes de Hermes en la VM 13.2 (5-oct-2026, con la 1.13.1) que seguian
  vivos en la 1.14.0, medidos el 6-oct-2026 antes de tocar nada.

    P1  delphi_diagnostics de una unidad SIN ajustes de proyecto (ningun
        .delphilsp.json ni .dproj desde su carpeta hacia arriba) contesta
        LSP-035 NOT_FOUND en el acto: el motor sin ajustes no publica NUNCA
        (medido: 4,5 min con una unidad valida, 80 s con un error de sintaxis;
        Hermes se fue a los 300 s de su cliente creyendo caido el transporte).
        Antes: "in-progress, llama otra vez" para siempre
    P2  ...y no arranca un motor para nada: el servidor no tiene ni un
        DelphiLSP hijo despues
    P3  (guarda) una unidad que NINGUN proyecto lista pero que vive junto a uno
        SI se analiza con los ajustes de ese proyecto: su E2029, no LSP-035 (la
        regla es "sin ajustes", no "sin registrar"; medido el mismo dia)
    P4  (guarda) delphi_config add-unit con unit= ANADE la unidad: "unit" es
        un alias de path desde la 0.64 (ApplyArgAliases). El rechazo "con el
        esquema entero" que conto Hermes no salio del servidor: su puente
        valida en local antes de enviar (el esquema no prohibe propiedades
        extra; medido el 6-oct-2026)
    P5  delphi_build target=<plataforma> (Win32, win64): BUILD-004 dice que es
        una plataforma y que va en platform=, con su nombre canonico
    P6  (guarda) un target que no es plataforma: BUILD-004 sin esa pista
    P7  delphi_list POR PAGINAS, como su hermana delphi_search: cortaba en 500
        y lo de detras no se alcanzaba (Hermes en la raiz de referencia de un
        ERP: las 500 primeras eran copias de backups\). 720 ficheros: pagina de
        500 con hasMore/nextOffset y LIST-010; byFolder dice donde estan (la
        carpeta de las copias primero); recorrer nextOffset llega a TODOS sin
        repetir; maxresults=50 da 50; un offset pasado el final, 0 y sin mas
    P7b ...y un maxresults por ENCIMA del tope (5000) daba 500 EN SILENCIO (Hermes,
        revision completa de la 1.27.0, en delphi_list y delphi_search): la
        pagina lo dice en pageNote, LIST-017, solo cuando el tope es el que
        corta (con lo que queda cabiendo, o sin pedir mas, no)
    P8  ...y el modo dirs=true igual: 510 carpetas, 500 + 10, LIST-013
    (P9, la purga del arranque de una raiz de red repetida en dos workspaces,
        salio con esa purga en la 1.23: V31, el arranque no toca las raices)

  De tests\python\test_paredes_1141.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'pared-1141';

type
  TParedes1141 = class(TPrueba)
  strict private
    C: TCliente;
    function Llama_(const Tool: string; const Args: array of const; T: Integer = 120): string;
    function Pista(const Nombre: string; const Valores: TArray<string>): string;
  public
    procedure Mide; override;
  end;

function TParedes1141.Llama_(const Tool: string; const Args: array of const; T: Integer = 120): string;
begin
  Result := C.Call(Tool, Args, T);
end;

function TParedes1141.Pista(const Nombre: string; const Valores: TArray<string>): string;
begin
  Result := (if Valores <> nil then TrozoDeFormato(Nombre, 0, Valores) else Nombre);
end;

procedure TParedes1141.Mide;
var
  D: string;
  Dpr: string;
  I: Integer;
  N: Integer;
begin
  var Exedir := Base + '\srv';
  var Suelta := Jaula + '\Suelta';
  var Proy := Jaula + '\Proy';
  for D in [Exedir, Suelta] do
    CreaCarpeta(D);
  // una unidad valida, en una carpeta sin proyecto ni ajustes en ningun sitio de la jaula que la nombre
  var Usuelta := Suelta + '\USuelta.pas';
  EscribeDos(Usuelta, '''
    unit USuelta;

    interface

    function Suma(A, B: Integer): Integer;

    implementation

    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;

    end.

    ''');
  // P7/P8: un arbol que no cabe en una pagina, con las copias delante (como en la raiz de Hermes) y lo vivo detras
  var Lista_ := Jaula + '\Lista';
  var LosSub1: TArray<string> := ['backups\Old', 'src\Live'];
  var LosN1: TArray<Integer> := [600, 120];
  for var N1 := 0 to 1 do
  begin
    var Sub := LosSub1[N1];
    N := LosN1[N1];
    D := Lista_ + '\' + Sub;
    CreaCarpeta(D);
    for I := 0 to N - 1 do
    begin
      EscribeDos(D + '\' + Format('U%s%.3d.pas', [Copy(Sub, 1, 1), I]),
        Format('unit U%s%.3d;'#10'interface'#10'implementation'#10'end.'#10, [Copy(Sub, 1, 1), I]));
    end;
  end;
  var Muchas := Jaula + '\Muchas';
  for I := 0 to 509 do
    CreaCarpeta(Muchas + '\' + Format('c%.3d', [I]));
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Workspace.Pared]', Format('Token=%s', [TOKEN]), Format('Roots=%s', [Jaula]), '']));
  var Puerto := PuertoLibre;
  var Salida := Base + '\servidor.txt';
  var Proc := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1'], '', False, Salida);
  C := Cliente(Puerto, TOKEN, 120, 'paredes-1141');
  // P1/P2
  var T0 := Segundos;
  var T := Llama_('delphi_diagnostics', ['path', Usuelta], 120);
  var Dt := Segundos - T0;
  Check('P1 diagnostics de una unidad sin ajustes de proyecto: LSP-035 NOT_FOUND, no "in-progress"',
    Abre(T, SR_LSP_LINT_SIN_AJUSTES_FMT) and (Resultado(T) = 'NOT_FOUND') and not T.Contains('in-progress'), Copy(T, 1, 400));
  Check(Format('P1 ...en el acto (%.1f s), no tras la espera del lint', [Dt]), Dt < 15, Format('%.1f s', [Dt]));
  Check('P1 ...y dice la salida: add-unit o crear el proyecto', T.Contains('add-unit') and T.Contains('delphi_create'),
    Copy(T, 1, 400));
  Check('P2 ...sin arrancar un motor para nada: ningun DelphiLSP hijo del servidor', HijosDe(Proc.Pid, 'DelphiLSP.exe') = nil);
  // P3
  var R := Llama_('delphi_create', ['kind', 'project-vcl', 'name', 'Proy', 'dir', Proy], 120);
  var Ufuera := Proy + '\UFuera.pas';
  EscribeDos(Ufuera, '''
    unit UFuera;

    interface

    function Doble(A: Integer): Integer;

    implementation

    function Doble(A: Integer): Integer;
    begin
      Result := A * 2 +;
    end;

    end.

    ''');
  T := Llama_('delphi_diagnostics', ['path', Ufuera], 180);
  // el primer lint de un motor frio
  if TJson.De(T)['status'].Txt = 'in-progress' then
    T := Llama_('delphi_diagnostics', ['path', Ufuera], 180);
  Check('P3 (guarda) una unidad sin registrar JUNTO a un proyecto se analiza con sus ajustes: E2029, no LSP-035',
    T.Contains('E2029') and not Es(T, SR_LSP_LINT_SIN_AJUSTES_FMT), Format('%s | %s', [Copy(R, 1, 150), Copy(T, 1, 400)]));
  // el control de P2: con ajustes el motor SI arranca, y la sonda lo ve; sin el, "ningun hijo" pasaba tambien con una sonda
  // que no encontrara ninguno (revisor de baterias de la 1.27)
  Check('P2 control: tras P3 (con ajustes) hay un DelphiLSP hijo del servidor, y la sonda lo ve',
    HijosDe(Proc.Pid, 'DelphiLSP.exe') <> nil);
  // P4
  var Dproj := Proy + '\Proy.dproj';
  T := Llama_('delphi_config', ['project', Dproj, 'command', 'add-unit', 'unit', Ufuera]);
  Dpr := TextoUtf8(Proy + '\Proy.dpr');
  Check('P4 (guarda) delphi_config add-unit con unit= anade la unidad: alias de path', Abre(T, SN_UNIT_ADDED_FMT) and
    Dpr.Contains('UFuera'), Copy(T, 1, 400));
  // P5/P6
  T := Llama_('delphi_build', ['project', Dproj, 'target', 'Win32']);
  Check('P5 delphi_build target=Win32: BUILD-004 dice que es una plataforma y que va en platform=',
    Abre(T, SR_BUILD_TARGET_FMT) and T.Contains(Pista(SF_BUILD_TARGET_ES_PLATAFORMA_FMT, ['Win32', 'Win32'])), Copy(T, 1, 500));
  T := Llama_('delphi_build', ['project', Dproj, 'target', 'win64']);
  Check('P5 ...en minusculas tambien, con el nombre canonico (Win64)',
    T.Contains(Pista(SF_BUILD_TARGET_ES_PLATAFORMA_FMT, ['win64', 'Win64'])), Copy(T, 1, 500));
  T := Llama_('delphi_build', ['project', Dproj, 'target', 'Rebuild']);
  Check('P6 (guarda) un target que no es plataforma: BUILD-004 sin esa pista', Abre(T, SR_BUILD_TARGET_FMT) and
    not T.Contains('is a platform'), Copy(T, 1, 400));
  // P7
  var P1 := TJson.De(Llama_('delphi_list', ['root', Lista_]));
  Check('P7 delphi_list de 720: pagina de 500 con hasMore y nextOffset=500', (P1['total'].Num = 720) and
    (P1['shown'].Num = 500) and (Length(DeCadaGrupo(P1)) = 500) and P1['hasMore'].Si and (P1['nextOffset'].Num = 500),
    DicDe(['total', 'shown', 'hasMore', 'nextOffset'], function(K: string): string
begin
  Result := P1[K].Txt;
end).Txt);
  Check('P7 ...LIST-010 dice cuantas de cuantas y la pagina siguiente',
    P1['shownNote'].Trae(Pista(SN_LIST_CAPPED_FMT, [IntToStr(500), IntToStr(720), IntToStr(500)])), P1['shownNote'].Txt);
  var Bf := P1['byFolder'];
  Check('P7 ...byFolder dice DONDE estan, la carpeta de las copias primero',
    Iguales(Copy(Bf.Textos, 0, 2), ['backups\Old = 600', 'src\Live = 120']), Bf.Txt);
  Check('P7 ...y con las dos dentro no dice que falte ninguna', (Length(Bf.Lista) = 2) and not P1.Trae('byFolderNotShown'),
    Dice([Bf.Txt, P1['byFolderNotShown'].Txt]));
  for N := 0 to 11 do
  begin
    CreaCarpeta(Lista_ + '\pocas\' + Format('c%.2d', [N]));
    EscribeCrudo(Lista_ + '\pocas\' + Format('c%.2d', [N]) + '\U.pas', 'unit U;'#13#10);
  end;
  var Pp := TJson.De(Llama_('delphi_list', ['root', Lista_ + '\pocas', 'maxresults', 5]));
  Check('P7b doce carpetas: byFolder da diez y dice que faltan dos (ROJO: nada lo decia; Hermes, la r4 de la 1.38)',
    (Length(Pp['byFolder'].Lista) = 10) and (Pp['byFolderNotShown'].Num = 2),
    DicDe(['total', 'byFolder', 'byFolderNotShown'], function(K: string): string
begin
  Result := Pp[K].Txt;
end).Txt);
  Borra(Lista_ + '\pocas');
  var Vistos: TArray<string> := nil;
  var Ofs := 0;
  var Paginas := 0;
  while Paginas < 10 do
  begin
    var Pg := TJson.De(Llama_('delphi_list', ['root', Lista_, 'offset', Ofs]));
    Inc(Paginas);
    Vistos := Vistos + Cada(DeCadaGrupo(Pg), function(const E: TJson): string
begin
  Result := E.Debe('path').Txt;
end);
    if not (Pg['hasMore'].Algo) then
      Break;
    Ofs := Pg.Debe('nextOffset').Num;
  end;
  Check('P7 ...recorrer nextOffset llega a las 720 y sin repetir (lo vivo tambien)', (Length(Vistos) = 720) and
    (Length(Menos(Vistos, nil)) = 720) and (Length(LosQue(Vistos, function(const V: string): Boolean
begin
  Result := V.Contains('Live');
end)) = 120), Dice([Paginas, Length(Vistos), Length(Menos(Vistos, nil))]));
  var P50 := TJson.De(Llama_('delphi_list', ['root', Lista_, 'maxresults', 50]));
  Check('P7 ...maxresults=50 da 50 y la siguiente en 50', (P50['shown'].Num = 50) and (P50['nextOffset'].Num = 50),
    DicDe(['shown', 'nextOffset'], function(K: string): string
begin
  Result := P50[K].Txt;
end).Txt);
  var Pg5k := TJson.De(Llama_('delphi_list', ['root', Lista_, 'maxresults', 5000]));
  Check('P7b maxresults=5000 sobre 720: 500 y LIST-017 dice el tope y lo pedido', (Pg5k['shown'].Num = 500) and
    Pg5k['pageNote'].Trae(Pista(SN_LISTAS_TOPE_FMT, [IntToStr(500), IntToStr(5000)])),
    DicDe(['shown', 'hasMore', 'pageNote'], function(K: string): string
begin
  Result := Pg5k[K].Txt;
end).Txt);
  var Pg5k2 := TJson.De(Llama_('delphi_list', ['root', Lista_, 'maxresults', 5000, 'offset', 500]));
  Check('P7b ...(guarda) si lo que queda cabe (220 desde 500), sin nota: el tope no corto nada',
    (Pg5k2['shown'].Num = 220) and not Pg5k2.Trae('pageNote'), DicDe(['shown', 'pageNote'], function(K: string): string
begin
  Result := Pg5k2[K].Txt;
end).Txt);
  Check('P7b ...(guarda) la pagina de siempre, sin maxresults, tampoco la lleva: no se pidio mas', (P1['shown'].Num = 500) and
    not P1.Trae('pageNote'), P1['pageNote'].Txt);
  var Sk := TJson.De(Llama_('delphi_search', ['root', Lista_, 'query', 'implementation', 'maxresults', 5000]));
  Check('P7b ...delphi_search igual (la misma pagina): 720 aciertos, 500 y LIST-017', (Sk['total'].Num = 720) and
    (Sk['shown'].Num = 500) and Sk['pageNote'].Trae(Pista(SN_LISTAS_TOPE_FMT, [IntToStr(500), IntToStr(5000)])),
    DicDe(['total', 'shown', 'pageNote'], function(K: string): string
begin
  Result := Sk[K].Txt;
end).Txt);
  var Pfin := TJson.De(Llama_('delphi_list', ['root', Lista_, 'offset', 10000]));
  Check('P7 ...un offset pasado el final: 0 y sin mas', (Pfin['total'].Num = 720) and (Pfin['shown'].Num = 0) and
    Pfin['hasMore'].No, DicDe(['total', 'shown', 'hasMore'], function(K: string): string
begin
  Result := Pfin[K].Txt;
end).Txt);
  // P8
  var D1 := TJson.De(Llama_('delphi_list', ['root', Muchas, 'dirs', True]));
  var D2 := TJson.De(Llama_('delphi_list', ['root', Muchas, 'dirs', True, 'offset', D1['nextOffset'].Num(0)]));
  var N1 := Cada(DeCadaGrupo(D1, 'folders', 'dirs'), function(const F: TJson): string
begin
  Result := F.Debe('path').Txt;
end);
  var N2 := Cada(DeCadaGrupo(D2, 'folders', 'dirs'), function(const F: TJson): string
begin
  Result := F.Debe('path').Txt;
end);
  Check('P8 dirs=true por paginas: 500 + 10 de 510, sin repetir, con LIST-013', (D1['total'].Num = 510) and
    (Length(N1) = 500) and (D1['nextOffset'].Num = 500) and
    D1['shownNote'].Trae(Pista(SN_LIST_DIRS_CAPPED_FMT, [IntToStr(500), IntToStr(510), IntToStr(500)])) and
    (Length(N2) = 10) and D2['hasMore'].No and (Comunes(Menos(N1, nil), Menos(N2, nil)) = nil),
    Dice([DicDe(['total', 'shown', 'nextOffset'], function(K: string): string
begin
  Result := D1[K].Txt;
end).Txt, Length(N2)]));
  // no se quedaba en la maquina (revisor de baterias de la 1.27)
end;

initialization
  Apunta('paredes_1141', 'paredes 1.14.1 battery', TParedes1141);

end.
