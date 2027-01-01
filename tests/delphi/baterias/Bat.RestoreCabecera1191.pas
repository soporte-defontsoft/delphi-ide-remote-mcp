unit Bat.RestoreCabecera1191;

{ Un restore tras una copia o un renombrado vuelve a lo que la operacion TRAJO
  (1.19.1; Hermes, 15-oct-2026, informe 011046).

  Hasta la 1.22, delphi_move copy=true (o un move que renombra) reescribia
  "unit X;" al nombre nuevo (MOVE-015) con el escritor de siempre, que guardaba
  como PRIMERA copia del dia el fichero con la cabecera VIEJA: tras un cambio del
  agente, restore volvia a una version que la operacion nunca dejo (medido contra
  1bdb4d7). Desde V19 (1.23) copy y move son los del operador: el fichero llega
  byte a byte, y su cabecera la cambia el agente con delphi_edit.

    R1 copy=true con nombre nuevo, un edit y restore: la copia vuelve a los bytes
       que trajo (los del original)
    R2 move que renombra, un edit y restore: igual, los bytes que el move dejo
    R3 la copia no toca el original y el edit se deshace de verdad

  De tests\python\test_restore_cabecera_1191.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRestoreCabecera1191 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string): string;
    function Linea1(const P: string): string;
  public
    procedure Mide; override;
  end;

function TRestoreCabecera1191.Unidad(const Nombre: string): string;
begin
  var P := Jaula + '\' + Nombre + '.pas';
  EscribeDos(P, Format('unit %s;'#10#10'interface'#10#10'function Valor: Integer;'#10#10'implementation'#10#10'function ' +
      'Valor: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10#10'end.'#10, [Nombre]));
  Result := P;
end;

function TRestoreCabecera1191.Linea1(const P: string): string;
begin
  Result := (Lineas(TextoUtf8(P))[0]).Trim;
end;

procedure TRestoreCabecera1191.Mide;
begin
  Arranca([], 180);
  var Orig := Unidad('UOrig');
  var BytesOrig := Crudo(Orig);
  var Copia := Jaula + '\UCopia.pas';
  var R := Llama('delphi_move', ['path', Orig, 'dest', Copia, 'copy', True]);
  Check('R1 preparacion: copiado byte a byte (la cabecera, la del original)', Abre(R, SK_MOVE_COPIADO_FMT) and
    (Crudo(Copia) = BytesOrig), Copy(R, 1, 200));
  // (revisor de baterias, 18-oct-2026) el edit y el restore se MIRAN: si los dos fallaban, "Result := 1" seguia ahi y R1/R3
  // pasaban sin restaurar nada
  Llama('delphi_edit', ['path', Copia, 'old', '  Result := 1;', 'new', '  Result := 2;']);
  Check('R1 preparacion: el edit escribio (Result := 2)', TextoUtf8(Copia).Contains('  Result := 2;'),
    Copy(TextoUtf8(Copia), 1, 200));
  R := Llama('delphi_edit', ['path', Copia, 'restore', True, 'confirm', True]);
  Check('R1 el restore RESTAURO', Abre(R, SK_EDIT_RESTAURADO_DESDE_FMT), Copy(R, 1, 200));
  Check('R1 copy=true + edit + restore: la copia vuelve a los bytes que trajo', Crudo(Copia) = BytesOrig, Linea1(Copia));
  Check('R3 ...el original sigue intacto y el edit se deshizo', (Linea1(Orig) = 'unit UOrig;') and
    TextoUtf8(Copia).Contains('  Result := 1;'), Copy(TextoUtf8(Copia), 1, 200));
  var Viejo := Unidad('UViejo');
  var BytesViejo := Crudo(Viejo);
  var Nuevo := Jaula + '\UNuevo.pas';
  R := Llama('delphi_move', ['path', Viejo, 'dest', Nuevo]);
  Check('R2 preparacion: renombrado byte a byte', Abre(R, SK_MOVE_MOVIDO_FMT) and not Existe(Viejo) and
    (Crudo(Nuevo) = BytesViejo), Copy(R, 1, 200));
  Llama('delphi_edit', ['path', Nuevo, 'old', '  Result := 1;', 'new', '  Result := 3;']);
  Check('R2 preparacion: el edit escribio (Result := 3)', TextoUtf8(Nuevo).Contains('  Result := 3;'),
    Copy(TextoUtf8(Nuevo), 1, 200));
  R := Llama('delphi_edit', ['path', Nuevo, 'restore', True, 'confirm', True]);
  // lo que mide el restore: deshizo el edit y volvio a lo que dejo el move, ni mas ni menos
  Check('R2 move que renombra + edit + restore: restaurado a los bytes que el move dejo',
    Abre(R, SK_EDIT_RESTAURADO_DESDE_FMT) and (Crudo(Nuevo) = BytesViejo), Dice([Copy(R, 1, 200), Linea1(Nuevo)]));
end;

initialization
  Apunta('restore_cabecera_1191', 'restore cabecera 1.19.1', TRestoreCabecera1191);

end.
