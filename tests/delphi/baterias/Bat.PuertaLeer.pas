unit Bat.PuertaLeer;

{ Las lecturas ESCONDIDAS (P2 de las puertas, 1.18.0): lo que el servidor leia
  de fuera de las raices sin que ninguna tool se lo pidiera (medida M1 del
  9-oct-2026). Cada caso planta una victima FUERA de la raiz y llega a ella por
  el camino que la leia:

    L1  el escaneo de directivas del build (($I)/($R)) recorria la carpeta del
        proyecto con TDirectory y cruzaba un junction: un fuente de detras con
        un ($I) de fuera NEGABA el build nombrando ese fuente
    L2  la sugerencia de paquetes de un .dpk (W1033) miraba las subcarpetas del
        workspace y leia el .dpk de detras de un junction: lo sugeria por su
        nombre. Control: el .dpk HERMANO de dentro si se sugiere
    L3  la mudanza de un proyecto cuyo .dpr nombra una unit de FUERA con ruta
        leia esa unit para re-apuntarla: desde V19 (1.23) nada se re-apunta, y
        la nota (MOVE-023) no la cuenta: lo que la sesion no lee no se mira
    L4  ...ni se pregunta si EXISTE: un ($I) y una propiedad del .dproj que
        salen de la raiz se contaban en la nota (MOVE-023, MOVE-021) solo si lo
        de fuera existia, y la nota decia a quien no lo lee si esta (medido el
        25-oct-2026). Ahora lo de fuera no sale, exista o no (ExisteYSeLee, la
        pregunta de Lsp.Guard); control: lo mismo DENTRO de la raiz si sale, y la
        propiedad dice que su sitio no se movio

  Dos capas en L1-L3: el recorredor (o la pregunta de UnitsQueCruzan) y la
  puerta de PatchLoadText. Mutantes: sin las dos, L1-L3 rojos; sin una sola,
  la otra los sostiene (cada capa es la GUARDA de la otra). L4, contra el build
  sin ExisteYSeLee: rojo (la sonda de ese dia).

  De tests\python\test_puerta_leer.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.JSON, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TPuertaLeer = class(TPrueba)
  strict private
    Enlaces: TArray<string>;
    procedure Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
    function LeeUno(const Ruta: string): string;
    function Enlace(const Link: string; const Target: string): Boolean;
    procedure Unit4(const Dir: string; const Nombre: string; const Inc: string);
    function Proyecto4(const Dir: string; const Nombre: string; const ComunLeido: string): Boolean;
  public
    procedure Mide; override;
  end;

procedure TPuertaLeer.Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, IfThen(Bom, #$EF#$BB#$BF, '') + AUtf8(ElTexto.Replace(#10, #13#10)));
end;

function TPuertaLeer.LeeUno(const Ruta: string): string;
begin
  Result := Crudo(Ruta);
end;

function TPuertaLeer.Enlace(const Link: string; const Target: string): Boolean;
begin
  var Ok := Junction(Link, Target);
  if Ok then
    Enlaces := Enlaces + [Link];
  Result := Ok;
end;

procedure TPuertaLeer.Unit4(const Dir: string; const Nombre: string; const Inc: string);
begin
  Guarda(Dir + '\' + Nombre + '.pas', Format('unit %s;'#10'interface'#10'implementation'#10'{$I %s}'#10'end.'#10,
    [Nombre, Inc]));
end;

function TPuertaLeer.Proyecto4(const Dir: string; const Nombre: string; const ComunLeido: string): Boolean;
begin
  Llama('delphi_create', ['kind', 'project-console', 'dir', Dir, 'name', Nombre]);
  var Dproj := Dir + '\' + Nombre + '.dproj';
  var T := SinMarca(DeUtf8(LeeUno(Dproj)));
  var Ancla := '<PropertyGroup Condition="''$(Base)''!=''''">';
  T := StringReplace(T, Ancla, Ancla + Format(#13#10'        <Comun>%s</Comun>'#13#10'        ' +
      '<DCC_UnitSearchPath>$(Comun);$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', [ComunLeido]), []);
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(T));
  Result := SinMarca(DeUtf8(LeeUno(Dproj))).Contains('<Comun>');
end;

procedure TPuertaLeer.Mide;
begin
  var Mine := Base + '\mio';
  // junto a la raiz, NO dentro
  var Victima := Base + '\victima';
  for var D in [Mine, Victima] do
    CreaCarpeta(D);
  // la victima: un fuente con un {$I} de fuera, un .dpk que contiene UComun y una unit
  Guarda(Victima + '\secreto.inc', '// secreto'#10);
  Guarda(Victima + '\UVicDir.pas', Format('unit UVicDir;'#10'interface'#10'implementation'#10'{$I %s}'#10'end.'#10,
    [Victima + '\secreto.inc']));
  Guarda(Victima + '\PkgVictima.dpk', '''
    package PkgVictima;
    requires
      rtl;
    contains
      UComun in 'UComun.pas';
    end.

    ''');
  Guarda(Victima + '\UFueraM.pas', '''
    unit UFueraM;
    interface
    function DameDeFuera: Integer;
    implementation
    function DameDeFuera: Integer;
    begin
      Result := 7;
    end;
    end.

    ''');
  var Antes := DicDe(Nombres(Victima), function(N: string): string
begin
  Result := LeeUno(Victima + '\' + N);
end);
  // L4: lo mismo DENTRO de la raiz, el control
  var Dentro := Mine + '\comun4';
  Guarda(Dentro + '\dentro.inc', '// dentro'#10);
  Arranca(['DELPHI_MCP_ROOTS=' + Mine], 300);
  Enlaces := nil;
  try
    // L1: el escaneo de directivas del build no cruza a lo que no se puede leer
    var APP := Mine + '\app';
    var R := Llama('delphi_create', ['kind', 'project-console', 'dir', APP, 'name', 'App']);
    Check('L1 fixture: proyecto creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    Check('L1 fixture: junction en la carpeta del proyecto a la victima', Enlace(APP + '\enlace', Victima));
    R := Llama('delphi_build', ['project', APP + '\App.dproj', 'config', 'Debug'], 600);
    var J := TJson.De(R);
    Check('L1 build: el escaneo de directivas no cruza el junction (compila y no nombra el fuente de fuera)',
      J['success'].Si and not R.Contains('UVicDir') and not Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT), Copy(R, 1, 400));
    // L2: la sugerencia de paquetes del workspace no lee el .dpk de detras de un junction
    var PKA := Mine + '\pkgA';
    R := Llama('delphi_create', ['kind', 'project-package', 'dir', PKA, 'name', 'PkgA']);
    Check('L2 fixture: paquete A creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    var Comun := Mine + '\comun';
    Guarda(Comun + '\UComun.pas', '''
      unit UComun;
      interface
      function Comun: Integer;
      implementation
      function Comun: Integer;
      begin
        Result := 1;
      end;
      end.

      ''');
    R := Llama('delphi_create', ['kind', 'unit', 'name', 'UA', 'project', PKA + '\PkgA.dpk', 'content',
      'unit UA;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  UComun;'#13#10#13#10'function A: ' +
          'Integer;'#13#10#13#10'implementation'#13#10#13#10'function A: Integer;'#13#10'begin'#13#10'  Result := ' +
          'Comun;'#13#10'end;'#13#10#13#10'end.'#13#10]);
    Check('L2 fixture: la unit A usa UComun', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(R, 1, 200));
    R := Llama('delphi_config', ['project', PKA + '\PkgA.dproj', 'command', 'add-searchpath', 'path', Comun]);
    Check('L2 fixture: search path a comun', Abre(R, SN_CONFIG_PATH_ADDED_FMT), Copy(R, 1, 200));
    // el hermano de dentro que contiene UComun (el control); el de fuera, tras el junction
    Guarda(Mine + '\pkgB\PkgB.dpk', '''
      package PkgB;
      requires
        rtl;
      contains
        UComun in '..\comun\UComun.pas';
      end.

      ''', True);
    Check('L2 fixture: junction en la raiz a la victima', Enlace(Mine + '\enlace', Victima));
    R := Llama('delphi_build', ['project', PKA + '\PkgA.dproj', 'config', 'Debug', 'target', 'Build'], 600);
    J := TJson.De(R);
    Check('L2 control: UComun entra implicita y se sugiere el .dpk HERMANO de dentro (PkgB)',
      J['implicitImports'].Trae('UComun') and J['requiresSuggested'].Trae('PkgB'), Copy(R, 1, 500));
    Check('L2 ...y el de detras del junction ni se sugiere ni se nombra (PkgVictima)', not R.Contains('PkgVictima'),
      Copy(R, 1, 500));
    // L3: la mudanza no lee la unit de fuera que nombra el .dpr
    var MOV := Mine + '\mov\app3';
    R := Llama('delphi_create', ['kind', 'project-console', 'dir', MOV, 'name', 'App3']);
    Check('L3 fixture: proyecto creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    var DPR := MOV + '\App3.dpr';
    var REL := ExtractRelativePath(MOV + '\', Victima + '\UFueraM.pas');
    var ElCrudo := LeeUno(DPR);
    var Bom := ElCrudo.StartsWith('ï»¿');
    var ElTexto := SinMarca(DeUtf8(ElCrudo));
    EscribeCrudo(DPR, IfThen(Bom, #$EF#$BB#$BF, '') + AUtf8(StringReplace(ElTexto, 'uses', Format('uses'#13#10'  UFueraM in ''%s'',', [REL]), [])));
    Check('L3 fixture: el .dpr nombra la unit de fuera con ruta',
      SinMarca(DeUtf8(LeeUno(DPR))).Contains(Format('in ''%s''', [REL])));
    var Dest := Mine + '\mov\sub\app3';
    var Antes3 := LeeUno(DPR);
    R := Llama('delphi_move', ['path', MOV, 'dest', Dest]);
    var Nuevo: string;
    if TFile.Exists(Dest + '\App3.dpr') then
      Nuevo := LeeUno(Dest + '\App3.dpr')
    else
      Nuevo := '';
    Check('L3 move: movido, el .dpr byte a byte, y la unit de fuera ni se lee ni se cuenta (App3.dpr no sale en la nota)',
      Abre(R, SK_MOVE_MOVIDO_FMT) and (Nuevo = Antes3) and not R.Contains('DameDeFuera') and
      not R.ToLower.Contains((Virtual(Larga(Dest + '\App3.dpr')) + ' (').ToLower), Cola(R, 500) + ' | ' +
      SinMarca(DeUtf8(Copy(Nuevo, 1, 300))));
    // L4: ni se pregunta si existe lo de fuera (MOVE-023 de un {$I}, MOVE-021 de una propiedad)
    // fuera, existe
    Unit4(Mine + '\m4a', 'U4A', '..\..\victima\secreto.inc');
    // fuera, no existe
    Unit4(Mine + '\m4b', 'U4B', '..\..\victima\noexiste.inc');
    // dentro, existe
    Unit4(Mine + '\m4c', 'U4C', '..\comun4\dentro.inc');
    Check('L4 fixture: tres proyectos con la propiedad que sale (fuera, fuera sin nada, dentro)',
      Proyecto4(Mine + '\p4a', 'P4A', '..\..\victima') and Proyecto4(Mine + '\p4b', 'P4B', '..\..\victimano') and
      Proyecto4(Mine + '\p4c', 'P4C', '..\comun4'));
    var R4 := TJSONObject.Create;
    for var M in ['m4a', 'm4b', 'm4c', 'p4a', 'p4b', 'p4c'] do
      Anade(R4, [M, Llama('delphi_move', ['path', Mine + '\' + M, 'dest', Mine + '\sub4\' + M])]);
    // (revisor de baterias de la 1.27) los "no sale en la nota" de abajo pasaban con un move que fallara (una respuesta de
    // error no lleva la nota): los seis movieron de verdad
    Check('L4 fixture: los seis delphi_move movieron', Todos(['m4a', 'm4b', 'm4c', 'p4a', 'p4b', 'p4c'], function(const M: string): Boolean
begin
  Result := Abre(R4.Values[M].Value, SK_MOVE_MOVIDO_FMT);
end),
      R4.ToJSON);
    var Nota23 := Etiqueta(SN_REFERENCIAS_CRUZAN_FMT);
    var Nota21 := Etiqueta(SN_REUBICA_NO_LLEGA_FMT);
    Check('L4 un {$I} que sale de la raiz no sale en la nota, exista lo de fuera (m4a) o no (m4b)',
      (LosQue(Ids(R4.Values['m4a'].Value), function(const I: string): Boolean
begin
  Result := (I = Nota23) or (I = Nota21);
end) = nil) and (LosQue(Ids(R4.Values['m4b'].Value), function(const I: string): Boolean
begin
  Result := (I = Nota23) or (I = Nota21);
end) = nil));
    Check('L4 ...y el control DENTRO de la raiz si (MOVE-023, una directiva)', Iguales(LosQue(Ids(R4.Values['m4c'].Value), function(const I: string): Boolean
begin
  Result := (I = Nota23) or (I = Nota21);
end), [Nota23]) and
      (R4.Values['m4c'].Value).Contains(Format('U4C.pas (1 %s)', [SF_CRUZA_DIRECTIVAS])));
    Check('L4 una propiedad que sale de la raiz no sale en la nota, exista lo de fuera (p4a) o no (p4b)',
      (LosQue(Ids(R4.Values['p4a'].Value), function(const I: string): Boolean
begin
  Result := (I = Nota23) or (I = Nota21);
end) = nil) and (LosQue(Ids(R4.Values['p4b'].Value), function(const I: string): Boolean
begin
  Result := (I = Nota23) or (I = Nota21);
end) = nil));
    Check('L4 ...y el control DENTRO si (MOVE-021, con la propiedad), y dice que su sitio no se movio',
      Iguales(LosQue(Ids(R4.Values['p4c'].Value), function(const I: string): Boolean
begin
  Result := (I = Nota23) or (I = Nota21);
end), [Nota21]) and
      (R4.Values['p4c'].Value).Contains(TrozoDeFormato(SF_REUBICA_NO_LLEGA_QUIETO_FMT, -1)) and
      (R4.Values['p4c'].Value).Contains('$(Comun)'));
    Check('victima intacta: sus ficheros y sus bytes', Iguales(Nombres(Victima), Ordena(Antes.Textos)) and
      Todos(Antes.Textos, function(const N: string): Boolean
begin
  Result := (LeeUno(Victima + '\' + N) = Antes.Debe(N).Txt);
end), Junta(Nombres(Victima)));
  finally
    Cierra(Srv);
    for var L in Enlaces do
    begin
      if EsEnlace(L) then
      begin
        // el ENLACE, nunca lo de detras
        QuitaCarpeta(L);
      end;
    end;
  end;
  Recoge;
  Check('BASE eliminada con su copia del exe', not Existe(Base), Base);
end;

initialization
  Apunta('puerta_leer', 'puerta leer', TPuertaLeer);

end.
