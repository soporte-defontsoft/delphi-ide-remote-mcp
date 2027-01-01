unit Bat.RecursosCondicion136;

{ F22 y F23 de la auditoria externa de la 1.35 (GPT Astra 6.3), medidos el 20-dic-2026 con un proyecto del sandbox:

  F22: add-resource daba por buena una ($R *.dres) que en el .dpr solo estaba DENTRO de un condicional, y contestaba
  CFG-167 ("inside the executable"): el Release salia sin el recurso (FindResource, medido). Y remove-resource quitaba
  solo la PRIMERA: con una en cada rama, el Release seguia enlazando el .dres viejo con el recurso "quitado" dentro.
  El mismo bucle, ciego a las ramas, en add-unit/remove-unit de un .rc. Ahora: por EL lector de directivas
  (PrimerCondicionalAbierto), una que solo esta bajo condicion se dice (CFG-177) y la baja las quita todas.

  F23: con un DeployFile manual de clase File del mismo fichero, add-resource no creaba el suyo y CFG-167 decia que si;
  y CFG-169 decia "its deploy entry" sin haber quitado ninguno.

    R1 la unica ($R *.dres) dentro de ($IFDEF DEBUG): add-resource -> CFG-177 y NADA escrito (ROJO contra la 1.35.0)
    R2 un recurso con su ($R *.dres) en cada rama de un ($IFDEF)/($ELSE): remove-resource las quita TODAS (ROJO)
    R3 un .rc cuya unica directiva esta bajo condicion: add-unit -> CFG-177 y nada escrito (ROJO)
    R4 F23: con un despliegue manual (clase File) del fichero, CFG-167 dice que ya lo despliega uno de clase File
       (ROJO); y al quitarlo, CFG-169 no dice que quito un despliegue suyo (ROJO)
    R5 control: un proyecto normal, add-resource y remove-resource como siempre (la directiva entra y sale)
    R6 (D08 de la auditoria diferencial de la 1.36.0) sin directiva y con "program X; ($IFDEF DEBUG)" en la cabecera:
       su sitio cae DENTRO del condicional -> add-resource CFG-178 y NADA escrito (ROJO contra la 1.36.0: la metia alli
       con CFG-167 y el Release salia sin el recurso, medido con FindResource)
    R7 lo mismo con un .rc: add-unit -> CFG-178 y nada escrito (ROJO)
    R8 control: el ($IFDEF DEBUG) en la linea siguiente a la cabecera -> la directiva entra, FUERA del condicional

  De tests\python\test_recursos_condicion_136.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRecursosCondicion136 = class(TPrueba)
  strict private
    function LeeUno(const P: string): string;
    procedure Guarda(const P: string; const T: string);
    procedure Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
    function Cfg(const Kw: array of const): string;
    function Dres(const T: string): Integer;
    procedure Cabecera(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const ElTexto: string);
  public
    procedure Mide; override;
  end;

function TRecursosCondicion136.LeeUno(const P: string): string;
begin
  Exit(TalCual(P));
end;

procedure TRecursosCondicion136.Guarda(const P: string; const T: string);
begin
  Escribe(P, T);
end;

procedure TRecursosCondicion136.Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D], 120);
  EscribeCrudo(D + '\marca.bin', 'MARCA-136');
  Escribe(D + '\Recursos.rc', 'MARCARC RCDATA "marca.bin"'#13#10);
  ASale1 := D;
  ASale2 := D + '\' + Nombre + '.dpr';
  ASale3 := D + '\' + Nombre + '.dproj';
end;

function TRecursosCondicion136.Cfg(const Kw: array of const): string;
begin
  Result := Llama('delphi_config', Kw, 120);
end;

function TRecursosCondicion136.Dres(const T: string): Integer;
begin
  Result := Length(Todas(T, '\{\$R \*\.dres\}'));
end;

procedure TRecursosCondicion136.Cabecera(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const ElTexto: string);
begin
  var D: string;
  var Dpr: string;
  var Dproj: string;
  Proyecto(D, Dpr, Dproj, Nombre);
  Guarda(Dpr, Format(ElTexto, [Nombre]) + 'begin'#13#10'end.'#13#10);
  ASale1 := D;
  ASale2 := Dpr;
  ASale3 := Dproj;
end;

procedure TRecursosCondicion136.Mide;
begin
  Arranca([], 300);
  var D: string;
  var Dpr: string;
  var Dproj: string;
  Proyecto(D, Dpr, Dproj, 'R1');
  var T := LeeUno(Dpr);
  Guarda(Dpr, StringReplace(T, '{$R *.res}', '{$R *.res}'#13#10'{$IFDEF DEBUG}{$R *.dres}{$ENDIF}', []));
  var Antes: TArray<string> := [LeeUno(Dpr), LeeUno(Dproj)];
  var R := Cfg(['command', 'add-resource', 'project', Dproj, 'path', D + '\marca.bin', 'name', 'MARCA']);
  Check('R1 la unica {$R *.dres} bajo {$IFDEF DEBUG}: CFG-177 y nada escrito (ROJO contra la 1.35.0: CFG-167)',
    Abre(R, SR_DIRECTIVA_SOLO_BAJO_CONDICION_FMT) and Iguales([LeeUno(Dpr), LeeUno(Dproj)], Antes), Copy(R, 1, 400));
  Proyecto(D, Dpr, Dproj, 'R2');
  R := Cfg(['command', 'add-resource', 'project', Dproj, 'path', D + '\marca.bin', 'name', 'MARCA']);
  T := LeeUno(Dpr);
  Guarda(Dpr, StringReplace(T, '{$R *.dres}', '{$IFDEF DEBUG}{$R *.dres}{$ELSE}{$R *.dres}{$ENDIF}', []));
  R := Cfg(['command', 'remove-resource', 'project', Dproj, 'path', D + '\marca.bin']);
  Check('R2 una {$R *.dres} en cada rama: remove-resource las quita TODAS (ROJO contra la 1.35.0: quedaba la del ELSE)',
    Abre(R, SN_RECURSO_REMOVED_FMT) and (Dres(LeeUno(Dpr)) = 0), Dice([Copy(R, 1, 300), Cola(LeeUno(Dpr), 300)]));
  Proyecto(D, Dpr, Dproj, 'R3');
  T := LeeUno(Dpr);
  Guarda(Dpr, StringReplace(T, '{$R *.res}', '{$R *.res}'#13#10'{$IFDEF DEBUG}{$R ''Recursos.res'' ''Recursos.rc''}{$ENDIF}',
    []));
  Antes := [LeeUno(Dpr), LeeUno(Dproj)];
  R := Cfg(['command', 'add-unit', 'project', Dproj, 'path', D + '\Recursos.rc']);
  Check('R3 un .rc cuya unica directiva esta bajo condicion: add-unit -> CFG-177 y nada escrito (ROJO contra la 1.35.0)',
    Abre(R, SR_DIRECTIVA_SOLO_BAJO_CONDICION_FMT) and Iguales([LeeUno(Dpr), LeeUno(Dproj)], Antes), Copy(R, 1, 400));
  Proyecto(D, Dpr, Dproj, 'R4');
  // (la plataforma y la configuracion ACTIVAS de un proyecto nuevo son las de Debug: una de las dos de Windows)
  var Rd := string.Join(' | ', Cada(['Win32', 'Win64'], function(P: string): string
begin
  Result := Copy(Cfg(['command', 'add-deployfile', 'project', Dproj, 'path', D + '\marca.bin', 'remotedir', 'datos',
    'platform', P, 'config', 'Debug']), 1, 120);
end));
  R := Cfg(['command', 'add-resource', 'project', Dproj, 'path', D + '\marca.bin', 'name', 'MARCA']);
  Check('R4 F23: con un despliegue manual de clase File, CFG-167 dice que ya lo lleva ese (ROJO contra la 1.35.0: decia ' +
      'que anadia el suyo)', Abre(R, SN_RECURSO_ADDED_FMT) and R.Contains(TrozoDeFormato(SF_RECURSO_DESPLIEGUE_YA_FMT, 0)),
    Dice([Copy(Rd, 1, 200), Copy(R, 1, 400)]));
  R := Cfg(['command', 'remove-resource', 'project', Dproj, 'path', D + '\marca.bin']);
  Check('R4b ...y al quitarlo, CFG-169 dice que no tenia despliegue propio (ROJO contra la 1.35.0: "its deploy entry")',
    Abre(R, SN_RECURSO_REMOVED_FMT) and R.Contains(SF_RECURSO_SIN_DESPLIEGUE_PROPIO), Copy(R, 1, 400));
  Proyecto(D, Dpr, Dproj, 'R5');
  R := Cfg(['command', 'add-resource', 'project', Dproj, 'path', D + '\marca.bin', 'name', 'MARCA']);
  var Entra := (Dres(LeeUno(Dpr)) = 1) and R.Contains(SF_RECURSO_DESPLIEGUE_NUEVO);
  var R2 := Cfg(['command', 'remove-resource', 'project', Dproj, 'path', D + '\marca.bin']);
  Check('R5 control: un proyecto normal, la directiva entra (con su despliegue nuevo) y sale (con el suyo)', Entra and
    (Dres(LeeUno(Dpr)) = 0) and R2.Contains(TrozoDeFormato(SF_RECURSO_DESPLIEGUES_QUITADOS_FMT, 0)),
    Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  var ENLACabecera := 'program %s; {$IFDEF DEBUG}'#13#10'{$APPTYPE CONSOLE}'#13#10'{$ENDIF}'#13#10;
  Cabecera(D, Dpr, Dproj, 'R6', ENLACabecera);
  Antes := [LeeUno(Dpr), LeeUno(Dproj)];
  R := Cfg(['command', 'add-resource', 'project', Dproj, 'path', D + '\marca.bin', 'name', 'MARCA']);
  Check('R6 D08: "program R6; {$IFDEF DEBUG}" y sin directiva: add-resource -> CFG-178 y nada escrito (ROJO contra la ' +
      '1.36.0: {$R *.dres} dentro del IFDEF con CFG-167)', Abre(R, SR_DIRECTIVA_SITIO_BAJO_CONDICION_FMT) and
    Iguales([LeeUno(Dpr), LeeUno(Dproj)], Antes), Dice([Copy(R, 1, 400), LeeUno(Dpr)]));
  Cabecera(D, Dpr, Dproj, 'R7', ENLACabecera);
  Antes := [LeeUno(Dpr), LeeUno(Dproj)];
  R := Cfg(['command', 'add-unit', 'project', Dproj, 'path', D + '\Recursos.rc']);
  Check('R7 D08 con un .rc: add-unit -> CFG-178 y nada escrito (ROJO contra la 1.36.0: CFG-159 con la directiva dentro)',
    Abre(R, SR_DIRECTIVA_SITIO_BAJO_CONDICION_FMT) and Iguales([LeeUno(Dpr), LeeUno(Dproj)], Antes),
    Dice([Copy(R, 1, 400), LeeUno(Dpr)]));
  Cabecera(D, Dpr, Dproj, 'R8', 'program %s;'#13#10'{$IFDEF DEBUG}'#13#10'{$APPTYPE CONSOLE}'#13#10'{$ENDIF}'#13#10);
  R := Cfg(['command', 'add-resource', 'project', Dproj, 'path', D + '\marca.bin', 'name', 'MARCA']);
  T := LeeUno(Dpr);
  Check('R8 control: el {$IFDEF DEBUG} en su linea -> la directiva entra, antes del condicional',
    Abre(R, SN_RECURSO_ADDED_FMT) and (Dres(T) = 1) and (T.IndexOf('{$R *.dres}') < T.IndexOf('{$IFDEF DEBUG}')),
    Dice([Copy(R, 1, 300), T]));
end;

initialization
  Apunta('recursos_condicion_136', 'recursos bajo un condicional y lo que se dice de sus despliegues (F22/F23 de la ' +
      'auditoria externa de la 1.35)', TRecursosCondicion136);

end.
