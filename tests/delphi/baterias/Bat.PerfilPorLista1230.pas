unit Bat.PerfilPorLista1230;

{ Un perfil se lee solo si el IDE lo lista, y delphi_desktop juzga su nombre en la puerta (V8 de la 1.23).

  delphi_desktop no pasaba su "profile" por la regla del nombre de la puerta -la de delphi_build y
  delphi_paserver, que la descripcion de "profile" promete para los tres-, y el lector de un perfil
  (Lsp.Discovery.HostDePerfil y PlataformaDePerfil) componia la ruta del .profile con lo tecleado: con
  un '..' miraba cualquier .profile del disco, fuera de la jaula, y la negativa decia si existia (PAS-054,
  "no lo pude leer") o no (PAS-053). Medido en vivo contra r1222br (25-oct-2026). Ahora el lector solo
  abre el .profile de un perfil que el IDE lista, por su nombre de la lista (eso lo mide DUnitX,
  TPerfilPorLaListaTests), y la puerta de delphi_desktop tiene la regla.

  Sin PAServer ni red: paclient es tests/python/paclient_stub.py (DELPHI_MCP_PACLIENT), que apunta cada llamada,
  y el perfil vive en un APPDATA de prueba (mc.appdata_perfil) con un host que no es de nadie.

    P1  desktop con un perfil que sube con ..\ hasta un .profile plantado FUERA -> PAS-015 (la puerta),
        nunca PAS-054
    P2  ...hasta uno que NO existe -> la MISMA negativa (no hay oraculo)
    P3  desktop con un nombre con espacios y signos -> PAS-015, como delphi_paserver (P3b) y
        delphi_build (P3c)
    P4  (control) un perfil que el IDE lista, escrito con otras mayusculas, pasa la puerta y el juez
        de su host, y a paclient llega con SU nombre, el de la lista

  Mutante: produccion (el build sin el arreglo): P1 y P3 rojos (P1 contesta PAS-054).

  De tests\python\test_perfil_por_lista_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PERFIL = 'PerfilV8';

type
  TPerfilPorLista1230 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TPerfilPorLista1230.Mide;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  // el nodo viaja con el servidor (Lsp.RemoteRun: ServerDir('node')); sin el, desktop contesta DESK-021 antes de llamar a
  // paclient y P4b no mide nada
  NodoJunto(Base + '\srv', NODOS);
  var AD := AppdataPerfil(Base, PERFIL, '192.0.2.1', 'Linux64');
  var Host := '192.0.2.1';
  Escribe(Fuera + '\sonda.profile', Crlf('sonda de V8, inerte'#10));
  var LOG := Base + '\paclient.log';
  var Stub := PaclientFalso;
  Arranca(['APPDATA=' + AD, 'DELPHI_MCP_REMOTE_HOSTS=' + Host, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=all', 'DELPHI_MCP_DESKTOP_HOSTS=*', 'DELPHI_MCP_PACLIENT=' + Stub, 'MCP_STUB_SCRATCH=' +
    Base + '\destino', 'MCP_STUB_LOG=' + LOG], 300);
  var M := TRegEx.Match(Llama('delphi_installs', []), '"version"\s*:\s*"(\d+\.\d+)"');
  var VER: string;
  if M.Success then
    VER := M.Groups[1].Value
  else
    VER := '';
  var Perfiles := AD + '\Embarcadero\BDS\' + VER;
  Check('P0 fixture: la carpeta de perfiles de prueba tiene el perfil, y la sonda esta FUERA', (VER <> '') and
    TFile.Exists(Perfiles + '\' + PERFIL + '.profile') and TFile.Exists(Fuera + '\sonda.profile'), VER);
  var Sube := ExtractRelativePath(Perfiles + '\', Fuera + '\sonda');
  var Nada := ExtractRelativePath(Perfiles + '\', Fuera + '\nada');
  Check('P0b fixture: la ruta sube con ..', Sube.StartsWith('..'), Sube);
  var R1 := Llama('delphi_desktop', ['command', 'status', 'profile', Sube]);
  Check('P1 desktop con un perfil que sube hasta un .profile de FUERA: la regla del nombre (PAS-015), sin decir si existe',
    Rechazado(R1) and Es(R1, SR_PASERVER_NAME_FMT) and not Es(R1, SR_PROFILE_NO_LEIDO_FMT), Copy(R1, 1, 300));
  var R2 := Llama('delphi_desktop', ['command', 'status', 'profile', Nada]);
  Check('P2 ...y hasta uno que no existe: la MISMA negativa (no hay oraculo)', Es(R2, SR_PASERVER_NAME_FMT) and
    (R2.Replace(Nada, '#') = R1.Replace(Sube, '#')), Copy(R2, 1, 300));
  var R3 := Llama('delphi_desktop', ['command', 'status', 'profile', 'mal nombre!']);
  Check('P3 desktop con un nombre con espacios y signos: PAS-015', Rechazado(R3) and Es(R3, SR_PASERVER_NAME_FMT),
    Copy(R3, 1, 300));
  var R3b := Llama('delphi_paserver', ['command', 'test-connection', 'profile', 'mal nombre!']);
  Check('P3b ...la misma que delphi_paserver', Es(R3b, SR_PASERVER_NAME_FMT), Copy(R3b, 1, 300));
  var R3c := Llama('delphi_build', ['project', Jaula + '\x.dproj', 'platform', 'Linux64', 'profile', 'mal nombre!']);
  Check('P3c ...y que delphi_build', Es(R3c, SR_PASERVER_NAME_FMT), Copy(R3c, 1, 300));
  if Existe(LOG) then
    Borra(LOG);
  var R4 := Llama('delphi_desktop', ['command', 'status', 'profile', PERFIL.ToUpper], 120);
  var Llamadas: TArray<string>;
  if Existe(LOG) then
    Llamadas := Lineas(TextoUtf8(LOG))
  else
    Llamadas := nil;
  var PerfilesLeido := Ordena(SinRepetir(Cada(LosQue(Llamadas, function(const L: string): Boolean
begin
  Result := L.Trim <> '';
end), function(L: string): string
begin
  Result := L.Substring(L.LastIndexOf(' ') + 1).Trim(['"']);
end)));
  var Negativas: TArray<string> := [SR_PASERVER_NAME_FMT, SR_PROFILE_NO_EXISTE_FMT, SR_PROFILE_NO_LEIDO_FMT,
    SR_PROFILE_SIN_HOST_FMT];
  Check('P4 (control) el perfil que el IDE lista, con otras mayusculas: pasa la puerta y el juez de su host',
    not Alguno(Negativas, function(const N: string): Boolean
begin
  Result := Es(R4, N);
end), Copy(R4, 1, 300));
  Check('P4b ...y a paclient llega con SU nombre, el de la lista', Iguales(PerfilesLeido, [PERFIL]),
    Dice([Copy(Junta(Llamadas), 1, 400)]));
end;

initialization
  Apunta('perfil_por_lista_1230', 'perfil por lista 1230', TPerfilPorLista1230);

end.
