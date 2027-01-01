unit Bat.EditaYPregunta138;

{ 1.38 (revisor del motor): un agente edita una unidad y otros preguntan por lo que declara, a la vez.

  El motor se pone al dia con el disco al EMPEZAR cada llamada. Si otro agente escribe la unidad entre ese momento y
  la respuesta, la linea que da el motor es de otro texto: delphi_definition citaba una linea corrida ('begin',
  'Result := ...') y delphi_references daba los usos por "otro simbolo" (0 confirmados). Medido el 24-dic-2026 con un
  agente editando la unidad cada segundo, 40 s: 19 de 769 definiciones falsas y 10 de 155 references mal; la 1.37,
  igual. Ahora cada una repite UNA vez cuando lo que contesto es de otro texto que el del disco (no es un cerrojo: lo
  que se escriba durante la repeticion sale como salga), y quedaron 0 de 755 y 1 de 125.

  Con otros dos clientes preguntando, una references tarda un segundo, el otro agente escribe TAMBIEN durante la
  repeticion y sale mal: un 7 % el 26-dic (la regresion 27, 4 de 26, sin decir nada). Ahora esa lo dice (LSP-069): 22 de
  22 en 316 preguntas. Con el sello del fichero tomado despues de creer al motor se escapaban 3 de unas 480 sin decirlo.
  Un rename en eso no escribe a medias: 25 de 25 negados por la huella del fichero, con los tres sitios como estaban.

  Estadistica, como test_dos_a_la_vez_138: no hay forma de hacer coincidir la escritura con la pregunta sin una
  costura de pruebas en el binario. Los topes son holgados: lo que miden es que no vuelve lo de antes (un 2,5 % de
  definiciones y un 6,5 % de references).

    E1 definiciones a una linea que no nombra lo preguntado: como mucho 2 (ROJO sin el arreglo: unas 12 de 500)
    E2 references sin sus tres sitios confirmados, o con alguno dado por otro simbolo, SIN decirlo (LSP-069): como
       mucho 1 (ROJO sin la repeticion: 12 y 17 de 44; sin el aviso, una de cada dos veces)
    E3 (guarda) el editor edito de verdad, y todo se contesto

  De tests\python\test_edita_y_pregunta_138.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'test-token-edita-y-pregunta';
  N_ = 30;
  LA_SEGUNDOS = 30;

type
  TEditaYPregunta138 = class(TPrueba)
  strict private
    D: string;
    Pausa: Double;
    Primera: Integer;
    Puerto: Integer;
    Defs: Integer;
    Dichas: TArray<string>;
    Ediciones: array [Boolean] of Integer; // las que entraron, y las negadas
    Falsas: TArray<string>;
    Fin: Double;
    Malas: TArray<string>;
    Refs: Integer;
    Rotas: TArray<string>;
    function Cliente_(const Nombre: string): TCliente;
    function UEditada: TArray<string>;
    procedure Pon(var ALista: TArray<string>; const AQue: string);
    procedure Editor;
    procedure Pregunta(Q: Integer);
    procedure Usos(Q: Integer);
  public
    procedure Mide; override;
  end;

function TEditaYPregunta138.Cliente_(const Nombre: string): TCliente;
begin
  var C: TCliente := Cliente(Puerto, TOKEN, 120);
  C := OtraSesion(C, Nombre);
  Result := C;
end;

{ Lo apunta uno de los hilos. }
procedure TEditaYPregunta138.Pon(var ALista: TArray<string>; const AQue: string);
begin
  TMonitor.Enter(Self);
  ALista := ALista + [AQue];
  TMonitor.Exit(Self);
end;

function TEditaYPregunta138.UEditada: TArray<string>;
begin
  var A: TArray<string> := ['unit UEd;', '', 'interface', '', '// marca', ''];
  A := A + CadaNumero(0, N_ - 1, function(I: Integer): string
begin
  Result := Format('function Fun%d(A: Integer): Integer;', [I]);
end);
  A := A + ['', 'implementation', ''];
  for var I := 0 to N_ - 1 do
    A := A + [Format('function Fun%d(A: Integer): Integer;', [I]), 'var', Format('  Loc%d: Integer;', [I]), 'begin',
      Format('  Loc%d := A + %d;', [I, I]), Format('  Result := Loc%d;', [I]), 'end;', ''];
  Result := A + ['end.', ''];
end;

procedure TEditaYPregunta138.Editor;
var
  R: string;
begin
  var S: TCliente := Cliente_('editor');
  var K := 0;
  while Segundos < Fin do
  begin
    Inc(K);
    Sleep(Round(Pausa * 1000));
    if K mod 2 <> 0 then
    begin
      R := S.Call('delphi_edit', ['path', D + '\UEd.pas', 'old', '// marca', 'new', '''
        // marca
        // a
        // b
        // c
        ''']);
    end
    else
      R := S.Call('delphi_edit', ['path', D + '\UEd.pas', 'old', '''
        // marca
        // a
        // b
        // c
        ''', 'new', '// marca']);
    Inc(Ediciones[Fallo(R)]);
  end;
end;

procedure TEditaYPregunta138.Pregunta(Q: Integer);
var
  R: string;
begin
  var S: TCliente := Cliente_(Format('pregunta%d', [Q]));
  var I := Q;
  while Segundos < Fin do
  begin
    I := (I + 7) mod N_;
    try
      R := S.Call('delphi_definition', ['path', D + '\UUs.pas', 'line', Primera + I, 'character', 12]);
    except
      on E: Exception do
      begin
        Pon(Rotas, Copy(E.Message, 1, 200));
        Continue;
      end;
    end;
    var J := TJson.De(R);
    AtomicIncrement(Defs);
    if not (J['path'].Algo) then
      Pon(Rotas, Copy(R, 1, 200))
    else if (J['name'].Txt.ToLower <> Format('fun%d', [I])) or not J['text'].Txt.Contains(Format('Fun%d(', [I])) then
      Pon(Falsas, Junta([IntToStr(I), J['line'].Txt, J['name'].Txt, J['text'].Txt]));
  end;
end;

procedure TEditaYPregunta138.Usos(Q: Integer);
var
  R: string;
begin
  var S: TCliente := Cliente_(Format('usos%d', [Q]));
  var I := Q;
  while Segundos < Fin do
  begin
    I := (I + 11) mod N_;
    try
      R := S.Call('delphi_references', ['path', D + '\UUs.pas', 'line', Primera + I, 'character', 12]);
    except
      on E: Exception do
      begin
        Pon(Rotas, Copy(E.Message, 1, 200));
        Continue;
      end;
    end;
    var J := TJson.De(R);
    AtomicIncrement(Refs);
    if not J.Algo then
    begin
      Pon(Rotas, Copy(R, 1, 200));
      Continue;
    end;
    var Otros := Length(Dentro(Dentro(J['rejected'].Lista, 'files'), 'hits'));
    var Si := Length(Dentro(Dentro(J['confirmed'].Lista, 'files'), 'hits'));
    // (sus tres sitios: la declaracion, la cabecera del cuerpo y el uso)
    var Que := Format('%d: confirmados %d, de otro simbolo %d', [I, Si, Otros]);
    if (Otros = 0) and (Si = 3) then
      Continue
    else if Es(R, SN_REFS_SE_MOVIO) then
      Pon(Dichas, Que)
    else
      Pon(Malas, Que);
  end;
end;

procedure TEditaYPregunta138.Mide;
var
  H: IHilo;
  J: TJson;
begin
  D := Jaula + '\P';
  Puerto := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini',
    Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Edita]'#10'Token=%s'#10'Roots=%s'#10,
    [Puerto, TOKEN, Jaula]));
  var Proc := ArrancaHttp(Puerto, nil, '', True);
  // las funciones de la unidad que se edita
  // lo que dura la coincidencia
  // entre dos ediciones: la medida es con una por segundo
  Pausa := 1.0;
  var USA: TArray<string> := ['unit UUs;', '', 'interface', '', 'procedure Usa;', '', 'implementation', '', 'uses', '  UEd;',
    '', 'procedure Usa;', 'begin'] + CadaNumero(0, N_ - 1, function(I: Integer): string
begin
  Result := Format('  Writeln(Fun%d(%d));', [I, I]);
end) + ['end;', '', 'end.', ''];
  Primera := IndexStr('  Writeln(Fun0(0));', USA);
  var C0: TCliente := Cliente_('monta');
  C0.Call('delphi_create', ['kind', 'project-console', 'name', 'Pr', 'dir', D], 120);
  EscribeCrudo(D + '\UEd.pas', AUtf8(string.Join(#13#10, UEditada)));
  EscribeCrudo(D + '\UUs.pas', AUtf8(string.Join(#13#10, USA)));
  var R := C0.Call('delphi_config', ['command', 'add-unit', 'project', D + '\Pr.dproj', 'paths',
    Lista(['UEd.pas', 'UUs.pas'])], 60);
  Check('fixture: las dos unidades, en el proyecto', not Fallo(R), Copy(R, 1, 300));
  // caliente: que lo que se mida sea la coincidencia, no el arranque
  for var X := 0 to 19 do
  begin
    J := TJson.De(C0.Call('delphi_definition', ['path', D + '\UUs.pas', 'line', Primera, 'character', 12], 120));
    if J['name'].Txt = 'Fun0' then
      Break;
  end;
  Check('fixture: de una en una, la definicion de Fun0 es su cabecera en la otra unidad', (J['name'].Txt = 'Fun0') and
    J['text'].Txt.Contains('function Fun0('), Copy(J.Txt, 1, 300));
  Fin := Segundos + LA_SEGUNDOS;
  Falsas := nil;
  Malas := nil;
  Dichas := nil;
  Rotas := nil;
  var Hilos := [EnHilo(procedure
begin
  Editor;
end), EnHilo(procedure
begin
  Pregunta(1);
end), EnHilo(procedure
begin
  Pregunta(3);
end), EnHilo(procedure
begin
  Usos(5);
end)];
  for H in Hilos do
    H.Start;
  for H in Hilos do
    H.Espera(LA_SEGUNDOS + 240);
  Writeln(Format('  (%d ediciones, %d definition con %d falsas, %d references con %d mal sin decirlo y %d que lo dicen)',
    [Ediciones[False], Defs, Length(Falsas), Refs, Length(Malas), Length(Dichas)]));
  Check('E1 definition mientras otro agente edita la unidad: como mucho 2 a una linea que no nombra lo preguntado (ROJO ' +
      'sin el arreglo: un 2,5 %)', (Defs > 100) and (Length(Falsas) <= 2), Dice([Defs, Junta(Copy(Falsas, 0, 6))]));
  Check('E2 references mientras tanto: como mucho 1 sin sus tres sitios o con alguno dado por otro simbolo que no lo ' +
      'diga (LSP-069; ROJO sin la repeticion)', (Refs > 20) and (Length(Malas) <= 1),
    Dice([Refs, Junta(Copy(Malas, 0, 6)), Junta(Copy(Dichas, 0, 6))]));
  Check('E3 (guarda) el editor edito de verdad, sin negativas, y todo se contesto', (Ediciones[False] >= 10) and
    (Ediciones[True] = 0) and (Rotas = nil), Dice([Ediciones[False], Ediciones[True], Junta(Copy(Rotas, 0, 4))]));
end;

initialization
  Apunta('edita_y_pregunta_138', '1.38: un agente edita y otro pregunta', TEditaYPregunta138);

end.
