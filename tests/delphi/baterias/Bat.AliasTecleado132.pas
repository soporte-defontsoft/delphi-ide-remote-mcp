unit Bat.AliasTecleado132;

{ 1.32 (S1 y S2 del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl, 5-dic-2026): una negativa nombra el
  parametro como lo TECLEO el agente, y uno obligatorio con alias se dice con sus otros nombres.

  Pasada la puerta, un alias ya es el nombre declarado (Lsp.PuertaDeLaLlamada.ApplyArgAliases) y nadie sabia que el
  agente habia escrito otro: delphi_paserver command=profiles name=x contestaba PAS-051 '"profile" does not go with',
  y SYS-019 decia de root (sin "required" desde C2 de la 1.29.4) que tools/list lo nombraba ahi y mandaba a reconectar.
  Lo apunta Lsp.AliasDeLaLlamada y lo leen el binder (SYS-046, SYS-016) y Lsp.Guard.ParametroQueNoVa.

    T1 (S1) delphi_list sin root: SYS-046 con root y sus alias (path, dir), sin mandar a reconectar
    T2 (S1) delphi_search sin root / sin query: SYS-046 con (or "path") / (or "text")
    T3 (S2) delphi_paserver command=profiles name=x: PAS-051 nombra "name" y dice que se lee como "profile"
    T4 (S2, otro llamador) delphi_list dirs=true filter=*.pas: nombra "filter", no "pattern"
    T5 (gemelo de S2 en el binder) delphi_read from=abc: SYS-016 nombra "from" y como se leyo
    T6 control: con los nombres declarados, las mismas negativas sin nota y con el declarado
    T7 control: lo de una llamada con alias no se queda para la siguiente (la nota no sale en otra)
    T8 control: un obligatorio SIN alias sigue en SYS-019 (delphi_read sin path)
    T9 (1.31.1, revisor del paisaje) las negativas de RANGO dicen el alias: delphi_read endline+limit (READ-012), tail
       con maxlines (READ-013), un rango al reves (endline), startline pasado el final; delphi_edit con endline pasado
       el final, al reves, sin ancla y con un bloque; delphi_textedit sin ancla. Y delphi_textedit create con endline,
       que lo para antes EDIT-115 (ya lo decia: la de Lsp.TextEdit es la segunda barrera)
    T10 control: las mismas negativas con los nombres declarados, sin nota
    T11 (completo de Hermes de la 1.31.1) SYS-015 lista cada valido con sus otros nombres: fromline (or from, ...)

  ROJAS contra la 1.31.0: T1-T5, T9, T11.

  De tests\python\test_alias_tecleado_132.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LEIDO = 'is read as';

type
  TAliasTecleado132 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TAliasTecleado132.Mide;
begin
  var UNO := Jaula + '\Uno.pas';
  Escribe(UNO, Crlf('''
    unit Uno;

    interface

    implementation

    end.

    '''));
  Arranca;
  var R := Llama('delphi_list', ['pattern', '*.pas']);
  Check('T1 delphi_list sin root: SYS-046 nombra root con sus alias y no manda a reconectar',
    Abre(R, SR_SYS_MISSING_ALIAS_PARAM_FMT) and R.Contains('"root" (or "path", "dir")') and not R.Contains('reconnect'),
    Copy(R, 1, 300));
  var R1 := Llama('delphi_search', ['query', 'x']);
  var R2 := Llama('delphi_search', ['root', Jaula]);
  Check('T2 delphi_search sin root / sin query: SYS-046 con (or "path") / (or "text")',
    Abre(R1, SR_SYS_MISSING_ALIAS_PARAM_FMT) and R1.Contains('"root" (or "path")') and
    Abre(R2, SR_SYS_MISSING_ALIAS_PARAM_FMT) and R2.Contains('"query" (or "text")'),
    Dice([Copy(R1, 1, 200), Copy(R2, 1, 200)]));
  R := Llama('delphi_paserver', ['command', 'profiles', 'name', 'x']);
  Check('T3 paserver command=profiles name=x: PAS-051 nombra "name" y como se leyo, no "profile" a secas',
    Abre(R, SR_PASERVER_NO_VA_CON_COMANDO_FMT) and R.Contains('"name" does not go with') and
    R.Contains('("name" is read as "profile" here.)') and not R.Contains('"profile" does not go'), Copy(R, 1, 400));
  R := Llama('delphi_list', ['root', Jaula, 'dirs', True, 'filter', '*.pas']);
  Check('T4 delphi_list dirs=true filter=*.pas: la negativa nombra "filter" y como se leyo', Rechazado(R) and
    R.Contains('"filter"') and R.Contains('("filter" is read as "pattern" here.)') and not R.Contains('"pattern" does not go'),
    Copy(R, 1, 400));
  R := Llama('delphi_read', ['path', UNO, 'from', 'abc']);
  Check('T5 delphi_read from=abc: SYS-016 nombra "from" y como se leyo', Abre(R, SR_SYS_PARAM_VALUE_FMT) and
    R.Contains('Parameter "from"') and R.Contains('("from" is read as "fromline" here.)'), Copy(R, 1, 300));
  // con los nombres declarados: lo de siempre, sin nota (y, tras T5, sin nada de la llamada anterior: T7)
  var A := Llama('delphi_read', ['path', UNO, 'fromline', 'abc']);
  var B := Llama('delphi_paserver', ['command', 'profiles', 'profile', 'x']);
  var C := Llama('delphi_list', ['root', Jaula, 'dirs', True, 'pattern', '*.pas']);
  Check('T6 control: con los nombres declarados, las mismas negativas nombran el declarado y sin nota',
    Abre(A, SR_SYS_PARAM_VALUE_FMT) and A.Contains('Parameter "fromline"') and B.Contains('"profile" does not go with') and
    C.Contains('"pattern"') and Todos([A, B, C], function(const X: string): Boolean
begin
  Result := not X.Contains(LEIDO);
end), Dice([Copy(A, 1, 150), Copy(B, 1, 150), Copy(C, 1, 150)]));
  Llama('delphi_read', ['path', UNO, 'from', 'abc']);
  var D := Llama('delphi_read', ['path', UNO, 'fromline', -1]);
  Check('T7 control: la nota de una llamada con alias no sale en la siguiente', Abre(D, SR_SYS_PARAM_VALUE_FMT) and
    D.Contains('Parameter "fromline"') and not D.Contains(LEIDO), Copy(D, 1, 200));
  R := Llama('delphi_read', ['fromline', 1]);
  Check('T8 control: un obligatorio sin alias sigue en SYS-019 (delphi_read sin path)', Abre(R, SR_SYS_MISSING_PARAM_FMT) and
    R.Contains('"path"'), Copy(R, 1, 200));
  // T9/T10: las negativas de rango, con alias y con el nombre declarado (las mismas llamadas)
  var Nuevo := Jaula + '\nuevo.txt';
  var TXT := Jaula + '\tres.txt';
  Escribe(TXT, Crlf('''
    a
    b
    c

    '''));
  // (revisor de baterias de la 1.31.1: las de rango que T9 no recorria) (delete + atline sin old borra UNA linea en blanco;
  // con toline, un rango sin ancla: la negativa) la toma antes ParametroQueNoVa (EDIT-115); la de Lsp.TextEdit
  // (RANGE_WRONG_MODE) es la segunda barrera
  var ComoEstaban: TArray<string> := [Crudo(UNO), Crudo(TXT)];
  var LosNombre1: TArray<string> := ['delphi_read limit+toline', 'delphi_read tail+limit', 'delphi_read rango al reves',
    'delphi_edit toline pasado el final', 'delphi_edit rango al reves', 'delphi_read desde mas alla del final',
    'delphi_edit rango sin ancla', 'delphi_textedit rango sin ancla', 'delphi_edit bloque con rango',
    'delphi_textedit create con toline'];
  var LosTool1: TArray<string> := ['delphi_read', 'delphi_read', 'delphi_read', 'delphi_edit', 'delphi_edit', 'delphi_read',
    'delphi_edit', 'delphi_textedit', 'delphi_edit', 'delphi_textedit'];
  var LosArgs1: TArray<TJson> := [Dic(['path', UNO, 'limit', 3]), Dic(['path', UNO, 'tail', 2]),
    Dic(['path', UNO, 'fromline', 4]), Dic(['path', UNO, 'old', 'unit Uno;', 'new', 'unit Uno;']),
    Dic(['path', UNO, 'old', 'end.', 'delete', True]), Dic(['path', UNO]), Dic(['path', UNO, 'delete', True, 'atline', 2]),
    Dic(['path', TXT, 'delete', True, 'atline', 1]), Dic(['path', UNO, 'old', 'interface'#10#10'implementation', 'new', 'x']),
    Dic(['path', Nuevo, 'create', True, 'content', 'x'])];
  var LosLaReal1: TArray<string> := ['toline', 'limit', 'toline', 'toline', 'toline', 'fromline', 'toline', 'toline', 'toline',
    'toline'];
  var LosAlias1: TArray<string> := ['endline', 'maxlines', 'endline', 'endline', 'endline', 'startline', 'endline', 'endline',
    'endline', 'endline'];
  var LosValor1: TArray<Integer> := [5, 3, 2, 99, 2, 99, 3, 2, 6, 2];
  var LosClave1: TArray<string> := [SR_READ_LIMIT_Y_TOLINE, SR_READ_TAIL_SOLO, SR_READ_RANGE_FMT, SR_RANGE_BEYOND_FMT,
    SR_RANGE_BACKWARDS_FMT, SR_EDIT_DESDE_MAS_ALLA_FINAL_FMT, SR_EDIT_RANGO_SIN_OLD, SR_EDIT_RANGO_SIN_OLD,
    SR_RANGE_WITH_BLOCK, SR_EDIT_NO_VA_CON_MODO_FMT];
  for var N1 := 0 to 9 do
  begin
    var Nombre := LosNombre1[N1];
    var Tool := LosTool1[N1];
    var Args := LosArgs1[N1];
    var LaReal := LosLaReal1[N1];
    var Alias := LosAlias1[N1];
    var Valor := LosValor1[N1];
    var Clave := LosClave1[N1];
    var ConAlias := Srv.Call(Tool, Con(Args, [Alias, Valor]));
    var SinAlias := Srv.Call(Tool, Con(Args, [LaReal, Valor]));
    Check(Format('T9 %s con %s: la negativa dice como se leyo', [Nombre, Alias]), Abre(ConAlias, Clave) and
      ConAlias.Contains(Format('("%s" is read as "%s" here.)', [Alias, LaReal])), Copy(ConAlias, 1, 300));
    Check(Format('T10 control %s con %s: la misma negativa, sin nota', [Nombre, LaReal]), Abre(SinAlias, Clave) and
      not SinAlias.Contains(LEIDO), Copy(SinAlias, 1, 300));
  end;
  Check('T9 control: nada se escribio (el create negado no creo nada; Uno.pas y tres.txt como estaban)', not Existe(Nuevo) and
    Iguales([Crudo(UNO), Crudo(TXT)], ComoEstaban), Dice([Nuevo, Copy(TalCual(UNO), 1, 100)]));
  R := Llama('delphi_read', ['path', UNO, 'zzparam', 1]);
  Check('T11 SYS-015 lista cada valido con sus alias, de la tabla de la puerta (fromline, toline, limit)',
    Abre(R, SR_SYS_UNKNOWN_PARAM_FMT) and R.Contains('fromline (or from, startline, offset)') and
    R.Contains('toline (or to, endline)') and R.Contains('limit (or maxlines)') and R.Contains('path,'), Copy(R, 1, 500));
end;

initialization
  Apunta('alias_tecleado_132', 'la negativa nombra el parametro como lo tecleo el agente 1.32 (S1, S2)', TAliasTecleado132);

end.
