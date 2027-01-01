unit Bat.PorQueSinVerificar138;

{ 1.38 (R2, R6): por que references deja algo sin verificar, y por que se niega el rename.

  "unverified" no decia el motivo: ni que el motor no contesta nada ahi (un IFDEF que este build se salta), ni que la
  unidad no la compila ningun proyecto, que es cuando el motor no resuelve casi nada (medido el 22-dic-2026: 6 de 6
  simbolos de una unidad suelta sin renombrar, y el aviso LSP-021 solo lo daba delphi_definition).

    P1 una unidad SUELTA: references y rename llevan LSP-021 (ROJO en la 1.37)
    P2 en un proyecto, un uso en una rutina dentro de un IFDEF que no se compila: LSP-060, y no LSP-021 (ROJO: sin motivo)
    P3 (guarda) sin nada sin verificar: ninguna de las dos notas

  De tests\python\test_por_que_sin_verificar_138.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  UNIDAD = '''
    unit %s;
    interface
    type
      TCosa = class
        FNum: Integer;
        procedure Pon;
      end;
    function Doble(A: Integer): Integer;
    function Medio(A: Integer): Integer;
    implementation
    function Doble(A: Integer): Integer;
    begin
      Result := A * 2;
    end;
    function Medio(A: Integer): Integer;
    begin
      Result := A div 2;
    end;
    procedure TCosa.Pon;
    begin
      FNum := Doble(Medio(3));
    end;
    {$IFDEF ESTO_NO_ESTA}
    procedure NoSeCompila;
    begin
      Doble(4);
    end;
    {$ENDIF}
    end.

    ''';

type
  TPorQueSinVerificar138 = class(TPrueba)
  strict private
    Lineas_: TArray<string>;
    F: string;
    function En(const F: string; const ElTexto: string; const Nombre: string): TJson;
    procedure DelParametro(out ASale1: TJson; out ASale2: TArray<string>; N: Integer; C: Integer);
  public
    procedure Mide; override;
  end;

function TPorQueSinVerificar138.En(const F: string; const ElTexto: string; const Nombre: string): TJson;
begin
  var N := IndiceDe(Lineas_, function(const L: string): Boolean
begin
  Result := L.Contains(ElTexto);
end);
  Exit(TJson.De(EnJson(Obj(['path', F, 'line', N, 'character', Lineas_[N].IndexOf(Nombre) + 1]))));
end;

procedure TPorQueSinVerificar138.DelParametro(out ASale1: TJson; out ASale2: TArray<string>; N: Integer; C: Integer);
begin
  var J := TJson.De(Llama('delphi_references', ['path', F, 'line', N, 'character', C], 300));
  ASale1 := J;
  ASale2 := Cada(Dentro(Dentro(J['confirmed'].Lista, 'files'), 'hits'), function(const H: TJson): string
begin
  Result := H.Debe('text').Txt.Trim;
end);
end;

procedure TPorQueSinVerificar138.Mide;
var
  Conf: TArray<string>;
begin
  var D := Jaula + '\P';
  CreaCarpeta(Jaula + '\suelta');
  Arranca([], 300);
  Lineas_ := UNIDAD.Split([#10]);
  var Suelta := Jaula + '\suelta\USola.pas';
  EscribeCrudo(Suelta, AUtf8(Format(UNIDAD, ['USola']).Replace(#10, #13#10)));
  var R: string;
  var Sin: TArray<string> := nil;
  for var Cual in ['Doble', 'TCosa'] do
  begin
    R := Llama('delphi_references', Con(En(Suelta, IfThen(Cual = 'Doble', 'function Doble', 'TCosa = class'), Cual), []), 200);
    if Es(R, SR_REFS_NO_DEFINITION_FMT) or TJson.De(R)['unverified'].Algo then
      Sin := Sin + [R];
  end;
  Check('P1 (fixture) en una unidad suelta el motor deja algo sin resolver', Sin <> nil, Copy(R, 1, 400));
  Check('P1 references dice que ningun proyecto la compila: LSP-021 (ROJO en la 1.37)', (Sin <> nil) and Todos(Sin, function(const X: string): Boolean
begin
  Result := Es(X, SN_LSP_NO_SETTINGS_WARNING);
end),
    Copy(Junta(Sin), 1, 600));
  R := Llama('delphi_rename_symbol', Con(En(Suelta, 'function Doble', 'Doble'), ['newname', 'Duplo']), 200);
  Check('P1 ...y el rename negado tambien (ROJO)', TJson.De(R)['applicable'].No and Es(R, SN_LSP_NO_SETTINGS_WARNING),
    Copy(R, 1, 700));
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PM', 'dir', D], 120);
  F := D + '\UDentro.pas';
  EscribeCrudo(F, AUtf8(Format(UNIDAD, ['UDentro']).Replace(#10, #13#10)));
  Llama('delphi_config', ['command', 'add-unit', 'project', D + '\PM.dproj', 'path', 'UDentro.pas'], 60);
  R := Llama('delphi_references', Con(En(F, 'function Doble', 'Doble'), []), 300);
  var J := TJson.De(R);
  var Sueltas := Cada(Dentro(Dentro(J['unverified'].Lista, 'files'), 'hits'), function(const H: TJson): string
begin
  Result := H.Debe('line').Txt;
end);
  var Nota := J['unresolvedNote'];
  Check('P2 un uso en un IFDEF que no se compila: sin verificar, con LSP-060 y cuantos (ROJO)',
    Iguales(Sueltas, [IntToStr(IndexStr('  Doble(4);', Lineas_) + 1)]) and Es(Nota.Txt, SN_REFS_SIN_RESOLVER_FMT) and
    Nota.Trae(' 1 of ') and not Es(Nota.Txt, SN_LSP_NO_SETTINGS_WARNING), Dice([Junta(Sueltas), Nota.Txt, Copy(R, 1, 300)]));
  R := Llama('delphi_rename_symbol', Con(En(F, 'function Doble', 'Doble'), ['newname', 'Duplo']), 300);
  Check('P2 ...y el rename negado lo dice con su RENAME-018', Es(R, SR_RENAME_UNVERIFIED_FMT) and
    Es(R, SN_REFS_SIN_RESOLVER_FMT) and not Es(R, SN_LSP_NO_SETTINGS_WARNING), Copy(R, 1, 700));
  R := Llama('delphi_references', Con(En(F, 'function Medio', 'Medio'), []), 300);
  J := TJson.De(R);
  Check('P3 (guarda) sin nada sin verificar, ninguna nota', J['unverified'].Vacia and
    not J.Trae('unresolvedNote'), Copy(R, 1, 400));
  // P4: un parametro senalado en la cabecera de su rutina (la corta de Hermes sobre la r4 de la 1.38): desde su
  // implementacion, desde su declaracion y desde un uso, la misma respuesta: las dos cabeceras y el uso
  var Medio := IndicesDe(Lineas_, function(const L: string): Boolean
begin
  Result := L.StartsWith('function Medio(');
end);
  var Esperado: TArray<string> := [Lineas_[Medio[0]].Trim, Lineas_[Medio[1]].Trim, 'Result := A div 2;'];
  var LosDonde1: TArray<string> := ['su implementacion', 'su declaracion', 'un uso'];
  var LosN1: TArray<Integer> := [Medio[1], Medio[0], IndexStr('  Result := A div 2;', Lineas_)];
  var LosC1: TArray<Integer> := [Lineas_[Medio[1]].IndexOf('A: '), Lineas_[Medio[0]].IndexOf('A: '),
    Lineas_[IndexStr('  Result := A div 2;', Lineas_)].IndexOf('A div')];
  for var N1 := 0 to 2 do
  begin
    var Donde := LosDonde1[N1];
    var N := LosN1[N1];
    var C := LosC1[N1];
    DelParametro(J, Conf, N, C);
    Check(Format('P4 references de un parametro desde %s: las dos cabeceras y su uso (ROJO: LSP-003, o la declaracion "otra")',
      [Donde]), Iguales(Conf, Esperado) and J['unverified'].Vacia, Dice([Junta(Conf), Copy(J.Txt, 1, 900)]));
  end;
  var Otros := Ordena(Cada(LosQue(Dentro(Dentro(J['rejected'].Lista, 'files'), 'hits'), function(const H: TJson): Boolean
begin
  Result := H.Debe('text').Txt.Trim.StartsWith('function ');
end), function(const H: TJson): string
begin
  Result := H.Debe('text').Txt.Trim;
end));
  Check('P4 ...y las cabeceras de otra rutina con un A son su parametro, no este', (Length(Otros) = 2) and
    Todos(Otros, function(const X: string): Boolean
begin
  Result := X.StartsWith('function Doble(A');
end), Junta(Otros));
  // (hasta la r13 de la 1.38 era un limite apuntado: RENAME-017 por la cabecera de la implementacion de la OTRA rutina, que el
  // motor resuelve a si misma y de la que el compilador no apunta nada. Sus usos, que el compilador da por otro simbolo, dicen
  // que ahi se declara ese otro)
  R := Llama('delphi_rename_symbol', ['path', F, 'line', Medio[0], 'character', Lineas_[Medio[0]].IndexOf('A: '), 'newname',
    'Cuanto', 'mode', 'apply'], 300);
  J := TJson.De(R);
  var Hoy := TalCual(F);
  Check('P4c renombrar un parametro que otra rutina del proyecto tambien tiene: cambia el suyo (dos cabeceras y su ' +
      'uso), el de la otra se queda, y compila (ROJO en la r13: RENAME-017)', J['applied'].Si and
    (Veces('function Medio(Cuanto: Integer)', Hoy) = 2) and Hoy.Contains('Result := Cuanto div 2;') and
    (Veces('function Doble(A: Integer)', Hoy) = 2) and Hoy.Contains('Result := A * 2;') and
    ConstruyeBien(Srv, D + '\PM.dproj'), Copy(R, 1, 900));
  var U := D + '\UUnico.pas';
  EscribeCrudo(U, 'unit UUnico;'#13#10'interface'#13#10'function Triple(Cantidad: Integer): ' +
      'Integer;'#13#10'implementation'#13#10'function Triple(Cantidad: Integer): Integer;'#13#10'begin'#13#10'  Result ' +
      ':= Cantidad * 3;'#13#10'end;'#13#10'end.'#13#10);
  Llama('delphi_config', ['command', 'add-unit', 'project', D + '\PM.dproj', 'path', 'UUnico.pas'], 60);
  R := Llama('delphi_rename_symbol', ['path', U, 'line', 2, 'character', 16, 'newname', 'Veces', 'mode', 'apply'], 300);
  J := TJson.De(R);
  Hoy := TalCual(U);
  Check('P4c ...y uno con un nombre suyo, desde su declaracion: las dos cabeceras y el uso, y compila (ROJO: LSP-003, ' +
      'no se podia)', J['applied'].Si and (Veces('function Triple(Veces: Integer): Integer;', Hoy) = 2) and
    Hoy.Contains('Result := Veces * 3;') and ConstruyeBien(Srv, D + '\PM.dproj'),
    Copy(R, 1, 900));
  // P4b: el campo privado de una clase y el parametro de un metodo suyo con su nombre (Haiku sobre la r5 de la 1.38)
  var G := D + '\UPriv.pas';
  var Priv := '''
    unit UPriv;
    interface
    type
      TP = class
      private
        Nivel: Integer;
      public
        function Calc(Nivel: Integer): Integer;
      end;
    implementation
    function TP.Calc(Nivel: Integer): Integer;
    begin
      Result := Nivel * 2;
    end;
    end.

    ''';
  EscribeCrudo(G, AUtf8(Priv.Replace(#10, #13#10)));
  Llama('delphi_config', ['command', 'add-unit', 'project', D + '\PM.dproj', 'path', 'UPriv.pas'], 60);
  var LP := Priv.Split([#10]);
  R := Llama('delphi_references', ['path', G, 'line', 5, 'character', 4], 300);
  J := TJson.De(R);
  Conf := Cada(Dentro(Dentro(J['confirmed'].Lista, 'files'), 'hits'), function(const H: TJson): string
begin
  Result := H.Debe('text').Txt.Trim;
end);
  Check('P4b references del campo: solo su declaracion; las cabeceras con su parametro, aparte (ROJO: "confirmed" las ' +
      'dos cabeceras)', Iguales(Conf, ['Nivel: Integer;']), Dice([Junta(Conf), Copy(R, 1, 1200)]));
  var DLeido := TJson.De(Llama('delphi_definition', ['path', G, 'line', 10, 'character', LP[10].IndexOf('Nivel')], 120));
  Check('P4b ...y delphi_definition del parametro en su cabecera es ella, no el campo (ROJO: la linea del campo)',
    DLeido['line'].Num = 11, DLeido.Txt);
  // P5: diagnostics de una unidad que su "project" ni lista ni busca (el completo de Hermes sobre la r4 de la 1.38)
  for var C in ['libre', 'buscada'] do
  begin
    CreaCarpeta(D + '\' + C);
    EscribeCrudo(D + '\' + C + '\' + Format('U%s.pas', [C]),
      AUtf8(Format('unit U%s;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, [C])));
  end;
  Llama('delphi_config', ['command', 'add-searchpath', 'project', D + '\PM.dproj', 'path', 'buscada'], 60);
  var Jl := TJson.De(Llama('delphi_diagnostics', ['path', D + '\libre\Ulibre.pas'], 200));
  var Jb := TJson.De(Llama('delphi_diagnostics', ['path', D + '\buscada\Ubuscada.pas'], 200));
  var Jd := TJson.De(Llama('delphi_diagnostics', ['path', F], 200));
  Check('P5 una unidad suelta bajo un proyecto: dice con cual se juzgo y que solo es el mas cercano (ROJO: sin decirlo)',
    Jl['project'].Txt.Contains('PM.dproj') and Es(Jl['projectNote'].Txt, SN_DIAG_PROYECTO_CERCANO), Jl.Txt);
  Check('P5 (guarda) la que lista, y la que busca por su carpeta: sin nota',
    Todos([Jb.Txt, Jd.Txt], function(const X: string): Boolean
begin
  Result := (TJson.De(X)['project'].Txt).Contains('PM.dproj') and not X.Contains('projectNote');
end), Dice([Jb.Txt, Jd.Txt]));
end;

initialization
  Apunta('por_que_sin_verificar_138', '1.38: por que algo queda sin verificar', TPorQueSinVerificar138);

end.
