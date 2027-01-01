unit Bat.PlataformaComando1230;

{ A14 de la 1.23: LA plataforma de un comando de config.

  K1: add-searchpath, set-sdk, set-profile, add-deployfile y set-property
  escribian para una plataforma que el proyecto NO declara (un grupo de
  Android64 en un proyecto solo de Windows), y set-sdk contestaba "The project
  will compile Linux64 with SDK ..." - lo que el build niega despues (BUILD-046).
  Ahora preguntan al juez del build (PlataformaNoDeclarada); quitar no.
  K2: "no es una plataforma de Delphi" salia con cuatro codigos segun el comando
  (CFG-007, CFG-078, CFG-082, CFG-024) y un quinto en el build (BUILD-003); ahora
  uno, con las validas, el de NegativaDePlataforma.

    P1 escribir para una plataforma no declarada se niega con el texto del build,
       y el .dproj queda como estaba, en cada comando (ROJO hasta la 1.23)
    P2 (guarda) quitar si: remove-searchpath con esa plataforma no se niega por eso
    P3 "Win99" da el MISMO texto en los diez comandos y en delphi_build (ROJO hasta
       la 1.23)

  De tests\python\test_plataforma_comando_1230.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPlataformaComando1230 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TPlataformaComando1230.Mide;
var
  Args: TJson;
  Cmd: string;
  R: string;
begin
  var Notas: TArray<string> := nil;
  Arranca([], 300);
  var Proy := Jaula + '\P';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', Proy]);
  var Dproj := Proy + '\P.dproj';
  var Lib := Jaula + '\lib';
  CreaCarpeta(Lib);
  var Fich := Proy + '\datos.txt';
  EscribeDos(Fich, 'x');
  // un SDK de Linux de ESTA maquina y su perfil (lo que dice delphi_paserver, no una lista)
  var Sdk: string := '';
  var Perfil: string := '';
  try
    for var S in TJson.Cargado(Llama('delphi_paserver', ['command', 'profiles']))['sdks'].Lista do
    begin
      if S['glibc'].Algo and S['profile'].Algo then
      begin
        Sdk := S.Debe('name').Txt;
        Perfil := S.Debe('profile').Txt;
        Break;
      end;
    end;
  except
  end;
  var MasCmd: TArray<string> := nil;
  var MasArgs: TArray<TJson> := nil;
  if Sdk <> '' then
    begin
    MasCmd := ['set-sdk', 'set-profile'];
    MasArgs := [Dic(['platform', 'Linux64', 'sdk', Sdk]), Dic(['platform', 'Linux64', 'profile', Perfil])];
  end
  else
    Notas := Notas + ['set-sdk y set-profile sin medir: esta maquina no tiene un SDK de Linux con perfil'];
  var Malos: TArray<string> := nil;
  var LosCmd1: TArray<string> := ['add-searchpath', 'add-deployfile', 'set-property'] + MasCmd;
  var LosArgs1: TArray<TJson> := [Dic(['platform', 'Android64', 'path', Lib]), Dic(['platform', 'OSX64', 'path', Fich]),
    Dic(['platform', 'Linux64', 'name', 'PF_X', 'value', 'x'])] + MasArgs;
  for var N1 := 0 to High(LosCmd1) do
  begin
    Cmd := LosCmd1[N1];
    Args := LosArgs1[N1];
    var Antes := Crudo(Dproj);
    R := Llama('delphi_config', Con(Args, ['command', Cmd, 'project', Dproj]));
    if not (Es(R, SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT) and (Crudo(Dproj) = Antes)) then
      Malos := Malos + [Junta([Cmd, Copy(R, 1, 120)])];
  end;
  Check(Format('P1 escribir para una plataforma que el proyecto no declara se niega (el juez del build) y el .dproj no ' +
      'cambia (%d comandos)', [Length(LosCmd1)]), Malos = nil, Junta(Malos));
  R := Llama('delphi_config', ['command', 'remove-searchpath', 'project', Dproj, 'platform', 'Android64', 'path', Lib]);
  Check('P2 (guarda) quitar si: remove-searchpath con una plataforma no declarada no se niega por eso',
    Abre(R, SN_CONFIG_PATH_ABSENT_FMT) and not Es(R, SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT), Copy(R, 1, 200));
  // ...llega al comando: su respuesta es la de quitar una ruta que no esta (SN_CONFIG_PATH_ABSENT_FMT); "no BUILD-046" pasaba
  // con cualquier otra negativa o sin respuesta (revisor de baterias de la 1.27)
  var Textos := TJSONObject.Create;
  var LosCmd2: TArray<string> := ['add-platform', 'remove-platform', 'add-searchpath', 'remove-searchpath', 'set-sdk',
    'set-profile', 'add-deployfile', 'remove-deployfile', 'set-active', 'get-property'];
  var LosArgs2: TArray<TJson> := [Dic([]), Dic([]), Dic(['path', Lib]), Dic(['path', Lib]), Dic(['sdk', 'x.sdk']),
    Dic(['profile', 'x']), Dic(['path', Fich]), Dic(['path', Fich]), Dic([]), Dic(['name', 'PF_X'])];
  for var N2 := 0 to 9 do
  begin
    Cmd := LosCmd2[N2];
    Args := LosArgs2[N2];
    R := Llama('delphi_config', Con(Args, ['command', Cmd, 'project', Dproj, 'platform', 'Win99']));
    Anade(Textos, [Cmd, R]);
  end;
  Anade(Textos, ['delphi_build', Llama('delphi_build', ['project', Dproj, 'platform', 'Win99'])]);
  var Otros: TArray<string> := nil;
  for var ParT in Textos do
    if not Es(ParT.JsonValue.Value, SR_PLATAFORMA_NO_VALIDA_FMT) then
      Otros := Otros + [ParT.JsonString.Value + ': ' + Copy(ParT.JsonValue.Value, 1, 40)];
  Check('P3 "Win99" da el MISMO texto en los diez comandos y en delphi_build (con las validas)', Otros = nil, Junta(Otros));
  for var N in Notas do
    Writeln('  NOTA: ' + N);
end;

initialization
  Apunta('plataforma_comando_1230', 'la plataforma de un comando de config, A14 de la 1.23', TPlataformaComando1230);

end.
