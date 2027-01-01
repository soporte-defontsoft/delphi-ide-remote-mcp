unit Bat.StylesBloqueado129;

{ 1.29 (I14-b de la depuracion de la 1.23): delphi_styles build armaba su respuesta y solo al final le daba a
  Ret la lista de convertidos (Arr) y cada entrada (E): si leer, escribir o colocar un estilo lanzaba antes, esa
  parte se perdia. Ahora cada pieza tiene su propietario desde que nace. La fuga no se ve desde fuera; lo que se
  mide aqui es el CAMINO de la excepcion, que no recorria ninguna bateria: un .style que otro proceso tiene abierto
  en exclusiva.

    S1 build con un .style bloqueado en exclusiva: contesta un error (no se cuelga ni cae)
    S2 ...y el servidor sigue contestando
    S3 control: liberado, el mismo build convierte

  De tests\python\test_styles_bloqueado_129.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TStylesBloqueado129 = class(TPrueba)
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStylesBloqueado129.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

procedure TStylesBloqueado129.Mide;
begin
  var STY := Jaula + '\Estilos';
  CreaCarpeta(STY);
  Escribe(STY + '\Uno.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'uno'
        Visible = False
      end
    end

    ''');
  Arranca([], 180);
  // GENERIC_READ, sin compartir nada (share 0), OPEN_EXISTING
  var H := Cogido(STY + '\Uno.style');
  Check('preparacion: el .style queda abierto en exclusiva', H <> nil);
  var R: string;
  try
    R := Llama('delphi_styles', ['path', STY, 'command', 'build'], 120);
    Check('S1 build con el .style bloqueado: un error, no un cuelgue', not SinRespuesta(R) and
      (Fallo(R) or R.Contains('"ok":false')), Copy(R, 1, 300));
    R := Llama('delphi_list', ['root', Jaula]);
    Check('S2 ...y el servidor sigue contestando', not Fallo(R) and (TJson.De(R)['total'].Num >= 0), Copy(R, 1, 200));
  finally
    H.Free;
  end;
  R := Llama('delphi_styles', ['path', STY, 'command', 'build'], 120);
  Check('S3 control: liberado, el mismo build convierte', R.Replace(' ', '').Contains('"ok":true') and
    TFile.Exists(STY + '\Uno.bin.style'), Copy(R, 1, 300));
end;

initialization
  Apunta('styles_bloqueado_129', 'styles build con un estilo bloqueado (1.29)', TStylesBloqueado129);

end.
