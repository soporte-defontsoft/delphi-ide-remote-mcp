unit Bat.AliasPista1293;

{ GUARD-045 dice lo que el agente quiso (A3/A4 de la 1.29.3).

  Un alias y su nombre real con valores distintos se niegan (V93 de la 1.23.1, test_alias_valor_1231). La negativa
  era cierta y no decia el siguiente paso. Medido en el state.db de Hermes desde el 12-nov, siempre la misma
  intencion: delphi_search con path=<un fichero> y root=<su carpeta> (28), delphi_build con command=build y
  target=Deploy (12), delphi_list con path=<una mascara> y root=<la carpeta>. La pista vive en la cuarta columna de la
  tabla de alias (Lsp.PuertaDeLaLlamada.ApplyArgAliases) y sale DETRAS de la negativa, que no cambia.

    P1  delphi_search path=<fichero> root=<su carpeta>: GUARD-045 y la pista de root (ROJO sin el arreglo)
    P1b ...y seguir la pista (root=<el fichero>, solo) busca dentro de el
    P2  delphi_build command=build target=Deploy: GUARD-045 y la pista de target (ROJO sin el arreglo), nada compilado
    P3  delphi_list path=*.pas root=<carpeta>: GUARD-045 y la pista de pattern (ROJO sin el arreglo)
    P3b ...y seguir la pista (root + pattern) lista
    P4  control: un alias sin pista (delphi_read from/fromline) da la negativa de siempre, sin ninguna de las tres
    P5  control: el mismo valor en alias y nombre real sigue valiendo (delphi_search root=A path=A)

  De tests\python\test_alias_pista_1293.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TAliasPista1293 = class(TPrueba)
  strict private
    Pistas: TArray<string>;
    function ElTexto(T: string): string;
    function AcabaEn(const T: string; const Nombre: string): Boolean;
    function AlgunaPista(const T: string): Boolean;
  public
    procedure Mide; override;
  end;

{ El texto de la negativa: el campo "error" de una respuesta JSON, o el texto tal cual. }
function TAliasPista1293.ElTexto(T: string): string;
begin
  T := IfThen(T <> '', T, '');
  if T.TrimLeft.StartsWith('{') then
  begin
    var E := TJson.De(T)['error'];
    Exit(IfThen(E.EsTexto, E.Txt, ''));
  end;
  Result := T;
end;

{ True si la negativa ACABA en esa pista del catalogo (va detras de la negativa, que no cambia). }
function TAliasPista1293.AcabaEn(const T: string; const Nombre: string): Boolean;
begin
  Result := ElTexto(T).TrimRight.EndsWith(Nombre.Trim);
end;

function TAliasPista1293.AlgunaPista(const T: string): Boolean;
begin
  Result := Alguno(Pistas, function(const P: string): Boolean
begin
  Result := ElTexto(T).Contains(P.Trim);
end);
end;

procedure TAliasPista1293.Mide;
begin
  var A := Jaula + '\A';
  CreaCarpeta(A);
  var UA := A + '\UA.pas';
  EscribeDos(UA, '''
    unit UA;
    interface
    const MARCA_A = 1;
    implementation
    end.

    ''');
  var Dproj := A + '\P.dproj';
  Pistas := [SF_ALIAS_PISTA_SEARCH_ROOT, SF_ALIAS_PISTA_BUILD_TARGET, SF_ALIAS_PISTA_LIST_ROOT];
  Arranca;
  var R := Llama('delphi_search', ['path', UA, 'root', A, 'query', 'MARCA_']);
  Check('P1 delphi_search path=<fichero> root=<su carpeta>: GUARD-045 y la pista de root (ROJO sin el arreglo)',
    Abre(R, SR_ARG_ALIAS_OTRO_VALOR_FMT) and AcabaEn(R, SF_ALIAS_PISTA_SEARCH_ROOT), Copy(R, 1, 500));
  R := Llama('delphi_search', ['root', UA, 'query', 'MARCA_']);
  Check('P1b ...y seguir la pista (root=<el fichero>, solo) busca dentro de el', not Fallo(R) and R.Contains('UA.pas') and
    R.Contains('MARCA_A'), Copy(R, 1, 400));
  R := Llama('delphi_build', ['command', 'build', 'target', 'Deploy', 'project', Dproj]);
  Check('P2 delphi_build command=build target=Deploy: GUARD-045 y la pista de target (ROJO sin el arreglo), y nada compilado',
    not Existe(Dproj) and Abre(R, SR_ARG_ALIAS_OTRO_VALOR_FMT) and AcabaEn(R, SF_ALIAS_PISTA_BUILD_TARGET), Copy(R, 1, 500));
  R := Llama('delphi_list', ['path', '*.pas', 'root', A]);
  Check('P3 delphi_list path=*.pas root=<carpeta>: GUARD-045 y la pista de pattern (ROJO sin el arreglo)',
    Abre(R, SR_ARG_ALIAS_OTRO_VALOR_FMT) and AcabaEn(R, SF_ALIAS_PISTA_LIST_ROOT), Copy(R, 1, 500));
  R := Llama('delphi_list', ['root', A, 'pattern', '*.pas']);
  Check('P3b ...y seguir la pista (root + pattern) lista el fichero', not Fallo(R) and R.Contains('UA.pas'), Copy(R, 1, 400));
  R := Llama('delphi_read', ['path', UA, 'from', 1, 'fromline', 2]);
  Check('P4 control: un alias sin pista (delphi_read from/fromline) niega como siempre, sin ninguna de las tres',
    Abre(R, SR_ARG_ALIAS_OTRO_VALOR_FMT) and not AlgunaPista(R), Copy(R, 1, 400));
  R := Llama('delphi_search', ['root', A, 'path', A, 'query', 'MARCA_']);
  Check('P5 control: el mismo valor en alias y nombre real sigue valiendo', not Fallo(R) and R.Contains('UA.pas'),
    Copy(R, 1, 400));
end;

initialization
  Apunta('alias_pista_1293', 'GUARD-045 dice lo que el agente quiso 1.29.3 (A3/A4)', TAliasPista1293);

end.
