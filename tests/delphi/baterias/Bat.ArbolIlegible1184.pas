unit Bat.ArbolIlegible1184;

{ 2g de la 1.18.x (1.18.4): una carpeta que no se deja LISTAR dentro de un
  arbol que se borra, se copia o se purga. La puerta de los metadatos git
  recorre el arbol entero antes (MetadatosGitEnArbolDenegados) y falla cerrada
  si no puede, bien; pero contestaba GUARD-033 ("es metadato de git, o lo
  contiene"), que no es la causa y manda al agente a buscar un .git que no hay.

    I2 delphi_move copy=true de una carpeta con una subcarpeta ilegible:
       negado, nada copiado, y la negativa dice que no se pudo leer
    I1 delphi_delete de esa carpeta: igual, nada movido ("lo que no se puede
       revisar no se mueve", la regla de la puerta)
    I3 purge=true de una copia de la papelera con una subcarpeta ilegible:
       igual, y la copia sigue
    I4 control: sin nada ilegible, el borrado va a la papelera

  De tests\python\test_arbol_ilegible_1184.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TArbolIlegible1184 = class(TPrueba)
  strict private
    function Arbol(const Nombre: string): string;
    function DiceIlegible(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TArbolIlegible1184.Arbol(const Nombre: string): string;
begin
  var D := Jaula + '\' + Nombre;
  CreaCarpeta(D + '\cerrada');
  EscribeDos(D + '\a.txt', 'a');
  EscribeDos(D + '\cerrada\b.txt', 'b');
  Result := D;
end;

function TArbolIlegible1184.DiceIlegible(const R: string): Boolean;
begin
  Result := Es(R, SR_GUARD_CARPETA_ILEGIBLE_FMT) and not Es(R, SR_GUARD_GIT_METADATA_FMT);
end;

procedure TArbolIlegible1184.Mide;
var
  R: string;
begin
  Arranca([], 120);
  var X := Arbol('X');
  Ilegible(X + '\cerrada', True);
  try
    var Y := Jaula + '\Y';
    R := Llama('delphi_move', ['path', X, 'dest', Y, 'copy', True]);
    Check('I2 copiarlo: negado, nada copiado, y la negativa dice que no se pudo leer', DiceIlegible(R) and not Existe(Y),
      Dice([Copy(R, 1, 400), Existe(Y) and (Nombres(Y) <> nil)]));
    R := Llama('delphi_delete', ['path', X]);
    Check('I1 borrar un arbol con una carpeta ilegible: negado, y la negativa dice que no se pudo leer', DiceIlegible(R) and
      TFile.Exists(X + '\a.txt'), Copy(R, 1, 400));
  finally
    Ilegible(X + '\cerrada', False);
  end;
  var Z := Arbol('Z');
  R := Llama('delphi_delete', ['path', Z]);
  var Copia := Cada(LosQue(Lineas(R), function(const Ln: string): Boolean
begin
  Result := Ln.Contains('copy:');
end), function(Ln: string): string
begin
  Result := (EnDos(Ln, 'copy:')[1]).Trim;
end);
  Check('I4 control: sin nada ilegible el arbol va a la papelera', not Existe(Z) and (Copia <> nil), Copy(R, 1, 300));
  if Copia <> nil then
  begin
    var C := RutaReal(Copia[0]);
    Ilegible(C + '\cerrada', True);
    try
      R := Llama('delphi_delete', ['path', Copia[0], 'purge', True]);
      Check('I3 purgar de la papelera un arbol con una carpeta ilegible: negado, la copia sigue, y lo dice',
        DiceIlegible(R) and TFile.Exists(C + '\a.txt'), Copy(R, 1, 400));
    finally
      Ilegible(C + '\cerrada', False);
    end;
  end;
end;

initialization
  Apunta('arbol_ilegible_1184', 'arbol ilegible 1184', TArbolIlegible1184);

end.
