unit Bat.Round39;

{ E2E battery: tres respuestas que no se podian leer.

  Ninguna de las tres rompia nada. Las tres hacian perder una llamada, que es
  como se gasta el contexto de un agente sin que nadie lo apunte.

    D1  el "path" de las tools de POSICION ya no dice que acepta una carpeta.
        Venia heredado de una clase base compartida con delphi_symbols -la
        unica que SI acepta carpeta-, asi que SEIS tools anunciaban algo que no
        hacen. Compartir la clase base hizo compartir una descripcion que solo
        era verdad en una de ellas.
    D2  ...y delphi_symbols sigue diciendo que SI la acepta
    D3  git diff sobre un arbol limpio dice "sin diferencias" en vez de
        contestar "exit=0" y nada, que es indistinguible de una respuesta rota
        (y lo primero que se hace con una respuesta rota es repetirla)
    D4  ...y las demas ordenes mudas dicen que su silencio ES el exito
    D5  la severidad de delphi_diagnostics documenta los CUATRO valores de la
        escala LSP: llegaba un 4 sin que nada dijera que significa
    D6  delphi_definition sobre algo que no se resuelve ya no contesta "null"
        a secas: cuatro caracteres correctos e ilegibles, que no distinguen
        entre apuntar mal, faltar la configuracion del proyecto y no haber
        nada que resolver - y las tres se arreglan de forma distinta

  De tests\python\test_round39.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOK = 'r39';

type
  TRound39 = class(TPrueba)
  strict private
    function Esquema(const Tool: string): TJson;
    function LoDice(const D: TJson): Boolean;
  public
    procedure Mide; override;
  end;

function TRound39.Esquema(const Tool: string): TJson;
begin
  Result := TJson.Cargado(Llama('delphi_help', ['command', 'tool', 'name', Tool]));
end;

function TRound39.LoDice(const D: TJson): Boolean;
begin
  Result := D.Trae('ONE Delphi source') and D.Trae('folder') and D.Trae('delphi_symbols');
end;

procedure TRound39.Mide;
var
  D: string;
  T: string;
begin
  // git deja sus objetos en SOLO LECTURA: mc.carpeta los quita tambien (antes lo hacia aqui un borra() propio con chmod)
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R39]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  ArrancaHttp(Port, nil);
  // el plazo de esta bateria
  Cliente(Port, TOK, 180);
  // D1
  var Posicion: TArray<string> := ['delphi_definition', 'delphi_hover', 'delphi_completion', 'delphi_signature',
    'delphi_references', 'delphi_rename_symbol'];
  var Mienten: TArray<string> := nil;
  for T in Posicion do
  begin
    try
      D := Esquema(T).Debe('parameters').Debe('properties').Debe('path').Debe('description').Txt;
    except
      on Ex: Exception do
      begin
        Mienten := Mienten + [Format('%s (%s)', [T, Ex.Message])];
        Continue;
      end;
    end;
    // Se afirma el CONTRATO, no la letra: lo que mentia era prometer el digest de una carpeta. Buscar la palabra "carpeta" a
    // secas daria falso positivo con el texto nuevo, que la usa para NEGARLO. La promesa, la del CATALOGO (SP_SYMBOLS_PATH, la
    // de delphi_symbols): un trozo de su frase en ingles a mano no caia si la frase cambiaba; D2 mira que SI la publica
    // symbols (revisor de baterias de la 1.27)
    if D.Contains(SP_SYMBOLS_PATH) then
      Mienten := Mienten + [T];
  end;
  Check('D1 ninguna tool de posicion promete el digest de una carpeta', Mienten = nil,
    Format('lo siguen prometiendo: %s', [Junta(Mienten)]));
  // el CONTRATO, no la letra (como D1): UN fuente, y una carpeta va a delphi_symbols. Desde la 1.33 (descripciones medidas
  // contra un modelo pequeno) lo dice "ONE Delphi source (...); a folder: delphi_symbols" en vez de "not a folder (its units:
  // delphi_symbols)"
  var Dicen := LosQue(Posicion, function(const T: string): Boolean
begin
  Result := LoDice(Esquema(T).Debe('parameters').Debe('properties').Debe('path').Debe('description'));
end);
  Check('D1b ...y las de esta unit lo dicen explicitamente', Length(Dicen) >= 4, Format('solo lo dicen: %s', [Junta(Dicen)]));
  // D2
  var Ds := Esquema('delphi_symbols').Debe('parameters').Debe('properties').Debe('path').Debe('description');
  Check('D2 ...y delphi_symbols sigue diciendo que SI la acepta', Ds.Txt.ToUpper.Contains('FOLDER') and
    Ds.Trae(SP_SYMBOLS_PATH), Copy(Ds.Txt, 1, 200));
  // D3
  var ElRepo := Jaula + '\r';
  CreaCarpeta(ElRepo);
  Llama('delphi_git', ['repo', ElRepo, 'command', 'init']);
  // 1.19.0: sin args; cada comando con sus campos
  Llama('delphi_git', ['repo', ElRepo, 'command', 'config', 'name', 'user.email', 'message', 'r39@test']);
  Llama('delphi_git', ['repo', ElRepo, 'command', 'config', 'name', 'user.name', 'message', 'R39']);
  EscribeDos(ElRepo + '\a.txt', 'uno'#10);
  Llama('delphi_git', ['repo', ElRepo, 'command', 'add', 'paths', Lista(['.'])]);
  Llama('delphi_git', ['repo', ElRepo, 'command', 'commit', 'message', 'uno']);
  D := Llama('delphi_git', ['repo', ElRepo, 'command', 'diff']);
  Check('D3 git diff en arbol limpio dice que no hay diferencias', Es(D, SN_GIT_DIFF_CLEAN) and
    (Length(D.Trim) > Length('exit=0') + 5), Copy(D, 1, 200));
  // D4
  var A := Llama('delphi_git', ['repo', ElRepo, 'command', 'add', 'paths', Lista(['.'])]);
  Check('D4 una orden muda dice que su silencio ES el exito', A.Contains('exit=0') and Es(A, SN_GIT_SILENT_OK_FMT),
    Copy(A, 1, 200));
  // D5
  var Desc := Esquema('delphi_diagnostics').Debe('description');
  Check('D5 la severidad documenta los CUATRO valores de la escala LSP', Desc.Trae('4=hint') and Desc.Trae('3=information'),
    Copy(Desc.Txt, 1, 260));
  // D6
  var Pas := Jaula + '\N.pas';
  EscribeDos(Pas, '''
    unit N;

    interface

    implementation

    end.

    ''');
  // la linea 4 (0-based) es "implementation": una palabra reservada, ahi no hay simbolo que resolver
  var N := Llama('delphi_definition', ['path', Pas, 'line', 4, 'character', 2]);
  Check('D6 un null viene explicado, no a secas', Abre(N, SN_LSP_NULL_NOTE) and (Length(N) > 200), Copy(N, 1, 220));
  Check('D6b ...y dice las causas, que se arreglan distinto', N.Contains('delphi_read') and N.Contains('delphi_symbols'),
    Copy(N, 1, 260));
end;

initialization
  Apunta('round39', 'test_round39', TRound39);

end.
