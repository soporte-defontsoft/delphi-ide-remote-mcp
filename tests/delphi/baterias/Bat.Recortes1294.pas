unit Bat.Recortes1294;

{ 1.29.4: los recortes de riesgo bajo de la revision de mensajes a Hermes (23-nov; filas 9, 10 y 16) que ninguna
  bateria media. Las notas de remote-run (filas 13 y 15) y la frontera de output (P4) las miden test_remoterun y
  test_output_nuevo_1293; los textos, test_catalogo y test_docs_tokens.

    R1 (fila 9) una captura que viaja en linea y se consume (un preview) no lleva inlineImage, inlineBytes ni
       screenshotBytes, y su escala va con 3 decimales: con 15 acabo en el nombre de una tool (ROJO contra la 1.29.3)
    R2 (fila 9, control) con out= el fichero es del agente: screenshotBytes, su tamano, sigue
    R3 (fila 10) dos aciertos de un fichero a menos de 2*context: cada linea UNA vez - lo de entre los dos en el
       after del primero y el before del segundo vacio (ROJO contra la 1.29.3: las repetia)
    R4 (fila 10, control) dos aciertos lejos: before y after enteros
    R5 (fila 16) un solo motivo de ocultos: la nota es su parte sola, sin la cabecera LIST-012 (ROJO contra la
       1.29.3); R6 (control) con dos motivos va la cabecera
    R7 (fila 16) delphi_read: la cabecera corta de las lineas (ROJO contra la 1.29.3)

  De tests\python\test_recortes_1294.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRecortes1294 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRecortes1294.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

procedure TRecortes1294.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, Crlf(ElTexto));
end;

procedure TRecortes1294.Mide;
begin
  Arranca([], 400);
  // fila 9: los campos de una captura
  var Tablas_ := Tablas(Srv);
  Check('fixture: las tablas del disenador listas', Todos(Tablas_, TablaLista),
    Copy(Junta(Tablas_), 1, 400));
  var P := Jaula + '\prev';
  CreaCarpeta(P);
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'dir', P, 'name', 'Prev']);
  var DFM := P + '\UMain.dfm';
  Check('fixture: el proyecto nace', not Fallo(R) and TFile.Exists(DFM), Copy(R, 1, 200));
  var J := TJson.De(Llama('delphi_designer', ['command', 'preview', 'path', DFM, 'maxwidth', 100], 400));
  var Escala := J['inlineScale'].Txt;
  Check('R1 en linea y consumida: sin inlineImage, inlineBytes ni screenshotBytes, y la escala con 3 decimales (ROJO ' +
      'contra la 1.29.3)', J['consumed'].Si and J.Trae('inlineWidth') and not J.Trae('inlineImage') and
    not J.Trae('inlineBytes') and not J.Trae('screenshotBytes') and (Escala <> '') and
    (Length(Escala.Split(['.'])[High(Escala.Split(['.']))]) <= 3), Dice([Copy(J.Txt, 1, 400)]));
  var OUT_ := Jaula + '\cap.png';
  J := TJson.De(Llama('delphi_designer', ['command', 'preview', 'path', DFM, 'maxwidth', 100, 'out', OUT_], 400));
  Check('R2 control: con out= el fichero es del agente y screenshotBytes dice su tamano', TFile.Exists(OUT_) and
    (J['screenshotBytes'].Num = Length(Crudo(OUT_))), Dice([Copy(J.Txt, 1, 400)]));
  // fila 10: el contexto de delphi_search, cada linea una vez
  var S := Jaula + '\busca';
  var ElTexto := string.Join('', CadaNumero(1, 40, function(N: Integer): string
begin
  Result := Format('l%.2d%s'#10, [N, IfThen(MatchStr(IntToStr(N), [IntToStr(10), IntToStr(12), IntToStr(20), IntToStr(28)]),
    ' MARCA', '')]);
end));
  Guarda(S + '\Uno.pas', ElTexto);
  J := TJson.De(Llama('delphi_search', ['root', S, 'query', 'MARCA', 'context', 3]));
  var Hits := J.Hondo(['folders', 'files', 'hits']);
  var PorLinea := PorClave(Hits, 'line');
  var H10 := PorLinea[IntToStr(10)];
  var H12 := PorLinea[IntToStr(12)];
  var H20 := PorLinea[IntToStr(20)];
  var H28 := PorLinea[IntToStr(28)];
  Check('R3 dos aciertos cerca: lo de entre los dos en el after del primero, el before del segundo vacio (ROJO contra ' +
      'la 1.29.3)', Iguales(H10['before'].Textos, ['l07', 'l08', 'l09']) and Iguales(H10['after'].Textos, ['l11']) and
    H12['before'].Vacia and Iguales(H12['after'].Textos, ['l13', 'l14', 'l15']), Juntos(Hits));
  var Vistas: TArray<string> := nil;
  for var H in Hits do
    Vistas := Vistas + H['before'].Textos + [Palabras(H['text'].Txt)[0]] + H['after'].Textos;
  Check('R3 ...y ninguna linea va dos veces en la respuesta', Length(Vistas) = Length(Menos(Vistas, nil)), Junta(Vistas));
  Check('R4 control: dos aciertos lejos, before y after enteros', Iguales(H20['before'].Textos, ['l17', 'l18', 'l19']) and
    Iguales(H20['after'].Textos, ['l21', 'l22', 'l23']) and Iguales(H28['before'].Textos, ['l25', 'l26', 'l27']) and
    Iguales(H28['after'].Textos, ['l29', 'l30', 'l31']), Junta([H20.Txt, H28.Txt]));
  // fila 16: la nota de lo oculto con un solo motivo (el dia de HOY, mc.dia_de_papelera: el recorredor purga al pasar las
  // carpetas de dia de mas de 15 dias -RETENTION_DAYS- y la fija '20261126' desaparecio antes de contarse; run_all del
  // 14-dic-2026, R5 y R6 rojas)
  var O1 := Jaula + '\oculto1';
  Guarda(O1 + '\b.pas', 'zzz'#10);
  Guarda(O1 + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\a.pas', 'zzz'#10);
  J := TJson.De(Llama('delphi_search', ['root', O1, 'query', 'zzz']));
  Check('R5 un solo motivo (la papelera): la nota es su parte sola, LIST-006, sin LIST-012 (ROJO contra la 1.29.3)',
    (J['hidden'].Num = 1) and Abre(J['note'].Txt, SN_HIDDEN_TRASH_FMT) and not Es(J['note'].Txt, SN_HIDDEN_HEAD_FMT), J.Txt);
  var O2 := Jaula + '\oculto2';
  Guarda(O2 + '\b.pas', 'zzz'#10);
  Guarda(O2 + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\a.pas', 'zzz'#10);
  Guarda(O2 + '\Win32\c.pas', 'zzz'#10);
  J := TJson.De(Llama('delphi_search', ['root', O2, 'query', 'zzz']));
  Check('R6 control: con dos motivos va la cabecera LIST-012 y las dos partes', (J['hidden'].Num = 2) and
    Abre(J['note'].Txt, SN_HIDDEN_HEAD_FMT) and Es(J['note'].Txt, SN_HIDDEN_TRASH_FMT) and
    Es(J['note'].Txt, SN_HIDDEN_ARTIFACTS_FMT), J.Txt);
  // fila 16: la cabecera de delphi_read
  R := Llama('delphi_read', ['path', S + '\Uno.pas', 'fromline', 1, 'toline', 2]);
  Check('R7 delphi_read: la cabecera corta (N|text) (ROJO contra la 1.29.3)',
    R.Contains('(N|text: the anchor is the text after the bar)') and not R.Contains('format number|content'), Copy(R, 1, 300));
end;

initialization
  Apunta('recortes_1294', 'recortes de la revision de mensajes 1.29.4 (filas 9, 10 y 16)', TRecortes1294);

end.
