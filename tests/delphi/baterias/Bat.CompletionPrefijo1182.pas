unit Bat.CompletionPrefijo1182;

{ Punto 9 de la 1.18.2 (Hermes): delphi_completion no filtraba por el prefijo
  que hay bajo el cursor. El motor (DelphiLSP) contesta el ambito ENTERO y filtra
  el cliente, como el IDE al teclear; aqui se cortaba a 50 en el orden del motor
  y lo util podia no llegar nunca (medido por Hermes el 13-oct: 1164 candidatos
  con el cursor dentro de Writeln, y Writeln no salia en los 50 primeros). Y el
  tope contaba indices de la lista cruda, los <error> saltados incluidos.

    P1 con el cursor tras "Writ" dentro de Writeln: prefix = Writ, Writeln esta
       y TODOS empiezan por Writ (ROJO en produccion)
    P2 matching dice cuantos casan, y si pasan del tope, truncated y la nota
       de como acotarlos (guarda de forma)
    P3 el control: con el cursor tras un punto (miembros) no hay prefijo y
       contesta igual

  V169 de la 1.23.1 (revisor del protocolo): trigger="." movia la columna al
  punto MAS CERCANO en una ventana de -3..+2 columnas, no al del identificador:
    P6 el cursor en la col 8, sobre TStringList (su punto en la 18): se mueve
       tras el punto, LSP-027 lo dice y contesta miembros, no el ambito entero
       (ROJO: la ventana no llegaba, y salian los miles del ambito global)
    P7 el cursor tras "Cr" de Create (col 21), escribiendo un miembro: NO se
       mueve, prefix = Cr y Create esta (ROJO: lo movia al punto de la 18,
       perdia el prefijo y decia LSP-027 de un cursor que estaba bien)

  De tests\python\test_completion_prefijo_1182.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  DPR = 'program Pref;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  System.SysUtils, ' +
      'System.Classes;'#13#10#13#10'var'#13#10'  L: TStringList;'#13#10#13#10'begin'#13#10'  L := ' +
      'TStringList.Create;'#13#10'  Writeln(''x'');'#13#10'  L.Free;'#13#10'  Zqxv;'#13#10'end.'#13#10;
  LINEA_W = 12;
  LINEA_L = 13;
  LINEA_Z = 14;
  LINEA_C = 11;

type
  TCompletionPrefijo1182 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TCompletionPrefijo1182.Mide;
var
  J: TJson;
begin
  var Skip: string := '';
  // 0-based: "  Writeln('x');"
  // 0-based: "  L.Free;"
  // 0-based: "  Zqxv;" (un nombre que no casa con nada)
  // 0-based: "  L := TStringList.Create;" (TStringList de 7 a 17, el punto en 18)
  Arranca([], 240);
  var D := Jaula + '\Pref';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pref', 'dir', D]);
  var DprLeido := D + '\Pref.dpr';
  EscribeCrudo(DprLeido, #$EF#$BB#$BF + AUtf8(DPR));
  var R := Llama('delphi_completion', ['path', DprLeido, 'line', LINEA_W, 'character', 6], 240);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  if not J.Trae('items') then
  begin
    // (revisor de baterias, 18-oct-2026) sin items salia SIN CHECKS y run_all la daba por buena: unos ajustes del motor
    // inservibles (lo que cambio la 1.20.2) caian justo ahi. Neutra solo sin RAD Studio; con el, roja
    if not InstalacionActiva(Srv).Algo then
      Skip := Format('no hay RAD Studio activo en esta maquina: %s', [Copy(R, 1, 200)])
    else
      Check('P0 la completion contesta con items (hay RAD Studio: sin ellos, el motor no tiene buenos ajustes)', False,
        Copy(R, 1, 300));
  end
  else
  begin
    var Labels := Cada(J.Debe('items').Lista, function(const I: TJson): string
begin
  Result := I['label'].Txt;
end);
    Check('P1 cursor tras "Writ": prefix=Writ, Writeln esta y todos empiezan por Writ', (J['prefix'].Txt = 'Writ') and
      MatchStr('Writeln', Labels) and Todos(Labels, function(const X: string): Boolean
begin
  Result := X.ToLower.StartsWith('writ');
end), Dice([J['prefix'].Txt, Junta(Copy(Labels, 0, 8)), J['total'].Txt]));
    Check('P2 matching dice cuantos casan (y truncated solo si pasan del tope)', J['matching'].EsEntero and
      (J.Debe('matching').Num >= Length(Labels)) and (J['truncated'].Si = (J.Debe('matching').Num > Length(Labels))),
      Dice([J['matching'].Txt, Length(Labels)]));
    R := Llama('delphi_completion', ['path', DprLeido, 'line', LINEA_L, 'character', 4, 'trigger', '.'], 240);
    try
      J := TJson.Cargado(R);
    except
      J := TJson.De('{}');
    end;
    // (un control vale en los dos: produccion no tenia 'truncated' y sus 50 primeros no llegaban a Free; aqui, que contesta
    // miembros sin prefijo)
    Check('P3 control: tras un punto (miembros) no hay prefijo y contesta miembros', not J.Trae('prefix') and
      (Length(J['items'].Lista) > 0) and (J['total'].Num > 0), Copy(R, 1, 300));
    // M8 del revisor de cierre: el tope nunca se ejercitaba. Los miembros de un TStringList (los suyos, TStrings, TPersistent,
    // TObject) pasan de el: truncated y su nota (LSP-042), y total cuenta lo que no se ensena
    Check('P4 los miembros de TStringList pasan del tope: truncated, total > items y la nota LSP-042', J['truncated'].Si and
      (J['total'].Num > Length(J['items'].Lista)) and Es(R, SN_COMPLETION_RECORTE_FMT),
      Dice([J['truncated'].Txt, J['total'].Txt, Length(J['items'].Lista)]));
    // 1.21.4: con prefijo y ninguno que empiece por el, la nota LSP-049 (Luna, 20-oct-2026: items=[] sin decir por que costaba
    // un turno)
    R := Llama('delphi_completion', ['path', DprLeido, 'line', LINEA_Z, 'character', 6], 240);
    J := TJson.De(R);
    Check('P5 prefijo que no casa con nada: matching 0, items vacio y la nota LSP-049', (J['prefix'].Txt = 'Zqxv') and
      (J['matching'].Num = 0) and J['items'].Vacia and Es(R, SN_COMPLETION_NINGUNO_FMT), Copy(R, 1, 300));
    // V169: el punto es el del identificador bajo el cursor, no el mas cercano
    R := Llama('delphi_completion', ['path', DprLeido, 'line', LINEA_C, 'character', 8, 'trigger', '.'], 240);
    J := TJson.De(R);
    Check('P6 (V169) sobre TStringList, su punto 10 columnas despues: movido tras el punto (LSP-027), miembros',
      Es(R, SN_COMPLETION_SNAPPED_FMT) and not J.Trae('prefix') and (0 < J['total'].Num) and (J['total'].Num < 1000),
      Copy(R, 1, 300));
    R := Llama('delphi_completion', ['path', DprLeido, 'line', LINEA_C, 'character', 21, 'trigger', '.'], 240);
    J := TJson.De(R);
    Labels := J.TextosDe(['items', 'label']);
    Check('P7 (V169) tras "Cr" de Create, escribiendo un miembro: no se mueve, prefix=Cr y Create esta',
      not Es(R, SN_COMPLETION_SNAPPED_FMT) and (J['prefix'].Txt = 'Cr') and MatchStr('Create', Labels), Copy(R, 1, 300));
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('completion_prefijo_1182', 'delphi_completion filtra por el prefijo 1182 (punto 9)', TCompletionPrefijo1182);

end.
