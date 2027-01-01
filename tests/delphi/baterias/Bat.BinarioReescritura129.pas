unit Bat.BinarioReescritura129;

{ 1.29 (EH4 del revisor del paisaje): "esto no es texto" (LooksBinaryBytes, bytes NUL) lo negaban delphi_read,
  delphi_edit old/new y delphi_textedit de uno en uno, pero no los otros caminos que reescriben un fichero:
  adduses edito un .pas con bytes NUL que old/new negaba con TEXT-008 (medido en vivo el 7-nov-2026). La regla
  vive ahora en la de ida y vuelta de TODO el que reescribe (Lsp.Puertas.ReescrituraDenegada).

    B1 adduses en un .pas con NUL: TEXT-008, y el fichero intacto
    B2 removeuses, igual
    B3 una tanda de delphi_edit (edits) en el .pas con NUL: TEXT-008
    B4 una tanda de delphi_textedit en un .txt con NUL: TEXT-008
    B5 control: old/new en el .pas con NUL ya lo negaba (TEXT-008)
    B6 control: adduses en un .pas limpio sigue funcionando

  De tests\python\test_binario_reescritura_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBinarioReescritura129 = class(TPrueba)
  strict private
    function Intacto(const Ruta: string; const Bytes: string): Boolean;
  public
    procedure Mide; override;
  end;

function TBinarioReescritura129.Intacto(const Ruta: string; const Bytes: string): Boolean;
begin
  Result := (Crudo(Ruta) = Bytes);
end;

procedure TBinarioReescritura129.Mide;
begin
  var Unidad := 'unit u;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  ' +
      'System.SysUtils;'#13#10#13#10'implementation'#13#10#13#10'const X = 1;'#0#0#0#13#10'end.'#13#10;
  var PAS := Jaula + '\u.pas';
  var TXT := Jaula + '\n.txt';
  var Limpio := Jaula + '\limpio.pas';
  EscribeCrudo(PAS, Unidad);
  EscribeCrudo(TXT, 'uno'#13#10'dos'#0#0#13#10'tres'#13#10);
  EscribeCrudo(Limpio, Unidad.Replace(#0, ''));
  Arranca([], 60);
  var R := Llama('delphi_edit', ['path', PAS, 'adduses', 'System.Math']);
  Check('B1 adduses en un .pas con NUL: TEXT-008 y el fichero intacto. ROJO contra 958be0fe: lo edita',
    Es(R, SR_TEXT_PARECE_BINARIO_FMT) and Intacto(PAS, Unidad), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', PAS, 'removeuses', 'System.SysUtils', 'section', 'interface']);
  Check('B2 removeuses, igual', Es(R, SR_TEXT_PARECE_BINARIO_FMT) and Intacto(PAS, Unidad), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', PAS, 'edits', Lista([Obj(['old', 'const X = 1;', 'new', 'const X = 2;'])])]);
  Check('B3 una tanda de delphi_edit: TEXT-008', Es(R, SR_TEXT_PARECE_BINARIO_FMT) and Intacto(PAS, Unidad), Copy(R, 1, 200));
  var TXTAntes := Crudo(TXT);
  R := Llama('delphi_textedit', ['path', TXT, 'edits', Lista([Obj(['old', 'uno', 'new', 'UNO'])])]);
  Check('B4 una tanda de delphi_textedit en un .txt con NUL: TEXT-008', Es(R, SR_TEXT_PARECE_BINARIO_FMT) and
    Intacto(TXT, TXTAntes), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', PAS, 'old', 'const X = 1;', 'new', 'const X = 2;']);
  Check('B5 control: old/new ya lo negaba', Es(R, SR_TEXT_PARECE_BINARIO_FMT), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', Limpio, 'adduses', 'System.Math']);
  Check('B6 control: adduses en un .pas limpio sigue funcionando', not Fallo(R) and Crudo(Limpio).Contains('System.Math'),
    Copy(R, 1, 200));
end;

initialization
  Apunta('binario_reescritura_129', 'reescritura de un binario (1.29)', TBinarioReescritura129);

end.
