unit Bat.AliasValor1231;

{ Un ALIAS de parametro y su nombre real a la vez, con valores DISTINTOS (V93,
  1.23.1). ApplyArgAliases (Lsp.PuertaDeLaLlamada) descartaba el alias en silencio: medido en
  produccion, delphi_search root=A path=B buscaba en A y no decia nada de B. Un
  parametro ignorado en silencio es un fallo nuestro: con valores distintos se
  niega nombrando los dos; con el MISMO valor (el caso de Hermes, path=root) sigue
  siendo inocuo.

    A1 delphi_search root=A path=B: negado (GUARD-045) con los dos nombres, nada buscado
    A2 delphi_search root=A path=A: busca, como siempre
    A3 delphi_list root=A dir=B: negado igual (otra tool, otro alias)
    A4 delphi_search root=A path=null: busca en A (null es "no viene" para la puerta
       y el binder; la comparacion miraba el texto 'null' y lo negaba: V100, de la
       pasada del paisaje del diff)

  De tests\python\test_alias_valor_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TAliasValor1231 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TAliasValor1231.Mide;
begin
  var A := Jaula + '\A';
  var B := Jaula + '\B';
  CreaCarpeta(A);
  CreaCarpeta(B);
  EscribeDos(A + '\UA.pas', '''
    unit UA;
    interface
    const MARCA_A = 1;
    implementation
    end.

    ''');
  EscribeDos(B + '\UB.pas', '''
    unit UB;
    interface
    const MARCA_B = 1;
    implementation
    end.

    ''');
  Arranca([], 120);
  var R := Llama('delphi_search', ['root', A, 'path', B, 'query', 'MARCA_']);
  Check('A1 delphi_search root=A path=B: negado nombrando root y path (antes buscaba en A y callaba)',
    Abre(R, SR_ARG_ALIAS_OTRO_VALOR_FMT) and R.Contains('root') and R.Contains('path') and not R.Contains('UA.pas'),
    Copy(R, 1, 400));
  R := Llama('delphi_search', ['root', A, 'path', A, 'query', 'MARCA_']);
  Check('A2 delphi_search root=A path=A (el mismo valor): busca, como siempre', not Fallo(R) and R.Contains('UA.pas') and
    not R.Contains('UB.pas'), Copy(R, 1, 400));
  R := Llama('delphi_list', ['root', A, 'dir', B]);
  Check('A3 delphi_list root=A dir=B: negado igual (otra tool, otro alias)', Abre(R, SR_ARG_ALIAS_OTRO_VALOR_FMT) and
    R.Contains('dir'), Copy(R, 1, 400));
  R := Llama('delphi_search', ['root', A, 'path', Nulo, 'query', 'MARCA_']);
  Check('A4 delphi_search root=A path=null: busca en A, null no es otro valor (ROJO contra V93 sin V100)', not Fallo(R) and
    R.Contains('UA.pas'), Copy(R, 1, 400));
end;

initialization
  Apunta('alias_valor_1231', 'alias con otro valor 1.23.1 (V93)', TAliasValor1231);

end.
