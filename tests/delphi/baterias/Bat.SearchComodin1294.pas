unit Bat.SearchComodin1294;

{ 1.29.4 (D35): delphi_search con una query que es un comodin suelto lo dice.

  Un modelo mando 6 veces query=* (o *.fmx) a delphi_search creyendo que listaba ficheros: busca esos caracteres
  dentro de los ficheros. queryNote (SEARCH-011) lo dice, y solo en ese caso: 0 en las demas respuestas.

    W1 query=* : queryNote, que nombra delphi_list pattern= (ROJO contra la 1.29.3)
    W2 query=*.fmx : queryNote
    W3 control: una query normal no lleva queryNote
    W4 control: un * dentro de un texto (a*b) no es un comodin suelto
    W5 control: con regex=true no hay nota (es una expresion)

  De tests\python\test_search_comodin_1294.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TSearchComodin1294 = class(TPrueba)
  strict private
    procedure Busca(out ASale1: string; out ASale2: TJson; const A: array of const);
  public
    procedure Mide; override;
  end;

procedure TSearchComodin1294.Busca(out ASale1: string; out ASale2: TJson; const A: array of const);
begin
  var R := Llama('delphi_search', Une(['root', Jaula], A));
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

procedure TSearchComodin1294.Mide;
begin
  Escribe(Jaula + '\Uno.pas', Crlf('''
    unit Uno;

    interface

    const A = 2 * 3; // a*b

    implementation

    end.

    '''));
  Arranca([], 120);
  var R: string;
  var J: TJson;
  Busca(R, J, ['query', '*']);
  var Nota := J['queryNote'];
  Check('W1 query=* : queryNote (SEARCH-011) con delphi_list pattern= (ROJO contra la 1.29.3)',
    Es(Nota.Txt, SN_SEARCH_QUERY_COMODIN_FMT) and Nota.Trae('delphi_list pattern=*'), Copy(R, 1, 400));
  Busca(R, J, ['query', '*.fmx']);
  Check('W2 query=*.fmx : queryNote', Es(J['queryNote'].Txt, SN_SEARCH_QUERY_COMODIN_FMT), Copy(R, 1, 400));
  Busca(R, J, ['query', 'const']);
  Check('W3 control: una query normal no lleva queryNote', J.Algo and not J.Trae('queryNote'), Copy(R, 1, 300));
  Busca(R, J, ['query', 'a*b']);
  Check('W4 control: un * dentro de un texto no es un comodin suelto', J.Algo and not J.Trae('queryNote'), Copy(R, 1, 300));
  Busca(R, J, ['query', '.*', 'regex', True]);
  Check('W5 control: con regex=true no hay nota', J.Algo and not J.Trae('queryNote'), Copy(R, 1, 300));
end;

initialization
  Apunta('search_comodin_1294', 'delphi_search con un comodin suelto 1.29.4 (D35)', TSearchComodin1294);

end.
