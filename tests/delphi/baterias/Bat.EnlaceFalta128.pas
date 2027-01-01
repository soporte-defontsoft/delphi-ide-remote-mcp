unit Bat.EnlaceFalta128;

{ Un enlace Linux que pide una biblioteca que el sysroot NO tiene (C10 del cierre de la 1.28: "ninguna
  bateria provoca un 'cannot find -l'", el C8 de la 1.26). delphi_build mira la salida del enlazador
  (CompletaEnlacesDev, Lsp.BuildRunner): un 'cannot find -lX' cuyo libX.so falta pero cuya version con numero
  SI esta se completa en el SDK y el build se repite; si NO hay ninguna version, lo dice (BUILD-035) y no
  escribe nada en el SDK. Aqui el segundo camino, que no toca el SDK de la maquina: una funcion external de
  'libc10noexiste.so', que ld pide como -lc10noexiste (con 'c10noexiste' a secas dice 'cannot open', medido).
  Necesita un SDK de Linux64 en el IDE (el de por defecto); sin el, NOTA.

    E1 el build falla con el 'cannot find -lc10noexiste' del enlazador
    E2 ...y sdkLinkNote es BUILD-035, que nombra libc10noexiste.so: a esa maquina le falta la libreria
    E3 ...y en el sysroot no nacio ningun libc10noexiste*: este camino no escribe en el SDK

  De tests\python\test_enlace_falta_128.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEnlaceFalta128 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TEnlaceFalta128.Mide;
begin
  Arranca([], 900);
  var Nada: string := '';
  var SDK := SdkPorDefecto(Srv, 'Linux64');
  if SDK = '' then
    Nada := 'el IDE de esta maquina no tiene SDK por defecto para Linux64'
  else
  begin
    var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Falta', 'dir', Jaula + '\Falta']);
    var DPR := Jaula + '\Falta\Falta.dpr';
    var Dproj := Jaula + '\Falta\Falta.dproj';
    Check('preparacion: el proyecto nace', TFile.Exists(DPR) and TFile.Exists(Dproj), Copy(R, 1, 200));
    var ElTexto := TextoUtf8(DPR);
    ElTexto := StringReplace(ElTexto, '  System.SysUtils;',
      '  System.SysUtils;'#10#10'function NoExiste(X: Integer): Integer; cdecl; external ''libc10noexiste.so'' name ' +
          '''c10_no_existe'';', []);
    ElTexto := StringReplace(ElTexto, 'Writeln(''Falta running'');', 'Writeln(''Falta running '', NoExiste(1));', []);
    EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(ElTexto));
    Llama('delphi_config', ['command', 'add-platform', 'project', Dproj, 'platform', 'Linux64']);
    R := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'sdk', SDK], 900);
    var J := TJson.De(R);
    var Errores := string.Join(#10, J['errors'].Textos);
    // el ld de GNU (Delphi 13.1) o lld (13.2), cada uno con sus palabras: las dos las lee el servidor (LibreriasQueNoEncuentra)
    Check('E1 el build falla con el "cannot find -lc10noexiste" del enlazador', J['success'].No and
      TraeAlguna(Errores, ['cannot find -lc10noexiste', 'unable to find library -lc10noexiste']), Copy(R, 1, 500));
    var Nota := J['sdkLinkNote'];
    Check('E2 ...y sdkLinkNote es BUILD-035, que nombra libc10noexiste.so (falta la libreria en esa maquina)',
      Abre(Nota.Txt, SN_BUILD_DEVLINK_MISSING_FMT) and Nota.Trae('libc10noexiste.so'),
      Dice([Copy(Nota.Txt, 1, 300), Copy(R, 1, 300)]));
    // la carpeta tiene que estar: sin ella el glob no veria nada y E3 pasaria sin medir
    var Sysroot := CarpetaSdks + '\' + SDK + '.sdk';
    var Nacidos := Ficheros(Sysroot, 'libc10noexiste*', True);
    Check(Format('E3 ...y en el sysroot (%s.sdk) no nacio ningun libc10noexiste*', [SDK]), TDirectory.Exists(Sysroot) and
      (Nacidos = nil), Dice([Sysroot, Junta(Copy(Nacidos, 0, 3))]));
    // D10 de la 1.29.3 (opencode, 17-nov): build Linux64 sin Deploy y remote-run corrio el binario del 7-nov sin que nada lo
    // dijera. Un build que SALE bien de una plataforma por PAServer lo dice ahora (BUILD-076); uno de Windows, no
    EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(StringReplace(StringReplace(ElTexto, 'Writeln(''Falta running '', NoExiste(1));',
      'Writeln(''Falta running'');', []), #10#10'function NoExiste(X: Integer): Integer; cdecl; external ' +
          '''libc10noexiste.so'' name ''c10_no_existe'';', '', [])));
    R := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'sdk', SDK], 900);
    J := TJson.De(R);
    Check('E4 un build Linux64 que sale bien, sin Deploy: runNote (BUILD-076) dice que el destino sigue con lo ' +
        'desplegado (ROJO: nada)', J['success'].Si and Abre(J['runNote'].Txt, SN_BUILD_SIN_DESPLEGAR_FMT) and
      J['runNote'].Trae('Linux64'), Copy(R, 1, 600));
    R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 900);
    J := TJson.De(R);
    Check('E5 control: un build Win64 (sin PAServer) no lleva esa nota', J['success'].Si and not J.Trae('runNote'),
      Copy(R, 1, 600));
  end;
  if Nada <> '' then
    NoMide(Nada);
end;

initialization
  Apunta('enlace_falta_128', 'enlace Linux con una libreria que no esta 1.28 (C10)', TEnlaceFalta128);

end.
