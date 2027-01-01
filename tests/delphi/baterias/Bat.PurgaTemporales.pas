unit Bat.PurgaTemporales;

{ E2E battery (V31 de la 1.23): el arranque NO toca ninguna __delphi-temp de una raiz.

  Desde la 1.18.2 (2af) nada del servidor vive en las raices: las capturas, en su casa
  (Lsp.Casa). La purga de las __delphi-temp de las raices solo se llevaba lo que dejaron las
  versiones anteriores - un proceso interno del servidor borrando DENTRO del workspace, que no
  es su casa (David, 11-oct-2026: lo interno vive en la suya) - y con una raiz compartida por
  dos maquinas, lo que el servidor de la otra tuviera a medias (por eso llevaba un corte de una
  hora en las de red). Su propio comentario decia "Retirarla en la 1.19": retirada en la 1.23.
  Lo que quede en una raiz es del operador: oculto en los listados y negado para escribir.

    T1  una __delphi-temp en la raiz, una anidada y una a cinco niveles siguen enteras tras
        arrancar (ROJO contra r1222aw: las vaciaba)
    T2  ...y un junction dentro de una de ellas, y lo de detras, tambien
    T3  control: la purga del arranque SI corrio - la casa del servidor (la __delphi-temp junto
        a su exe) quedo vacia -, asi que T1 y T2 no pasan porque el arranque no haga nada

  Lo que la purga de la casa no cruza enlaces lo mide test_round46 (J2); que solo purga la
  primera instancia viva, test_purga_instancias y test_round46 (T7).

  De tests\python\test_purga_temporales.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

type
  TPurgaTemporales = class(TPrueba)
  strict private
    function Siembra(const Partes: TArray<string>): string;
  public
    procedure Mide; override;
  end;

function TPurgaTemporales.Siembra(const Partes: TArray<string>): string;
begin
  var P := string.Join('\', Partes);
  CreaCarpeta(ExtractFileDir(P));
  EscribeDos(P, 'x');
  Result := P;
end;

procedure TPurgaTemporales.Mide;
begin
  var SRV_ := Base + '\srv';
  // su propia copia, fuera de las raices: el compilado no se ejecuta en su sitio
  var Root := Base + '\raiz';
  var Victima := Base + '\victima';
  var Arriba := Siembra([Root, TEMPORALES, 'agente', 'desktop', 'cap.png']);
  var Anidada := Siembra([Root, 'proy', 'sub', TEMPORALES, 'viejo.png']);
  var Honda := Siembra([Root, 'a', 'b', 'c', 'd', TEMPORALES, 'log.txt']);
  var VictimaLeido := Siembra([Victima, 'no-tocar.txt']);
  var Enlace := Root + '\proy\sub\' + TEMPORALES + '\lnk';
  Ejecuta(['cmd', '/c', 'mklink', '/J', Enlace, Victima]);
  // (revisor de baterias, 18-oct-2026) si el mklink no la creaba, "sigue el enlace" no mediria nada
  Check('fixture: junction dentro de una temporal de la raiz, hacia la victima', EsEnlace(Enlace), Enlace);
  // la casa del servidor de esta bateria: la __delphi-temp junto a su exe (el control)
  var Migaja := Siembra([SRV_, TEMPORALES, 'de-la-vez-anterior.txt']);
  // respondio: el arranque ya paso
  Arranca(['DELPHI_MCP_ROOTS=' + Root]);
  Sleep(500);
  try
    Check('T3 control: la purga del arranque corrio (la casa del servidor quedo vacia)', not Existe(Migaja), Migaja);
    Check('T1 la __delphi-temp de la raiz sigue entera', Existe(Arriba), Arriba);
    Check('T1 ...una anidada tambien', Existe(Anidada), Anidada);
    Check('T1 ...y una a cinco niveles', Existe(Honda), Honda);
    Check('T2 un junction dentro de una de ellas sigue, y lo de detras', EsEnlace(Enlace) and Existe(VictimaLeido), Enlace);
  finally
    Cierra(Srv);
    if EsEnlace(Enlace) then
    begin
      // quita el junction, nunca lo que hay detras
      Borra(Enlace);
    end;
  end;
end;

initialization
  Apunta('purga_temporales', 'purga-temporales battery (V31)', TPurgaTemporales);

end.
