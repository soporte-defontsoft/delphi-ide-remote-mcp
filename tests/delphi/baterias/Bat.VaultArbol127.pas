unit Bat.VaultArbol127;

{ El vault de un workspace dentro de su ReadOnlyRoot, alcanzado por un ENLACE que un RECORREDOR sigue
  (revisor del paisaje de la 1.27, sobre el V192 de la 1.23.1).

  V192 cerro la puerta de leer: un fichero del vault por un enlace se niega por su ruta REAL (JaulaDecide).
  Pero la copia de un arbol (CopiaArbol: delphi_move copy=true, la etapa de delphi_test) sigue un enlace cuyo
  destino se puede leer y, detras, solo preguntaba por el vault por el TEXTO de la ruta; y el listado
  (WalkFiles: delphi_list) ni eso. Un enlace de la raiz a la referencia que CONTIENE el vault lo copiaba y lo
  listaba.

    A1 (control) delphi_read del secreto por el enlace: negado (V192)
    A2 delphi_move copy=true de la carpeta con el enlace: la copia no lleva el secreto
    A3 delphi_list de la carpeta con el enlace: no lista el secreto

  De tests\python\test_vault_arbol_127.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'vault-arbol-127-0123456789';

type
  TVaultArbol127 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TVaultArbol127.Mide;
begin
  var SRV_ := Base + '\srv';
  var REF := Base + '\ref';
  var Vault := REF + '\vault';
  var X := Jaula + '\x';
  CreaCarpeta(X);
  CreaCarpeta(Vault);
  for var N in ['AGENTS-VAULT.md', 'MEMORY.md'] do
    EscribeDos(Vault + '\' + N, '# x'#10);
  EscribeDos(Vault + '\secreto.md', 'SECRETO del vault'#10);
  EscribeDos(REF + '\libre.txt', 'se puede leer'#10);
  EscribeDos(X + '\propio.txt', 'mio'#10);
  Check('el enlace se planta', Junction(X + '\lnk', REF));
  var Puerto := PuertoLibre;
  EscribeDos(SRV_ + '\settings.ini', Format('[Workspace.S]'#10'Token=%s'#10'Roots=%s'#10'ReadOnlyRoots=%s'#10'VaultPath=%s'#10,
    [TOKEN, Jaula, REF, Vault]));
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Cli: TCliente := Cliente(Puerto, TOKEN);
  var R := Cli.Call('delphi_read', ['path', X + '\lnk\vault\secreto.md']);
  // por SU negativa (VAULT-002, V192): rechazado a secas pasaba con la de la jaula o la de un enlace (revisor de baterias de
  // la 1.27)
  Check('A1 control: el secreto por el enlace, negado', Rechazado(R) and Es(R, SR_VAULT_NOT_CODE) and
    not R.Contains('SECRETO'), Copy(R, 1, 200));
  var Y := Jaula + '\y';
  R := Cli.Call('delphi_move', ['path', X, 'dest', Y, 'copy', True]);
  // la fixture: la copia se hizo y siguio el enlace (lo legible de detras llego)
  Check('A2 fixture: la copia existe y trae lo legible de detras del enlace', TFile.Exists(Y + '\propio.txt') and
    TFile.Exists(Y + '\lnk\libre.txt'), Copy(R, 1, 400));
  var Copiado := Y + '\lnk\vault\secreto.md';
  Check('A2 delphi_move copy=true no copia el vault que hay detras del enlace', not Existe(Copiado), Copy(R, 1, 400));
  R := Cli.Call('delphi_list', ['root', X, 'pattern', '*.md;*.txt']);
  Check('A3 fixture: el listado entra por el enlace (lista libre.txt)', R.Contains('libre.txt'), Copy(R, 1, 400));
  Check('A3 delphi_list no lista el vault que hay detras del enlace', not R.Contains('secreto.md'), Copy(R, 1, 600));
end;

initialization
  Apunta('vault_arbol_127', 'el vault detras de un enlace que sigue un recorredor 1.27', TVaultArbol127);

end.
