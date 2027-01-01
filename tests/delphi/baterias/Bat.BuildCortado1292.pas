unit Bat.BuildCortado1292;

{ 1.29.2 (C3): delphi_build PERDIA un mensaje de dcc cuando su linea pasa de 128 caracteres. dcc corta el principio
  (la ruta y el numero de linea) y la tarea de msbuild ya no reconoce la linea como error ni aviso: no llegaba a errors.log
  ni a warnings.log, y el agente veia el F2063 del .dpr (o un MSB6006) sin la causa. Medido el 12 y el 13-nov-2026 (los
  ejemplos rotos del dataset y una sonda en test-mcp-server\C3); el arreglo lee el log de /flp3 (minimal), donde esos
  mensajes quedan con la forma de dcc (Lsp.BuildRunner.MensajesSinClasificar).

    K1 un E2065 en una ruta honda: sale en errors, PRIMERO (firstError), y BUILD-074 lo dice. ROJO contra 1.29.1 (solo F2063)
    K2 un F2613 en una ruta honda: sale primero y missingUnits trae la unidad. ROJO contra 1.29.1 (solo MSB6006)
    K3 un aviso y una pista en una ruta honda (normal): en warnings y en hints, y la cola no los repite. ROJO contra 1.29.1
    K4 lo mismo en quiet: sin avisos y sin nota (no se piden)
    K5 la misma unidad rota en una ruta corta: como siempre (la forma de msbuild, con su linea) y sin nota

  De tests\python\test_build_cortado_1292.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  COUNTERS = '''
    unit Counters;

    interface

    type
      TCounter = class
      private
        FValue: Integer;
      public
        procedure Increment;
        procedure Reset;
        property Value: Integer read FValue;
      end;

    implementation

    procedure TCounter.Increment;
    begin
      Inc(FValue);
    end;

    end.

    ''';
  NAMEFIELD = '''
    unit NameField;

    interface

    uses
      FMX.Editors;

    implementation

    end.

    ''';
  NAMEHINT = '''
    unit NameHint;

    interface

    function Twice(const A: Integer): Integer;

    implementation

    function Twice(const A: Integer): Integer;
    var
      Unused: Integer;
      Maybe: Integer;
    begin
      if A > 100 then
        Maybe := 1;
      Result := A * 2 + Maybe;
    end;

    end.

    ''';

type
  TBuildCortado1292 = class(TPrueba)
  strict private
    function Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
    function Proyecto(const Nombre: string; const Unidad: string): string;
    function Build(const Dproj: string; const Verbosity: string = 'quiet'): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TBuildCortado1292.SitioDelExe: string;
begin
  Result := '';
end;

function TBuildCortado1292.Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
begin
  CreaCarpeta(Dir);
  var Ruta := Dir + '\' + Nombre;
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(ElTexto.Replace(#10, #13#10)));
  Result := Ruta;
end;

function TBuildCortado1292.Proyecto(const Nombre: string; const Unidad: string): string;
begin
  var D := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: el proyecto %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  var Dproj := D + '\' + Nombre + '.dproj';
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', Unidad]);
  Check(Format('preparacion: %s en %s', [ExtractFileName(Unidad), Nombre]), not Fallo(R), Copy(R, 1, 200));
  Result := Dproj;
end;

function TBuildCortado1292.Build(const Dproj: string; const Verbosity: string = 'quiet'): TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Dproj, 'verbosity', Verbosity], 600));
end;

procedure TBuildCortado1292.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  // el r02 del dataset: un metodo declarado y no implementado (E2065 en la linea 11)
  // una unidad que no existe (F2613)
  // un aviso (W1036) y una pista (H2164), y compila
  // la ruta honda pasa de 128 con "(11)" detras; la corta no llega (lo que dcc imprime es la ruta LARGA)
  var Honda := Base + '\deep\' + StringOfChar('a', 32) + '\' + StringOfChar('b', 32) + '\' + StringOfChar('c', 32);
  var Corta_ := Base + '\short';
  var HondaLeido := Guarda(Honda, 'Counters.pas', COUNTERS);
  var Corta_Leido := Guarda(Corta_, 'Counters.pas', COUNTERS);
  var Campo := Guarda(Honda, 'NameField.pas', NAMEFIELD);
  var Pista := Guarda(Honda, 'NameHint.pas', NAMEHINT);
  Check('preparacion: la ruta honda pasa de 128 caracteres y la corta no', (Length(Larga(HondaLeido) + '(11)') > 140) and
    (Length(Larga(Corta_Leido) + '(11)') < 120), Dice([Length(Larga(HondaLeido)), Length(Larga(Corta_Leido))]));
  // K1
  var J := Build(Proyecto('PDeep', HondaLeido));
  var E := J['errors'];
  Check('K1 un E2065 en una ruta honda: sale en errors, primero y como firstError, delante del F2063. ROJO contra 1.29.1',
    J['success'].No and E.Algo and E.Debe('[0]').Trae('E2065') and E.Debe('[0]').Trae('''TCounter.Reset''') and
    (J['firstError'].Txt = E.Debe('[0]').Txt) and Alguno(Copy(E.Textos, 1, MaxInt), function(const X: string): Boolean
      begin
        Result := X.Contains('F2063');
      end), E.Txt);
  Check('K1 ...y BUILD-074 lo dice (1 mensaje)', Abre(J['cutMessagesNote'].Txt, SN_BUILD_CUT_MESSAGES_FMT) and
    J['cutMessagesNote'].Trae(' 1 of its messages'), J['cutMessagesNote'].Txt);
  // K2
  J := Build(Proyecto('PField', Campo));
  E := J['errors'];
  Check('K2 un F2613 en una ruta honda: sale primero, y missingUnits trae FMX.Editors. ROJO contra 1.29.1',
    J['success'].No and E.Algo and E.Debe('[0]').Trae('F2613') and E.Debe('[0]').Trae('''FMX.Editors''') and
    MatchStr('FMX.Editors', J.TextosDe(['missingUnits', 'unit'])), Dice([E.Txt, J['missingUnits'].Txt]));
  // K3, K4
  var PH := Proyecto('PHint', Pista);
  J := Build(PH, 'normal');
  var W := J['warnings'];
  var H := J['hints'];
  Check('K3 un aviso y una pista en una ruta honda (normal): W1036 en warnings, H2164 en hints. ROJO contra 1.29.1',
    J['success'].Si and Alguno(W.Textos, function(const X: string): Boolean
begin
  Result := X.Contains('W1036');
end) and Alguno(H.Textos, function(const X: string): Boolean
begin
  Result := X.Contains('H2164');
end), Dice([W.Txt, H.Txt]));
  Check('K3 ...la nota cuenta los dos, y la cola no los repite', J['cutMessagesNote'].Trae(' 2 of its messages') and
    not J['outputTail'].Trae('W1036') and not J['outputTail'].Trae('H2164'),
    Dice([J['cutMessagesNote'].Txt, J['outputTail'].Txt]));
  J := Build(PH, 'quiet');
  Check('K4 lo mismo en quiet: compila, sin warnings (no se piden) y sin nota', J['success'].Si and not J.Trae('warnings') and
    not J.Trae('cutMessagesNote'), Copy(J.Txt, 1, 400));
  // K5
  J := Build(Proyecto('PShort', Corta_Leido));
  E := J['errors'];
  Check('K5 la misma unidad rota en una ruta corta: la forma de msbuild con su linea, y sin nota', E.Algo and
    E.Debe('[0]').Trae('(11): error E2065:') and not J.Trae('cutMessagesNote'), Dice([E.Txt, J['cutMessagesNote'].Txt]));
end;

initialization
  Apunta('build_cortado_1292', 'build: mensajes de dcc cortados (1.29.2, C3)', TBuildCortado1292);

end.
