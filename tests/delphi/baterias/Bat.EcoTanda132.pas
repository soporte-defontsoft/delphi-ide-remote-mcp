unit Bat.EcoTanda132;

{ 1.32 (S4 del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl, 5-dic-2026): el eco de cada entrada de un
  lote "edits" se cita del fichero FINAL, y una entrada de varias lineas dice hasta cual escribio.

  EDIT-028 citaba cada entrada al aplicarla: si una entrada de despues anadia lineas por encima, el eco de la de antes
  decia la linea de entonces ("17|..." donde delphi_read daba la 16), y una entrada de varias lineas (un bloque, un
  rango con toline) solo ensenaba la primera. La descripcion promete "the REAL lines read back from disk: use them as
  evidence". El lote es UNO para delphi_edit y delphi_textedit (Lsp.Patch.AplicaTanda).

    E1 textedit: la entrada 1 (linea 10) y la 2, que mete 3 lineas en la 2: el eco de la 1 es su linea FINAL (13)
    E2 ...y la 2 dice su primera linea y hasta cual escribio (3, through line 5)
    E3 ...y delphi_read de esas lineas dice lo mismo que los ecos (la prueba de que el eco es el del disco)
    E4 delphi_edit (.pas), el mismo lote: el mismo eco final (el lote es uno para las dos tools)
    E5 un rango (atline+toline) sustituido por dos lineas: su eco dice hasta cual
    E6 control: un ROLLBACK sigue diciendo el eco de cada momento y el fichero vuelve entero

    E7 delphi_textedit, UNA edicion que borra la ultima linea: su eco dice que ensena las lineas de alrededor del cambio.
       Decia "Verification" y "Lines 2-2 of 2", y un agente lo leyo como el fichero entero (Mistral, 24-dic-2026)
    E8 delphi_edit, lo mismo con la misma frase (UNA para las dos tools)
    E9 (1.41) una entrada que mete lineas y una de ellas es igual a la que habia detras: hasta cual escribio, y no hasta la vieja

  ROJAS contra la 1.31.0: E1, E2, E4, E5. Contra la 1.37.0: E7, E8. Contra la 1.40.0: E9.

  De tests\python\test_eco_tanda_132.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TEcoTanda132 = class(TPrueba)
  strict private
    procedure EcoDe(out ASale1: Integer; out ASale2: string; const R: string; N: Integer);
  public
    procedure Mide; override;
  end;

{ La cita 'N|texto' del eco de la entrada n de una respuesta EDIT-028/099 (la linea detras de su fila). }
procedure TEcoTanda132.EcoDe(out ASale1: Integer; out ASale2: string; const R: string; N: Integer);
begin
  var Filas := Lineas(R);
  for var I := 0 to High(Filas) do
  begin
    var L := Filas[I];
    if TRegEx.Match(L, '\A' + Format('^\s*%d (OK|unchanged)', [N])).Success and (I + 1 < Length(Filas)) then
    begin
      var M := TRegEx.Match(Filas[I + 1], '\A' + '^\s*(\d+)\|(.*)$');
      if M.Success then
      begin
        ASale1 := StrToInt(M.Groups[1].Value);
        ASale2 := M.Groups[2].Value;
        Exit;
      end;
    end;
  end;
  ASale1 := -1; // no hay eco
  ASale2 := '';
end;

procedure TEcoTanda132.Mide;
begin
  var TXT := Jaula + '\lineas.txt';
  var PAS := Jaula + '\UEco.pas';
  var Lineas_ := CadaNumero(1, 12, function(I: Integer): string
begin
  Result := Format('linea %.2d', [I]);
end);
  Escribe(TXT, Crlf(string.Join(#10, Lineas_) + #10));
  Escribe(PAS, Crlf('''
    unit UEco;

    interface

    implementation


    ''' + string.Join(#10, Cada(Lineas_, function(X: string): string
begin
  Result := '// ' + X;
end)) + #10#10'end.'#10));
  Arranca;
  var Lote := Lista([Obj(['old', 'linea 10', 'new', 'linea 10 cambiada']),
    Obj(['old', 'linea 02', 'new', 'linea 02'#10'nueva a'#10'nueva b'#10'nueva c'])]);
  var R := Llama('delphi_textedit', ['path', TXT, 'edits', Lote]);
  var N1: Integer;
  var T1: string;
  EcoDe(N1, T1, R, 1);
  var N2: Integer;
  var T2: string;
  EcoDe(N2, T2, R, 2);
  Check('E1 textedit: el eco de la entrada 1 es su linea en el fichero FINAL (13, no 10)', Abre(R, SN_PATCH_EDITS_OK_FMT) and
    (N1 = 13) and T1.StartsWith('linea 10 cambiada'), Copy(R, 1, 600));
  Check('E2 ...y la 2 dice su primera linea y hasta cual escribio (3, through line 5)', (N2 = 3) and
    T2.StartsWith('nueva a') and T2.Contains('(through line 5)'), Dice([N2, T2]));
  var Leido := Llama('delphi_read', ['path', TXT, 'fromline', 3, 'toline', 13]);
  Check('E3 ...y delphi_read de esas lineas dice lo mismo que los ecos', Leido.Contains('3|nueva a') and
    Leido.Contains('13|linea 10 cambiada'), Cola(Leido, 400));
  var LotePas := Lista([Obj(['old', '// linea 10', 'new', '// linea 10 cambiada']),
    Obj(['old', '// linea 02', 'new', '// linea 02'#10'// nueva a'#10'// nueva b'#10'// nueva c'])]);
  R := Llama('delphi_edit', ['path', PAS, 'edits', LotePas]);
  EcoDe(N1, T1, R, 1);
  EcoDe(N2, T2, R, 2);
  // la linea 10 del bloque de comentarios es la 16 del .pas (6 de cabecera); con las 3 nuevas, la 19
  Check('E4 delphi_edit (.pas), el mismo lote: el eco de la 1 es su linea final (19) y la 2 dice hasta cual',
    Abre(R, SN_PATCH_EDITS_OK_FMT) and (N1 = 19) and T1.StartsWith('// linea 10 cambiada') and (N2 = 9) and
    T2.Contains('(through line 11)'), Copy(R, 1, 600));
  Leido := Llama('delphi_read', ['path', TXT, 'fromline', 7, 'toline', 7]);
  R := Llama('delphi_textedit', ['path', TXT, 'edits',
    Lista([Obj(['old', 'linea 04', 'atline', 7, 'toline', 9, 'new', 'rango X'#10'rango Y'])])]);
  EcoDe(N1, T1, R, 1);
  Check('E5 un rango (atline+toline) sustituido por dos lineas: su eco dice hasta cual (7, through line 8)',
    Abre(R, SN_PATCH_EDITS_OK_FMT) and (N1 = 7) and T1.StartsWith('rango X') and T1.Contains('(through line 8)'),
    Dice([Cola(Leido, 80), Copy(R, 1, 400)]));
  var Antes := Crudo(TXT);
  R := Llama('delphi_textedit', ['path', TXT, 'edits',
    Lista([Obj(['old', 'linea 11', 'new', 'linea 11 bis']), Obj(['old', 'no existe 132', 'new', 'x'])])]);
  EcoDe(N1, T1, R, 1);
  Check('E6 control: un ROLLBACK dice el eco de cada momento y el fichero vuelve entero', Rechazado(R) and (N1 >= 0) and
    T1.StartsWith('linea 11 bis') and (Crudo(TXT) = Antes), Copy(R, 1, 500));
  var Corto := Jaula + '\corto.txt';
  Escribe(Corto, '''
    Alpha
    beta
    Gamma

    ''');
  R := Llama('delphi_textedit', ['path', Corto, 'old', 'Gamma', 'delete', True]);
  Check('E7 textedit borra la ultima linea: el eco dice que son las de alrededor del cambio, y escribe bien',
    Abre(R, SK_TEXT_OK_BORRADA_LINEA_FMT) and R.Contains('The lines around the change') and R.Contains('2|beta') and
    (Crudo(Corto) = 'Alpha'#10'beta'#10), Copy(R, 1, 500));
  R := Llama('delphi_edit', ['path', PAS, 'old', '// linea 12', 'delete', True]);
  Check('E8 ...y delphi_edit lo dice con la misma frase', R.Contains('The lines around the change') and not Fallo(R) and
    not TextoUtf8(PAS).Contains('// linea 12'), Copy(R, 1, 500));
  var Igual := Jaula + '\igual.txt';
  EscribeCrudo(Igual, 'uno'#10'dos'#10'tres'#10'cuatro'#10);
  R := Llama('delphi_textedit', ['path', Igual, 'edits', Lista([Obj(['old', 'dos', 'new', 'dos'#10'tres'#10'otra'])])]);
  EcoDe(N1, T1, R, 1);
  Check('E9 lo que mete acaba en la 4, aunque una de sus lineas sea la que habia detras: el eco no llega a la vieja (la 5)',
    Abre(R, SN_PATCH_EDITS_OK_FMT) and (Crudo(Igual) = 'uno'#10'dos'#10'tres'#10'otra'#10'tres'#10'cuatro'#10) and (N1 = 4) and
    T1.StartsWith('otra') and not T1.Contains('through line 5'), Copy(R, 1, 500));
end;

initialization
  Apunta('eco_tanda_132', 'el eco de un lote edits se cita del fichero final 1.32 (S4)', TEcoTanda132);

end.
