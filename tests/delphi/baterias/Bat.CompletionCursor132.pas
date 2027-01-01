unit Bat.CompletionCursor132;

{ 1.32 (S3 del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl, 5-dic-2026): el "character" de
  delphi_completion es la columna del CURSOR tecleando, no "inside the identifier (a hit's character0)".

  delphi_completion heredaba el parametro generico de las tools de posicion; en el character0 de un acierto el
  prefijo queda vacio y el motor devuelve el ambito entero (14.769 candidatos y LSP-042, que manda poner el cursor
  DETRAS de las primeras letras: lo contrario que el parametro). Como V182 de delphi_signature: clase y texto propios.

    C1 el "character" de delphi_completion dice DETRAS de las letras tecleadas, no "inside the identifier"
    C2 control: hover y definition siguen con el generico (la columna DENTRO del identificador)
    C3 control: el orden publicado (trigger, line, character, path) y los obligatorios no cambian

  ROJA contra la 1.31.0: C1.

  De tests\python\test_completion_cursor_132.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

type
  TCompletionCursor132 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TCompletionCursor132.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  var Tools := PorClave(TJson.De(Srv.Entera('tools/list'))['result']['tools'].Lista, 'name', 'inputSchema');
  var Comp := Tools['delphi_completion'];
  var Car := Comp['properties']['character']['description'];
  Check('C1 el character de delphi_completion es el del cursor: DETRAS de las letras tecleadas',
    Car.Trae('AFTER the letters typed') and not Car.Trae('inside the identifier'), Car.Txt);
  var Generico: TArray<string> := [Tools['delphi_hover']['properties']['character']['description'].Txt,
    Tools['delphi_definition']['properties']['character']['description'].Txt];
  Check('C2 control: hover y definition siguen con la columna DENTRO del identificador',
    Todos(Generico, function(const D: string): Boolean
begin
  Result := D.Contains('inside the identifier');
end), Junta(Generico));
  Check('C3 control: orden publicado y obligatorios de delphi_completion sin cambios',
    Iguales(Comp['properties'].Textos, ['trigger', 'line', 'character', 'path']) and
    Iguales(Ordena(Comp['required'].Textos), ['character', 'line', 'path']),
    Dice([Junta(Comp['properties'].Textos), Comp['required'].Txt]));
end;

initialization
  Apunta('completion_cursor_132', 'el character de delphi_completion es el del cursor 1.32 (S3)', TCompletionCursor132);

end.
