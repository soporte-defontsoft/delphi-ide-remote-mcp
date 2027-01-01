unit Bat.PackageLee127;

{ delphi_package juzga la carpeta que empaqueta con la puerta de LEER (revisor del paisaje de la 1.27).

  La carpeta solo se lee; lo que se escribe es el zip, que juzga la puerta de destino. Se juzgaba con la de
  escribir (PathDenied), que niega una ReadOnlyRoot: empaquetar una carpeta de referencia con el zip dentro
  de la jaula se negaba, mientras su gemela delphi_move copy=true lee el origen con la de leer.

    K1 delphi_package de una carpeta de una ReadOnlyRoot, con outfile en la jaula: el zip se hace (ROJA: GUARD)
    K2 (guarda) el mismo con outfile en la referencia: negado (alli no se escribe) y sin zip

  De tests\python\test_package_lee_127.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPackageLee127 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TPackageLee127.Mide;
begin
  var REF := Base + '\ref';
  var Dist := REF + '\dist';
  CreaCarpeta(Dist);
  EscribeCrudo(Dist + '\App.exe', 'MZ fixture');
  EscribeDos(Dist + '\leeme.txt', 'x'#10);
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + REF], 120);
  var ZIP := Jaula + '\dist.zip';
  var R := Llama('delphi_package', ['dir', Dist, 'outfile', ZIP]);
  Check('K1 una carpeta de la referencia empaquetada en un zip de la jaula: el zip se hace', not Fallo(R) and
    TFile.Exists(ZIP), Copy(R, 1, 300));
  var Zip2 := REF + '\dist.zip';
  R := Llama('delphi_package', ['dir', Dist, 'outfile', Zip2]);
  // por SU negativa, la de una referencia (GUARD-016, alli no se escribe): rechazado a secas pasaba con cualquiera; y K1 con
  // not fallo, no not rechazado (revisor de baterias de la 1.27)
  Check('K2 (guarda) el zip en la referencia: negado y sin zip', Rechazado(R) and Es(R, SR_REFERENCE_ROOT_FMT) and
    not Existe(Zip2), Copy(R, 1, 300));
end;

initialization
  Apunta('package_lee_127', 'delphi_package lee con la puerta de leer 1.27', TPackageLee127);

end.
