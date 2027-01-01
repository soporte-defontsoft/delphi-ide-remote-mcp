unit Bat.E22501294;

{ 1.29.4 (B, medido el 26-nov): los E2250 sin raiz de delphi_diagnostics.

  Una unidad USADA que no compila en su interface deja en la que la usa E2250 (no overloaded version of ForceQueue,
  Run...) SIN raiz: el compilador la deja en la otra unidad. Hermes vio 1.145 asi mientras editaba varias unidades a la
  vez. Desde la 1.29.4 la respuesta lo dice (errorsNote, LSP-055) cuando TODOS sus errores son E2250. La regla "solo
  E2250" es nuestra y declarada; el juez de verdad es delphi_build, que la nota nombra.
  (La otra causa medida, A - el lint fabricado de una unidad de subcarpeta resuelve una copia vieja suelta -, NO entro:
  lintar con los ajustes del proyecto solo la arreglaba con un build hecho, y dejaba de ver una unidad usada rota.)

    E1 la de la raiz que usa la unidad: sana, 0 errores y sin errorsNote (control)
    E2 con la interface de la unidad usada rota (por delphi_edit, como un agente: un write a pelo no se lo dice al
       motor): solo E2250, y errorsNote (ROJO contra la 1.29.3: sin nota)
    E3 control: con la raiz en el propio fichero (E2003 + E2250), sin errorsNote

  De tests\python\test_e2250_1294.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROV = '''
    unit UProvSub;

    interface

    function Nuevo: Integer;

    implementation

    function Nuevo: Integer;
    begin
      Result := 2;
    end;

    end.

    ''';
  USA = '''
    unit URaizUsaSub;

    interface

    procedure Trabaja;

    implementation

    uses
      System.SysUtils, System.Classes, System.Threading, UProvSub;

    var
      GContador: Integer;

    procedure Trabaja;
    begin
      TThread.ForceQueue(nil,
        procedure
        begin
          GContador := Nuevo%s;
        end);
      TTask.Run(
        procedure
        begin
          GContador := Nuevo * 2;
        end);
    end;

    end.

    ''';

type
  TE22501294 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Lint(const Ruta: string): TJson;
    function Codigos(const J: TJson): TArray<string>;
  public
    procedure Mide; override;
  end;

procedure TE22501294.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, Crlf(ElTexto));
end;

{ delphi_diagnostics hasta que deje de estar en curso (un motor frio tarda). }
function TE22501294.Lint(const Ruta: string): TJson;
begin
  var J := TJson.De('{}');
  for var X := 0 to 7 do
  begin
    J := TJson.De(Llama('delphi_diagnostics', ['path', Ruta], 120));
    if J['status'].Txt <> 'in-progress' then
      Exit(J);
    Sleep(5000);
  end;
  Result := J;
end;

function TE22501294.Codigos(const J: TJson): TArray<string>;
begin
  Result := Cada(LosQue(J['diagnostics'].Lista, function(const D: TJson): Boolean
begin
  Result := (D['severity'].Num = 1);
end), function(const D: TJson): string
begin
  Result := D['code'].Txt;
end);
end;

procedure TE22501294.Mide;
begin
  Arranca([], 400);
  var P := Jaula + '\proy';
  var Dproj := P + '\Hilos.dproj';
  var R := Llama('delphi_create', ['kind', 'project-console', 'dir', P, 'name', 'Hilos']);
  Check('fixture: el proyecto nace', not Fallo(R) and TFile.Exists(Dproj), Copy(R, 1, 200));
  var ProvSUB := P + '\Sub2\UProvSub.pas';
  var Raiz := P + '\URaizUsaSub.pas';
  Guarda(ProvSUB, PROV);
  Guarda(Raiz, Format(USA, ['']));
  for var U in [ProvSUB, Raiz] do
  begin
    R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', U]);
    Check(Format('fixture: add-unit %s', [ExtractFileName(U)]), not Fallo(R), Copy(R, 1, 200));
  end;
  var J := Lint(Raiz);
  Check('E1 control: la unidad sana, 0 errores y sin errorsNote', (J['errors'].Num = 0) and not J.Trae('errorsNote'), J.Txt);
  R := Llama('delphi_edit', ['path', ProvSUB, 'old', 'function Nuevo: Integer;', 'atline', 5, 'new',
    'function Nuevo: Integer;'#10'function SondaRota: TTipoQueNoExiste;']);
  Check('fixture: la interface de UProvSub, rota por delphi_edit', not Fallo(R), Copy(R, 1, 200));
  J := Lint(Raiz);
  var Cods := Codigos(J);
  Check('E2 con la interface de la unidad usada rota: solo E2250, y errorsNote lo dice (ROJO contra la 1.29.3)',
    (Cods <> nil) and Mismos(Menos(Cods, nil), ['E2250']) and Abre(J['errorsNote'].Txt, SN_DIAG_SOLO_E2250), J.Txt);
  R := Llama('delphi_edit', ['path', ProvSUB, 'old', 'function SondaRota: TTipoQueNoExiste;', 'delete', True]);
  Check('fixture: la interface de UProvSub, otra vez sana', not Fallo(R), Copy(R, 1, 200));
  Guarda(Raiz, Format(USA, [' + NoExisteEnNingunSitio']));
  J := Lint(Raiz);
  Check('E3 control: con la raiz en el propio fichero (E2003 + E2250), sin errorsNote', MatchStr('E2003', Codigos(J)) and
    not J.Trae('errorsNote'), J.Txt);
end;

initialization
  Apunta('e2250_1294', 'los E2250 sin raiz de delphi_diagnostics 1.29.4 (B)', TE22501294);

end.
