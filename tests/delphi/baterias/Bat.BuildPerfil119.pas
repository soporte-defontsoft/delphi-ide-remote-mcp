unit Bat.BuildPerfil119;

{ delphi_build elige, no copia (punto 3 del build, 1.19.0): el perfil es UNO de
  los que el IDE declara (PerfilDelIde, el juez de set-profile) y el target, uno
  del cuarteto con su nombre. Un perfil bien formado pero inexistente pasaba la
  puerta (solo mira los caracteres) y llegaba a /p:Profile= tal cual; el target
  iba a /t: con las mayusculas del agente.

    P1 profile=noexiste en un Build: PAS-053 (el mismo "no existe" del deploy), y NO se compila
       (ni "success" ni binario)
    P2 target=make (minusculas): se compila y la respuesta dice target "Make"
    P3 con un perfil real de la maquina (delphi_paserver profiles): el Build
       local pasa el juez y compila (NOTA si la maquina no tiene ninguno)

  De tests\python\test_build_perfil_119.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildPerfil119 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TBuildPerfil119.Mide;
begin
  var Proy := Jaula + '\P';
  CreaCarpeta(Proy);
  var Dproj := Proy + '\P.dproj';
  Arranca([], 300);
  var R := Llama('delphi_create', ['kind', 'project-console', 'dir', Proy, 'name', 'P'], 120);
  Check('fixture proyecto P', not Fallo(R), Copy(R, 1, 200));
  R := Llama('delphi_build', ['project', Dproj, 'target', 'Build', 'profile', 'noexiste'], 300);
  var J := TJson.De(R);
  Check('P1 profile=noexiste: PAS-053 y sin compilar', Es(R, SR_PROFILE_NO_EXISTE_FMT) and R.Contains('noexiste') and
    not (J['success'].Algo) and not J.Trae('binary'), Copy(R, 1, 300));
  R := Llama('delphi_build', ['project', Dproj, 'target', 'make'], 300);
  J := TJson.De(R);
  Check('P2 target=make: compila y la respuesta dice "Make" (su nombre)', J['success'].Si and (J['target'].Txt = 'Make'),
    Dice([J['success'].Txt, J['target'].Txt, Copy(R, 1, 200)]));
  R := Llama('delphi_paserver', ['command', 'profiles']);
  J := TJson.De(R);
  // una lista de NOMBRES
  var Perfiles := LosQue(J['profiles'].Textos, function(const P: string): Boolean
begin
  Result := True and (P <> '');
end);
  if Perfiles <> nil then
  begin
    R := Llama('delphi_build', ['project', Dproj, 'target', 'Build', 'profile', Perfiles[0]], 300);
    J := TJson.De(R);
    Check(Format('P3 un perfil real (%s) en un Build local: pasa el juez y compila', [Perfiles[0]]), J['success'].Si,
      Copy(R, 1, 300));
  end
  else
    Writeln('NOTA P3 sin medir: la maquina no tiene ningun perfil de PAServer');
end;

initialization
  Apunta('build_perfil_119', 'build: perfil y target elegidos 1.19.0', TBuildPerfil119);

end.
