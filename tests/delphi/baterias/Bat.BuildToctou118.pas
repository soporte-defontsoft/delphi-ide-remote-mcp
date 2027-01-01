unit Bat.BuildToctou118;

{ TOCTOU entre el escaneo compile-only del .dproj y msbuild (revisor 1.18.0: M1 / cobertura C2).

  En f0557ab el escaneo (DprojBuildHazard) corria ANTES de GBuildLock y SIN
  EnterFileEdit; msbuild re-lee el .dproj del disco dentro del cerrojo. Una edicion
  del .dproj por una tool (delphi_upload, un git switch..., que toman GLock =
  EnterFileEdit) entre el escaneo y msbuild colaba un <Exec>. El arreglo mueve el
  escaneo DENTRO de GBuildLock + EnterFileEdit, sostenido hasta pasado msbuild:
  msbuild compila los MISMOS bytes que se escanearon.

  La carrera: un build A largo (NO confiado) retiene el turno de GBuildLock; un
  build B de un proyecto victima se encola detras; durante la espera, delphi_upload
  escribe el .dproj de B con un <Target BeforeTargets="Build"><Exec> que SOLO escribe
  un marcador DENTRO de la carpeta de la bateria (bajo mc.RAIZ; nada real, nada fuera).
    - Arreglado: NINGUN marcador, en cualquiera de los dos ordenes posibles -la
      edicion gana el cerrojo y B la rechaza por el escaneo, o B compila limpio y la
      edicion espera a que acabe el build.
    - f0557ab: el marcador APARECE (B compila el .dproj envenenado).
  Mide ademas que la edicion del .dproj ESPERA mientras A corre (serializacion por GLock):
  con el arreglo espera; en f0557ab, no.

  Margenes de tiempo amplios. Si la maquina no da la secuencia -sin RAD Studio, A
  compila demasiado rapido para retener el turno, o B no se encola- la bateria no
  mide nada y sale SIN_CHECKS (no en falso verde). Si salta por "A compilo en Xs",
  sube UNIDADES_A / PROCS_POR_UNIDAD. Limpia su carpeta al acabar.

  De tests\python\test_build_toctou_118.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'toctou-token';
  UNIDADES_A = 40;
  PROCS_POR_UNIDAD = 3500;
  TOKEN_CONFIADO = 'toctou-confiado';

type
  { Lo que contesto un build, y de cuando a cuando. }
  TUnBuild = record
    Desde, Hasta: Double;
    Resp: string;
  end;

  TBuildToctou118 = class(TPrueba)
  strict private
    DeA, DeB: TUnBuild;
    function FaltaRad(const Txt: string): Boolean;
    function Compilo_(const Txt: string): Boolean;
    procedure Construye_(var ACual: TUnBuild; const Proyecto: string; Espera: Double = 0.0);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TBuildToctou118.SitioDelExe: string;
begin
  Result := '';
end;

function TBuildToctou118.FaltaRad(const Txt: string): Boolean;
begin
  Result := Txt.Contains(SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED);
end;

function TBuildToctou118.Compilo_(const Txt: string): Boolean;
begin
  try
    Exit(TJson.Cargado(Txt)['success'].Si);
  except
    Exit(False);
  end;
end;

procedure TBuildToctou118.Construye_(var ACual: TUnBuild; const Proyecto: string; Espera: Double = 0.0);
begin
  if Espera <> 0 then
    Sleep(Round(Espera * 1000));
  ACual.Desde := Segundos;
  ACual.Resp := Llama('delphi_build', ['project', Proyecto, 'config', 'Debug'], 600);
  ACual.Hasta := Segundos;
end;

procedure TBuildToctou118.Mide;
begin
  // unidades del proyecto largo A (sube si tu maquina salta)
  // procedimientos por unidad: compilar A tiene que costar segundos
  // (20x600 compilo en 2.1 s y 40x1500 en 3.9 s en la maquina del autor, 10-oct-2026; con 3.9 s el check de la espera pasaba
  // tambien en f0557ab) B entra tras A: su escaneo (limpio) corre y se encola detras
  var BDelay := 1.0;
  // se inyecta cuando A lleva rato reteniendo el turno
  var InjectDelay := 2.5;
  // A tiene que durar al menos esto: la inyeccion cae en medio, y "la edicion espera" (acaba con A) se separa de "no espera"
  // (acaba en INJECT_DELAY) mas que el margen del check
  var MINA := InjectDelay + 4.0;
  var LA_JAIL := Base + '\jaula';
  CreaCarpeta(LA_JAIL);
  // bajo mc.RAIZ: nada real, nada fuera de la bateria
  var Marker := Base + '\marcador-pwned.txt';
  // Sin AllowBuildScripts: los DOS builds son NO confiados -> corre el escaneo compile-only. ...y un workspace CONFIADO sobre
  // la misma jaula, para el control positivo del veneno (revisor de baterias, 18-oct-2026: tras 2an msbuild se lanza de otra
  // manera, y "ningun marcador" solo mide si el veneno, compilado, lo escribe)
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10#10'[Workspace.Confiado]'#10'Token=%s'#10'Roots=%s'#10'AllowBuildScripts=1'#10, [TOKEN, LA_JAIL, TOKEN_CONFIADO, LA_JAIL]));
  var Port := PuertoLibre;
  ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  // seguro entre hilos: A, B y la inyeccion a la vez
  Cliente(Port, TOKEN, 600);
  // motivo si la maquina no da la secuencia -> fin(sin_checks=SKIP), sin medir
  var Skip: string := '';
  // fixtures: proyecto victima B (limpio) y proyecto largo A (NO confiado)
  var BDIR := LA_JAIL + '\victima';
  var Rb := Llama('delphi_create', ['kind', 'project-console', 'dir', BDIR, 'name', 'BuildB']);
  var ADIR := LA_JAIL + '\larga';
  var Ra := Llama('delphi_create', ['kind', 'project-console', 'dir', ADIR, 'name', 'BuildA']);
  var BDpr := Ficheros(BDIR, 'BuildB.dpr', True);
  var ADpr := Ficheros(ADIR, 'BuildA.dpr', True);
  if (ADpr = nil) or (BDpr = nil) then
  begin
    // lo que es un fallo del servidor (delphi_create, el build de A, el upload) es un FAIL, no un salto: salia SIN CHECKS y en
    // verde. Saltos quedan solo los de la maquina: sin RAD Studio o sin la secuencia de tiempos (revisor de baterias de la
    // 1.27)
    Check('fixture: delphi_create deja los proyectos A y B', False, Format('A=%s B=%s', [Copy(Ra, 1, 120), Copy(Rb, 1, 120)]));
  end
  else
  begin
    var BProj := BDpr[0].Substring(0, Length(BDpr[0]) - 4) + '.dproj';
    var AProj := ADpr[0].Substring(0, Length(ADpr[0]) - 4) + '.dproj';
    var ASRC := ExtractFileDir(ADpr[0]);
    // Engordar A: unidades triviales VALIDAS, todas en el uses del .dpr, para que compilar A tarde segundos y retenga el turno
    // de GBuildLock. El .dpr lo escribe la bateria (es su carpeta); no se mide ninguna tool al prepararlo.
    var Usos: TArray<string> := ['System.SysUtils'];
    for var U := 0 to UNIDADES_A - 1 do
    begin
      var Nombre := Format('ULarga%.2d', [U]);
      var Cab: TArray<string> := [Format('unit %s;', [Nombre]), 'interface'];
      var Cuerpo: TArray<string> := ['implementation'];
      for var P := 0 to PROCS_POR_UNIDAD - 1 do
      begin
        Cab := Cab + [Format('function F%.2d_%.3d(X: Integer): Integer;', [U, P])];
        Cuerpo := Cuerpo + [Format('function F%.2d_%.3d(X: Integer): Integer;', [U, P])];
        Cuerpo := Cuerpo + ['begin'];
        Cuerpo := Cuerpo + [Format('  Result := X + %d;', [P])];
        for var K := 0 to 5 do
          Cuerpo := Cuerpo + [Format('  Result := Result * 2 - %d + (Result div %d);', [K + 1, K + 2])];
        Cuerpo := Cuerpo + ['end;'];
      end;
      var LasLineas := Cab + Cuerpo + ['end.'];
      Escribe(ASRC + '\' + Nombre + '.pas', Crlf(string.Join(#13#10, LasLineas) + #13#10));
      Usos := Usos + [Format('%s in ''%s.pas''', [Nombre, Nombre])];
    end;
    Escribe(ADpr[0], Crlf('program BuildA;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  ' +
      string.Join(','#13#10'  ', Usos) + ';'#13#10'begin'#13#10'  Writeln(''A'');'#13#10'end.'#13#10));
    // El veneno: un Target que msbuild ejecuta ANTES de Build; SOLO escribe el marcador DENTRO de la carpeta de la bateria
    // (nada real, nada fuera de mc.RAIZ). Va por XML (&gt; &quot;) y lo detecta DprojBuildHazard: con el arreglo, si B llega a
    // escanearlo envenenado, lo rechaza.
    var Poison := Format('  <Target Name="Toctou118" BeforeTargets="Build">'#13#10'    <Exec Command="cmd /c echo ' +
        'pwned&gt; &quot;%s&quot;" />'#13#10'  </Target>'#13#10, [Marker]);
    var Ta := EnHilo(procedure
begin
  Construye_(DeA, AProj);
end);
    var Tb := EnHilo(procedure
begin
  Construye_(DeB, BProj, BDelay);
end);
    Ta.Start;
    Tb.Start;
    // A retiene el turno; B (su escaneo limpio ya corrio) espera en la cola
    Sleep(Round(InjectDelay * 1000));
    var Iny0 := Segundos;
    // Por delphi_upload: delphi_textedit no escribe un .dproj (lo niega) y upload si, entero y con el cerrojo de escritura,
    // como cualquier escritor.
    var Envenenado := Crudo(BProj).Replace('</Project>', AUtf8(Poison) + '</Project>');
    var RIny := Llama('delphi_upload', ['path', BProj, 'offset', 0, 'chunkbase64', DeUtf8(EnBase64(Envenenado))]);
    var Iny1 := Segundos;
    var NegadoPorElRegistro := Es(RIny, SR_SYS_OPERACION_EN_CURSO_FMT);
    var SinTocar := (Crudo(BProj) <> Envenenado);
    // ...y como la escritura de una tool ya no llega (SYS-043), el veneno, a pelo, con B aun en la cola: la segunda barrera es
    // el escaneo DENTRO del cerrojo, y sin esto nada la media (revisor de baterias de la 1.38: el marcador no salia porque no
    // habia veneno, y el control positivo no corria)
    if NegadoPorElRegistro then
    begin
      EscribeCrudo(BProj, Envenenado);
    end;
    Ta.Espera;
    Tb.Espera;
    var A0 := DeA.Desde;
    var A1 := DeA.Hasta;
    var Ar := DeA.Resp;
    var B0 := DeB.Desde;
    var B1 := DeB.Hasta;
    var Br := DeB.Resp;
    var ADur := A1 - A0;
    var PoisonEnDisco := TFile.Exists(BProj) and TextoUtf8(BProj).Contains('Toctou118');
    // 1.29.1 (R3 de A22): B queda apuntado en el registro de las operaciones en curso al pasar la puerta, ANTES de esperar su
    // turno, y una escritura de una tool sobre su .dproj se niega (SYS-043): la ventana que esta bateria abria por el MCP ya
    // no se abre. El escaneo dentro del cerrojo sigue detras, como segunda barrera; por el MCP ya no se llega a el (una
    // escritura a pelo no toma el cerrojo de escritura: mediria otra cosa)
    var R3Niega := Es(RIny, SR_SYS_OPERACION_EN_CURSO_FMT);
    // validez de la secuencia (si no se dio, SIN_CHECKS, nunca falso verde)
    if FaltaRad(Ar) or FaltaRad(Br) then
      Skip := 'no hay RAD Studio en esta maquina'
    else if not Compilo_(Ar) then
      Check('fixture: el build largo A compila', False, Copy(Ar, 1, 200))
    else if not PoisonEnDisco and not R3Niega then
      Check('fixture: la inyeccion entra en el .dproj de B (delphi_upload) o la niega SYS-043', False, Copy(RIny, 1, 160))
    else if ADur < MINA then
      Skip := Format('A compilo en %.1fs (< %.1fs): no retuvo el turno el tiempo necesario; sube UNIDADES_A/PROCS_POR_UNIDAD',
        [ADur, MINA])
    else if Iny0 > A1 then
      Skip := Format('la inyeccion (a +%.1fs) cayo despues de que A acabara (+%.1fs)', [Iny0 - A0, ADur])
    else if B1 < A1 - 1.0 then
      Skip := Format('B no se encolo detras de A (B acabo %.1fs antes que A)', [A1 - B1])
    else
    begin
      // La secuencia se dio: A retuvo el turno, B se encolo, se inyecto en medio.
      var HayMarcador := Existe(Marker);
      Check('TOCTOU build: msbuild NO compila el <Exec> inyectado entre el escaneo y el build', not HayMarcador,
        Format('marcador presente = el .dproj envenenado se compilo (vulnerable, f0557ab). A=%.1fs B=%.1fs ' +
            'inyeccion=[+%.1f,+%.1f]s', [ADur, B1 - B0, Iny0 - A0, Iny1 - A0]));
      if R3Niega then
      begin
        Check('TOCTOU build (1.29.1): la edicion del .dproj de un build en curso la niega el registro de las ' +
            'operaciones en curso (SYS-043) y el .dproj sigue limpio', SinTocar, Copy(RIny, 1, 200));
        Check('TOCTOU build: escrito a pelo con B en la cola, B lo ve al escanear dentro de su turno y no compila',
          Rechazado(Br) and Es(Br, SR_BUILD_HAZARD_FMT), Copy(Br, 1, 300));
      end
      else
      begin
        // Serializacion: con el arreglo, la edicion del .dproj ESPERA a que A suelte el cerrojo de escritura (GLock); en
        // f0557ab no espera y acaba enseguida.
        Check('TOCTOU build: la edicion del .dproj espera a que A suelte el cerrojo', Iny1 >= A1 - 1.5,
          Format('la edicion acabo a +%.1fs y A a +%.1fs (duro %.1fs)', [Iny1 - A0, ADur, Iny1 - Iny0]));
      end;
      // el control positivo: el MISMO .dproj envenenado, de un build confiado
      if not HayMarcador and PoisonEnDisco then
      begin
        var Rc := Cliente(Port, TOKEN_CONFIADO, 600).Call('delphi_build', ['project', BProj, 'config', 'Debug'], 600);
        Check('TOCTOU build (control positivo): confiado, el mismo veneno SI escribe el marcador', Compilo_(Rc) and
          Existe(Marker), Copy(Rc, 1, 300));
        if Existe(Marker) then
          Borra(Marker);
      end;
    end;
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('build_toctou_118', 'build toctou (M1 / C2)', TBuildToctou118);

end.
