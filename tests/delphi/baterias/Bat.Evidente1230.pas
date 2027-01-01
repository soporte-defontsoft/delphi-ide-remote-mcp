unit Bat.Evidente1230;

{ Arreglos evidentes pequenos de la 1.23 (V15, V35, V16). Cada caso, medido en produccion
  antes de arreglarlo (24-oct-2026):

    E1  V15: delphi_build target=Deploy de Win64 sin perfil en la llamada, el proyecto ni el
        IDE (este registro no tiene Default_Win64): BUILD-058 antes de msbuild, nada compilado
        y los perfiles que despliegan la plataforma. Con su manifiesto paraba en "Missing
        profile name" de msbuild (en Linux64, tras 41 s compilando)...
    E1b ...y sin manifiesto, en MSB4057 "The target Deploy does not exist", que no dice que
        falta un perfil
    E1c ...pero Windows con BT_BuildType=AppStore (el paquete de la Store) no pide perfil en el
        juez (_VerifyProfile de CodeGear.Profiles.Targets; CodeGear.Deployment.Targets incluso lo
        VACIA y empaqueta un MSIX en local): ni BUILD-058 ni la negativa de _VerifyProfile (David:
        "Win32 y 64 no necesitan profile?"; rojo contra r1222ay, que lo negaba). Lo que pase despues
        es el empaquetado (aqui, PAClient E0002 sin MakeAppxPath en el IDE), no la puerta
    E2  V35: un escritor del .dproj (add-searchpath) en un .dproj MIXTO (LF con una linea
        CRLF): lo que no toca, byte a byte, y lo nuevo con el dominante. Dejaba en CRLF la
        linea LF de delante del bloque insertado (PatchSaveConSuSalto pasaba lo nuevo al
        dominante solo si el fichero no tenia ningun CRLF)
    E3  V16 (Hermes, 22-oct): el .res de version, uno para las plataformas que comparten
        carpeta: un Build de Linux64 lo deja sin recursos (32 bytes) y lo dice, BUILD-059,
        una vez; un Make de Win64 no lo rehace (el exe sin icono ni version) y lo dice,
        BUILD-060; un Build lo rehace y calla. Callaba
    E4  V21 (25-oct): un move de una carpeta con su papelera dentro: la papelera viaja con
        ella (el move es un renombre) y la copia de seguridad del move no la duplica. Salia
        una papelera DENTRO de la papelera, con las copias de la carpeta otra vez

  Mutante: produccion antes de este bloque (r1222av): E1, E1b, E2 y E3 rojos; E4, contra r1222cc.

  De tests\python\test_evidente_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEvidente1230 = class(TPrueba)
  strict private
    Rdproj: string;
    function Tam(const P: string): Integer;
    function Build(const Plat: string; const Target: string): string;
  public
    procedure Mide; override;
  end;

function TEvidente1230.Tam(const P: string): Integer;
begin
  if TFile.Exists(P) then
    Result := Length(Crudo(P))
  else
    Result := -1;
end;

function TEvidente1230.Build(const Plat: string; const Target: string): string;
begin
  Result := Llama('delphi_build', ['project', Rdproj, 'platform', Plat, 'config', 'Debug', 'target', Target], 900);
end;

procedure TEvidente1230.Mide;
var
  DelIde: string;
  R: string;
begin
  Arranca([], 900);
  try
    // E1, E1b el juez de "no hay perfil del IDE para Win64": el registro que ve este servidor la version, la de la instalacion
    // activa del servidor bajo prueba (su delphi_installs), no '37.0' a mano: en otro Delphi se miraba la clave de otro y E1
    // se media con un perfil que si estaba (revisor de baterias de la 1.27; como test_deploy_remotehost)
    var VER := InstalacionActiva(Srv)['version'];
    try
      DelIde := ValorDelIde('RemoteProfiles', 'Default_Win64');
    except
      DelIde := '';
    end;
    if DelIde <> '' then
      Writeln(Format('NOTA: E1/E1b no se miden: este registro tiene perfil del IDE para Win64 (%s)', [DelIde]))
    else
    begin
      var Sdir := Jaula + '\sinmanifiesto';
      Llama('delphi_create', ['kind', 'project-console', 'name', 'Sm', 'dir', Sdir]);
      R := Llama('delphi_build', ['project', Sdir + '\Sm.dproj', 'platform', 'Win64', 'config', 'Debug', 'target', 'Deploy'],
        600);
      Check('E1b Deploy Win64 sin perfil ni manifiesto: BUILD-058 (no MSB4057), nada compilado',
        Abre(R, SR_BUILD_DEPLOY_SIN_PERFIL_FMT) and not R.Contains('MSB4057') and (Tam(Sdir + '\Win64\Debug\Sm.exe') < 0),
        Copy(R, 1, 400));
      var Ddir := Jaula + '\conmanifiesto';
      Llama('delphi_create', ['kind', 'project-console', 'name', 'Dm', 'dir', Ddir]);
      var Ddproj := Ddir + '\Dm.dproj';
      R := Llama('delphi_config', ['command', 'add-deployfile', 'project', Ddproj, 'platform', 'Win64', 'file', Ddir +
        '\Dm.dpr']);
      Check('E1 previo: add-deployfile deja el manifiesto', TFile.Exists(Ddir + '\Dm.deployproj'), Copy(R, 1, 300));
      R := Llama('delphi_build', ['project', Ddproj, 'platform', 'Win64', 'config', 'Debug', 'target', 'Deploy'], 600);
      // 'Profiles that deploy %s:' de su formato, con la plataforma
      var PerfilesDe := TrozoDeFormato(SR_BUILD_DEPLOY_SIN_PERFIL_FMT, 1, ['Win64']);
      Check('E1 Deploy Win64 sin perfil en ningun sitio y con manifiesto: BUILD-058 antes de msbuild (no "Missing ' +
          'profile name"), nada compilado, y nombra la plataforma', Abre(R, SR_BUILD_DEPLOY_SIN_PERFIL_FMT) and
        not R.Contains('Missing profile name') and R.Contains(PerfilesDe) and (Tam(Ddir + '\Win64\Debug\Dm.exe') < 0),
        Copy(R, 1, 400));
      R := Llama('delphi_config', ['command', 'set-property', 'project', Ddproj, 'name', 'BT_BuildType', 'value', 'AppStore',
        'platform', 'Win64']);
      Check('E1c previo: BT_BuildType=AppStore en Win64', not Fallo(R), Copy(R, 1, 300));
      R := Llama('delphi_build', ['project', Ddproj, 'platform', 'Win64', 'config', 'Debug', 'target', 'Deploy'], 600);
      Check('E1c Deploy Win64 AppStore sin perfil: como el juez del IDE, sin negativa de perfil (ni BUILD-058 ni la de ' +
          '_VerifyProfile)', not Abre(R, SR_BUILD_DEPLOY_SIN_PERFIL_FMT) and
        not R.Contains('Unable to get a valid profile') and R.Contains('"target":"Deploy"'), Copy(R, 1, 400));
    end;
    // E2
    var Xdir := Jaula + '\mixto';
    Llama('delphi_create', ['kind', 'project-console', 'name', 'Mx', 'dir', Xdir]);
    var Xdproj := Xdir + '\Mx.dproj';
    var B := Crudo(Xdproj).Replace(#13#10, #10);
    var I := B.IndexOf('<ProjectGuid>');
    var J := B.IndexOf(#10, I);
    // la linea del ProjectGuid, la unica en CRLF
    B := Copy(B, 1, J) + #13 + B.Substring(J);
    EscribeCrudo(Xdproj, B);
    R := Llama('delphi_config', ['command', 'add-searchpath', 'project', Xdproj, 'path', Xdir]);
    var D := Crudo(Xdproj);
    var Crlf_ := LosQue(D.Split([#10]), function(const Ln: string): Boolean
begin
  Result := Ln.EndsWith(#13);
end);
    Check('E2 add-searchpath en un .dproj LF con una linea CRLF: anadido, y la unica CRLF sigue siendo la del ' +
        'ProjectGuid (la de delante del bloque se quedaba en CRLF)', Abre(R, SN_CONFIG_PATH_ADDED_FMT) and
      (Length(Crlf_) = 1) and Crlf_[0].Contains('<ProjectGuid>') and D.Contains('DCC_UnitSearchPath'),
      Dice([Copy(R, 1, 200), Junta(Crlf_)]));
    // E3
    var Rdir := Jaula + '\res';
    Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Rs', 'dir', Rdir]);
    Rdproj := Rdir + '\Rs.dproj';
    var RES := Rdir + '\Rs.res';
    R := Build('Win64', 'Build');
    Check('E3 previo: Build Win64 deja el .res con sus recursos, sin nota', TJson.De(R)['success'].Si and (Tam(RES) > 32) and
      not TJson.De(R).Trae('resNote'), Dice([Tam(RES), Copy(R, 1, 300)]));
    // el Build de Linux64 va sin sdk=: con el SDK que el IDE tiene por defecto para Linux64, que se le pregunta antes
    // (delphi_paserver profiles). Sin ninguno Linux64 no se compila aqui, y lo que sigue (el .res que deja vacio) no se puede
    // montar: NOTA (compilaba a ciegas y salia rojo)
    if SdkPorDefecto(Srv, 'Linux64') <> '' then
    begin
      Llama('delphi_config', ['command', 'add-platform', 'project', Rdproj, 'platform', 'Linux64']);
      R := Build('Linux64', 'Build');
      Check('E3 Build Linux64: deja el .res SIN recursos y lo dice (BUILD-059), con el Make y el Build de Windows',
        TJson.De(R)['success'].Si and (Tam(RES) = 32) and Abre(TJson.De(R)['resNote'].Txt, SN_BUILD_RES_SIN_RECURSOS_FMT) and
        TJson.De(R)['resNote'].Trae('target=Build'), Dice([Tam(RES), Copy(R, 1, 500)]));
      R := Build('Linux64', 'Build');
      Check('E3 ...otro Build Linux64 con el .res ya vacio: no lo repite', TJson.De(R)['success'].Si and
        not TJson.De(R).Trae('resNote'), Copy(R, 1, 400));
      R := Build('Win64', 'Make');
      Check('E3 Make Win64 con el .res vacio: no lo rehace y lo dice (BUILD-060)', TJson.De(R)['success'].Si and
        (Tam(RES) = 32) and Abre(TJson.De(R)['resNote'].Txt, SN_BUILD_RES_SIN_RECURSOS_MAKE_FMT),
        Dice([Tam(RES), Copy(R, 1, 500)]));
      R := Build('Win64', 'Build');
      Check('E3 Build Win64: lo rehace (con recursos) y calla', TJson.De(R)['success'].Si and (Tam(RES) > 32) and
        not TJson.De(R).Trae('resNote'), Dice([Tam(RES), Copy(R, 1, 400)]));
    end
    else
      Writeln('NOTA: E3 (Linux64) no se mide: el IDE de esta maquina no tiene SDK por defecto para Linux64');
    // E4
    var Mdir := Jaula + '\conpapelera';
    CreaCarpeta(Mdir);
    Escribe(Mdir + '\a.txt', Crlf('uno'#10));
    Llama('delphi_textedit', ['path', Mdir + '\a.txt', 'old', 'uno', 'new', 'dos']);
    var Propia := Ficheros(Mdir + '\' + PAPELERA, 'a.txt', True);
    Check('E4 previo: la carpeta tiene su papelera, con la copia de a.txt', Length(Propia) = 1, Junta(Propia));
    var Dest := Jaula + '\movida\conpapelera';
    R := Llama('delphi_move', ['path', Mdir, 'dest', Dest]);
    var Seguridad := Jaula + '\' + PAPELERA;
    var Copia := Ficheros(Seguridad, 'a.txt', True);
    var Anidadas := LosQue([Seguridad] + Debajo(Seguridad, True), function(const Ruta: string): Boolean
begin
  Result := (Ruta <> Seguridad) and (ExtractFileName(Ruta).ToLower = PAPELERA.ToLower);
end);
    // (desde la 1.30, informes de Fable: un move a un dest que no existe es un renombrado y no copia nada; la copia de
    // seguridad, y con ella V21, la lleva la MEZCLA - E4b)
    Check('E4 move de una carpeta con su papelera dentro: la papelera viaja con ella, y un renombrado no deja copia de ' +
        'seguridad', Abre(R, SK_MOVE_MOVIDO_FMT) and (Length(Copia) = 0) and (Anidadas = nil) and
      (Length(Ficheros(Dest + '\' + PAPELERA, 'a.txt', True)) = 1), Dice([Copy(R, 1, 300), Junta(Copia), Junta(Anidadas)]));
    var Mdir2 := Jaula + '\conpapelera2';
    CreaCarpeta(Mdir2);
    Escribe(Mdir2 + '\b.txt', Crlf('uno'#10));
    Llama('delphi_textedit', ['path', Mdir2 + '\b.txt', 'old', 'uno', 'new', 'dos']);
    var Dest2 := Jaula + '\yaesta';
    CreaCarpeta(Dest2);
    Escribe(Dest2 + '\otro.txt', Crlf('o'#10));
    R := Llama('delphi_move', ['path', Mdir2, 'dest', Dest2]);
    Copia := LosQue(Ficheros(Seguridad, 'b.txt', True), function(const C: string): Boolean
begin
  Result := C.Contains('conpapelera2');
end);
    Anidadas := LosQue([Seguridad] + Debajo(Seguridad, True), function(const Ruta2: string): Boolean
begin
  Result := (Ruta2 <> Seguridad) and (ExtractFileName(Ruta2).ToLower = PAPELERA.ToLower);
end);
    Check('E4b la MEZCLA en una carpeta que ya existe: su copia de seguridad tiene b.txt y ninguna papelera dentro ' +
        '(V21: salia la de la carpeta otra vez)', Abre(R, SK_MOVE_MOVIDO_FMT) and (Length(Copia) = 1) and (Anidadas = nil),
      Dice([Copy(R, 1, 300), Junta(Copia), Junta(Anidadas)]));
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('evidente_1230', 'arreglos evidentes pequenos 1230 (V15, V35, V16, V21)', TEvidente1230);

end.
