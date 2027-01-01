unit Bat.RutasConBarra1211;

{ Una ruta con barras normales ('/') en una tool que ESCRIBE (1.21.1). Hermes, en la
  validacion de la 1.21.1: delphi_edit de "srvn:/CodeSandBox/.../UCuenta.pas" se nego
  con GUARD-037 ("some part of the path is a LINK") despues de que delphi_read leyera
  esa misma ruta; con '' paso. Medido en produccion el 20-oct-2026 con srvd:/ y con
  D:/. '/' vale para Windows, pero no para ExtractFileDir y los suyos, que solo ven
  '': la carpeta real del escritor salia la de la unidad. La entrada (AlargaRutas)
  deja ahora cada ruta marcada [RutaDelServidor] con '', para todas las tools.

    B1 delphi_edit con D:/... escribe (no GUARD-037)
    B2 delphi_textedit con D:/... escribe
    B3 una unit suelta con D:/... crea el fichero donde dice (era delphi_edit
       createunit; desde la 1.28, delphi_create con su dir)
    B4 la unidad virtual con '/' (srvX:/...) escribe tambien
    B5 control: una ruta con '/' FUERA de la jaula sigue negada como fuera (GUARD-002)
    B6 control: delphi_read con '/' lee como siempre

  B1-B4 son ROJAS contra 1.21.0 (pasar su exe como argumento).

  De tests\python\test_rutas_con_barra_1211.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRutasConBarra1211 = class(TPrueba)
  strict private
    function Barra(const P: string): string;
  public
    procedure Mide; override;
  end;

function TRutasConBarra1211.Barra(const P: string): string;
begin
  Result := Larga(P).Replace('\', '/');
end;

procedure TRutasConBarra1211.Mide;
begin
  var Fuera := OtraCarpeta('rutas_con_barra_1211-fuera');
  var U := Jaula + '\UBarra.pas';
  Escribe(U, Crlf('''
    unit UBarra;

    interface

    implementation

    end.

    '''));
  var T := Jaula + '\nota.txt';
  Escribe(T, Crlf('uno'#10'dos'#10));
  Arranca([], 120);
  var R := Llama('delphi_edit', ['path', Barra(U), 'old', 'implementation', 'new', 'implementation'#10#10'// B1']);
  // B1-B4: not mc.fallo, no not rechazado (que deja pasar un INTERNAL) (revisor de baterias de la 1.27)
  Check('B1 delphi_edit con D:/ escribe', not Fallo(R) and TextoUtf8(U).Contains('// B1'), Copy(R, 1, 300));
  R := Llama('delphi_textedit', ['path', Barra(T), 'old', 'dos', 'new', 'dos B2']);
  Check('B2 delphi_textedit con D:/ escribe', not Fallo(R) and TextoUtf8(T).Contains('dos B2'), Copy(R, 1, 300));
  var Nueva := Jaula + '\sub\UNueva.pas';
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UNueva', 'dir', Barra(ExtractFileDir(Nueva))]);
  Check('B3 una unit con D:/ crea el fichero donde dice', not Fallo(R) and TFile.Exists(Nueva), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', Virtual(Larga(U)).Replace('\', '/'), 'old', '// B1', 'new', '// B4']);
  Check('B4 la unidad virtual con / escribe tambien', not Fallo(R) and TextoUtf8(U).Contains('// B4'), Copy(R, 1, 300));
  R := Llama('delphi_textedit', ['path', Barra(Fuera + '\x.txt'), 'create', True, 'content', 'x']);
  // COMO FUERA, la jaula (GUARD-002, SR_JAIL_FMT) que dice el docstring: rechazado a secas pasaba con cualquier negativa
  // (revisor de baterias de la 1.27)
  Check('B5 control: con / FUERA de la jaula sigue negada como fuera', Rechazado(R) and Es(R, SR_JAIL_FMT) and
    not Existe(Fuera + '\x.txt') and not Es(R, SR_SUSTITUCION_CARPETA_REAL_FMT), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Barra(U)]);
  Check('B6 control: delphi_read con / lee', R.Contains('unit UBarra'), Copy(R, 1, 300));
end;

initialization
  Apunta('rutas_con_barra_1211', 'rutas con barra 1.21.1', TRutasConBarra1211);

end.
