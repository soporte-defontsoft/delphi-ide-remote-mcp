unit Bat.QuitaCarpeta128;

{ Quitar una carpeta VACIA aguanta a un lector de un instante (C30 de la 1.28).

  LA politica de reintentos (Lsp.Guard.ConReintentos: 5, 32 y 33, cinco intentos de 100 ms) la tenian el
  renombre y QuitaCarpetasCreadas; quitar una carpeta vacia estaba a pelo en seis sitios (el borrado de una
  carpeta vacia de delphi_delete, la mezcla de un move, el borrador de arboles, la papelera que se vacia, la
  carpeta que paclient deja en la de SDKs). Ahora es UNA (QuitaCarpetaConReintentos).

    Q1 delphi_delete de una carpeta vacia que otro proceso tiene abierta sin compartir el borrado y suelta
       a los 250 ms: se quita y lo dice (ROJA contra la 1.27.1: "no se deja quitar" y se queda)

  De tests\python\test_quita_carpeta_128.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TQuitaCarpeta128 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TQuitaCarpeta128.Mide;
begin
  Arranca;
  // el servidor despierto: el borrado llega en milisegundos
  Llama('delphi_workspace', []);
  // cuanto tarda uno sin nadie delante: si con carga pasa de lo que se retiene, al llegar ya estaria suelta y no habria
  // reintento que medir (revisor de baterias de la 1.38)
  var Libre := Jaula + '\Libre';
  CreaCarpeta(Libre);
  var T0 := Segundos;
  Llama('delphi_delete', ['path', Libre]);
  var Tarda := Segundos - T0;
  var D := Jaula + '\Vacia';
  CreaCarpeta(D);
  // el lector de un instante: la carpeta abierta SIN compartir el borrado, soltada a los 250 ms
  var H := CreateFile(PChar(D), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  Check('preparacion: la carpeta se abre sin compartir el borrado', H <> INVALID_HANDLE_VALUE);
  var Suelta := EnHilo(procedure
    begin
      Sleep(250);
      CloseHandle(H);
    end);
  Suelta.Start;
  var R := Llama('delphi_delete', ['path', D]);
  Suelta.Espera;
  Check('Q1 delphi_delete de una carpeta vacia retenida un instante: se quita y lo dice',
    Es(R, SN_FILE_DELETE_EMPTY_OK_FMT) and not Existe(D), Copy(R, 1, 400));
  if Tarda > 0.2 then
    Writeln(Format('NOTA: Q1 no midio el reintento: un borrado sin nadie delante tardo %.2f s, y la carpeta se retiene 0,25',
      [Tarda]));
end;

initialization
  Apunta('quita_carpeta_128', 'quitar una carpeta vacia aguanta a un lector de un instante 1.28 (C30)', TQuitaCarpeta128);

end.
