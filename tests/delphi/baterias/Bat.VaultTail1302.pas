unit Bat.VaultTail1302;

{ vault_read lee el final de una nota con tail, como delphi_read (1.31.0).

  Medido el 3-dic-2026 en el state.db de Hermes: 7 SYS-015 "Unknown parameter tail" en vault_read, pidiendo las
  ultimas lineas de una nota de log. delphi_read tiene tail desde la 1.29.3 (por lo mismo); las dos hermanas
  prometian cosas distintas. La regla del final es UNA (PrimeraDelFinal, Lsp.Lineas) y la leen las dos.

    T1 tail=3 de una nota de 10 lineas: las lineas 8, 9 y 10, numeradas, y ninguna antes (ROJO contra 1.30.1: SYS-015)
    T2 tail mayor que la nota: la nota entera
    T3 tail con offset o con limit: VAULT-044, sin leer nada
    T4 (guarda) delphi_read tail=3 del mismo fichero da las mismas tres lineas
    T5 (guarda) offset/limit siguen como estaban
    T6 (1.31, revisor del paisaje) un tail que no cabe en una respuesta: las ULTIMAS que caben, hasta el final, y
       VAULT-045 lo dice (delphi_read lo hace por lineas, READ-014). ROJO contra la 1.31.0 de antes del revisor

  De tests\python\test_vault_tail_1302.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TVaultTail1302 = class(TPrueba)
  strict private
    function Numeros(const T: string): TArray<string>;
  public
    procedure Mide; override;
  end;

{ Los numeros de linea que trae una respuesta numerada (N|texto). }
function TVaultTail1302.Numeros(const T: string): TArray<string>;
begin
  Result := Cada(Todas(T, '(?m)' + '^\s*(\d+)\|linea'), function(N: string): string
begin
  Result := IntToStr(StrToInt(N));
end);
end;

function IntATexto(I: Integer): string;
begin
  Result := IntToStr(I);
end;

procedure TVaultTail1302.Mide;
begin
  var Vault := Base + '\vault';
  var Work := Base + '\work';
  for var D in [Vault, Vault + '\log', Work] do
    CreaCarpeta(D);
  Escribe(Vault + '\MEMORY.md', Crlf('''
    # MEMORY

    - indice

    '''));
  var Nota := Vault + '\log\diario.md';
  // la misma nota, en la raiz: el vault no se lee con delphi_read (VAULT-002)
  var Copia := Work + '\diario.md';
  for var P in [Nota, Copia] do
  begin
    Escribe(P, string.Join('', CadaNumero(1, 10, function(I: Integer): string
begin
  Result := Format('linea %.2d'#13#10, [I]);
end)));
  end;
  // T6: 200 lineas de ~1 KB, mas de lo que cabe en una respuesta (MAX_READ_CHARS = 70.000)
  Escribe(Vault + '\log\largo.md', string.Join('', CadaNumero(1, 200, function(I: Integer): string
begin
  Result := Format('linea %.3d %s'#13#10, [I, StringOfChar('x', 1000)]);
end)));
  Arranca(['DELPHI_MCP_ROOTS=' + Work, 'DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=1']);
  var R := Llama('vault_read', ['path', 'log/diario.md', 'tail', 3]);
  Check('T1 tail=3: las tres ultimas lineas, numeradas, y ninguna antes', not Fallo(R) and
    Iguales(Numeros(R), [IntToStr(8), IntToStr(9), IntToStr(10)]), Copy(R, 1, 300));
  R := Llama('vault_read', ['path', 'log/diario.md', 'tail', 50]);
  Check('T2 tail mayor que la nota: la nota entera', Iguales(Numeros(R), CadaNumero(1, 10, IntATexto)), Copy(R, 1, 300));
  var R1 := Llama('vault_read', ['path', 'log/diario.md', 'tail', 3, 'offset', 2]);
  var R2 := Llama('vault_read', ['path', 'log/diario.md', 'tail', 3, 'limit', 2]);
  Check('T3 tail con offset o con limit: VAULT-044 y nada leido', Todos([R1, R2], function(const X: string): Boolean
begin
  Result := Rechazado(X) and Es(X, SR_VAULT_TAIL_SOLO) and (Numeros(X) = nil);
end), Copy(R1, 1, 160) + ' | ' + Copy(R2, 1, 160));
  var R3 := Llama('vault_read', ['limit', 2]);
  var R4 := Llama('vault_read', ['tail', 2]);
  Check('T3b limit o tail SIN path: VAULT-046 y nada leido (ROJO contra la r14: se ignoraban y llegaban las reglas enteras)',
    Todos([R3, R4], function(const X: string): Boolean
begin
  Result := Rechazado(X) and Es(X, SR_VAULT_TROZO_SIN_PATH) and not Es(X, SN_VAULT_BOOTSTRAP);
end), Copy(R3, 1, 160) + ' | ' + Copy(R4, 1, 160));
  R := Llama('vault_read', []);
  Check('T3c (guarda) sin path y sin nada mas: las reglas, como siempre', Es(R, SN_VAULT_BOOTSTRAP) and not Fallo(R),
    Copy(R, 1, 160));
  R := Llama('vault_read', ['offset', 1]);
  Check('T3d sin path con offset=1 ("1 = beginning"): es el principio, las reglas, como sin el (rev8 de la 1.38: ROJO ' +
      'contra el commit 4b7a3a75, VAULT-046)', Es(R, SN_VAULT_BOOTSTRAP) and not Fallo(R), Copy(R, 1, 160));
  R := Llama('delphi_read', ['path', Copia, 'tail', 3]);
  Check('T4 (guarda) delphi_read tail=3 de la misma nota da las mismas tres',
    Iguales(Numeros(R), [IntToStr(8), IntToStr(9), IntToStr(10)]), Copy(R, 1, 300));
  R := Llama('vault_read', ['path', 'log/diario.md', 'offset', 4, 'limit', 2]);
  Check('T5 (guarda) offset/limit como siempre', Iguales(Numeros(R), [IntToStr(4), IntToStr(5)]), Copy(R, 1, 300));
  R := Llama('vault_read', ['path', 'log/largo.md', 'tail', 150]);
  var N := Numeros(R);
  Check('T6 tail=150 de lineas de 1 KB (no caben): las ULTIMAS que caben, seguidas hasta la 200 (ROJO contra la 1.31.0 ' +
      'de antes del revisor: salian las primeras del tramo, 51.., y se perdia el final)', (N <> nil) and
    (N[High(N)] = '200') and Iguales(N, CadaNumero(StrToInt(N[0]), 200, IntATexto)) and (Length(N) < 150),
    Dice([Junta(Copy(N, 0, 3)), Junta(Copy(N, Length(N) - 3, 3)), Length(N)]));
  Check('T6 ...y VAULT-045 lo dice', Es(R, SN_VAULT_TAIL_CORTADO_FMT), Cola(R, 300));
end;

initialization
  Apunta('vault_tail_1302', '1.31.0: vault_read tail, el final de una nota como delphi_read', TVaultTail1302);

end.
