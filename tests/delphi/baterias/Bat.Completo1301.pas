unit Bat.Completo1301;

{ 1.30.1: lo que el test completo de Hermes (2-dic-2026, 352 llamadas sobre todas las tools) dio por friccion, medido
  en vivo antes de arreglarlo.

    G1 delphi_styles lint/build: STYLE-070 contaba como "1 more text .style in subfolders" la copia que un clone o un
       set deja en la papelera (__delphi-patch conserva el nombre). Su recorrido era WalkFiles a pelo, que ENTRA en la
       papelera; ahora es EL paseo de un arbol de codigo (WalkBajoLaRaiz): sin papelera ni salida de compilacion, y
       uno de verdad en una subcarpeta se sigue contando
    G2 delphi_config get-property de una CLAVE de VerInfo_Keys (FileVersion, ProductVersion): decia "not set" de la
       version que set-version acababa de escribir; ahora dice la clave del build. Y set-property de una clave
       escribia un <FileVersion> suelto que nada lee (los .targets de la 37.0 no lo leen) diciendo que el IDE lo
       respeta: CFG-158 y nada escrito. Uno que ya estuviera (de antes) se ve con la clave al lado, y se quita
    G3 GUARD-025 (un fichero nombrado con separador final): "and it is a FILE (or a file goes there)" no decia que
       nombrar a una copia de UN fichero a "Carpeta\"; ahora dice el nombre entero del fichero
    G4 delphi_delete / delphi_move: quien referencia lo movido se buscaba en la raiz ENTERA desde su borde (con la raiz
       en un NAS, 15 s por borrar una carpeta con un .txt, y MOVE-007 nombraba carpetas de otros proyectos). Ahora,
       subiendo desde su carpeta y, desde cada una, hasta 3 niveles por debajo: lo medido en 8.173 referencias reales
       de 787 proyectos (David: "el 2 habria que arreglarlo")

  De tests\python\test_completo_1301.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  ESTILO = '''
    object TStyleContainer
      object TLayout
        StyleName = 'mibotonstyle'
        object TText
          StyleName = 'text'
          Text = 'dentro'
        end
      end
    end

    ''';

type
  TCompleto1301 = class(TPrueba)
  strict private
    procedure Guarda(const P: string; const ElTexto: string);
    function BytesDe(const P: string): string;
    function Corto(const T: string): string;
    function CopiasEnPapelera(const Dir: string; const Nombre: string): TArray<string>;
    function Programa(const Ruta: string; const Nombre: string; Sube: Integer): string;
    function Nombra(const T: string; const Ruta: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCompleto1301.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

procedure TCompleto1301.Guarda(const P: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(P));
  Escribe(P, ElTexto);
end;

function TCompleto1301.BytesDe(const P: string): string;
begin
  Exit(Crudo(P));
end;

function TCompleto1301.Corto(const T: string): string;
begin
  Result := Copy(string.Join(' ', Palabras(T)), 1, 300);
end;

function TCompleto1301.CopiasEnPapelera(const Dir: string; const Nombre: string): TArray<string>;
begin
  Result := LosQue(Debajo(Dir + '\' + PAPELERA), function(const F: string): Boolean
    begin
      Result := ExtractFileName(F) = Nombre;
    end);
end;

function TCompleto1301.Programa(const Ruta: string; const Nombre: string; Sube: Integer): string;
begin
  Guarda(Ruta, Format('program %s;'#10'uses'#10'  UComun in ''%sLib\Comun\UComun.pas'';'#10'begin'#10'end.'#10,
    [Nombre, DupeString('..\', Sube)]));
  Result := Ruta;
end;

function TCompleto1301.Nombra(const T: string; const Ruta: string): Boolean;
begin
  Result := T.ToLower.Contains(Virtual(Larga(Ruta)).ToLower);
end;

procedure TCompleto1301.Mide;
begin
  Arranca([], 300);
  // G1
  var EST := Jaula + '\Estilos';
  var UNO := EST + '\Uno.style';
  Guarda(UNO, ESTILO);
  var R := Llama('delphi_styles', ['command', 'clone', 'path', UNO, 'style', 'mibotonstyle', 'name', 'mibotonstyle2']);
  Check('G1 preparacion: el clone escribe (STYLE-014)', Abre(R, SN_STYLES_CLONED_FMT), Corto(R));
  Check('G1 preparacion: ...y deja su copia en la papelera CON su nombre (si no, la prueba no mide nada)',
    Length(CopiasEnPapelera(EST, 'Uno.style')) = 1, Junta(CopiasEnPapelera(EST, 'Uno.style')));
  var D := TJson.De(Llama('delphi_styles', ['command', 'lint', 'path', EST]));
  Check('G1 lint de la carpeta: sin STYLE-070 - la copia de la papelera no es "1 more text .style". ROJO contra ' +
      'produccion (contaba la papelera)', not D.Trae('subfolderNote') and (D['styleFiles'].Num = 1),
    SoloEsos(D, ['styleFiles', 'subfolderNote']));
  // el control: uno de verdad en una subcarpeta se sigue contando; uno en la salida de compilacion, no
  Guarda(EST + '\origen\Dos.style', ESTILO);
  Guarda(EST + '\Win64\Debug\Tres.style', ESTILO);
  D := TJson.De(Llama('delphi_styles', ['command', 'lint', 'path', EST]));
  var Nota := D['subfolderNote'];
  Check('G1 control: uno de verdad en origen\ si cuenta (STYLE-070 con 1), ni la papelera ni Win64\Debug',
    Abre(Nota.Txt, SN_STYLES_SUBCARPETAS_FMT) and Nota.Trae(TrozoDeFormato(SN_STYLES_SUBCARPETAS_FMT, 0, [IntToStr(1)])),
    Corto(Nota.Txt));
  // G1b (Hermes, dirigido de la 1.30.1: "cuenta pero no nombra", y la nota pedia pasar una subcarpeta sin decir cual): dice
  // DONDE, la carpeta que se pasa como path, y nada de la papelera ni de la salida
  Check('G1b STYLE-070 nombra la carpeta origen, la que se pasa como path. ROJO contra produccion (sin carpetas)',
    Nota.Txt.ToLower.Contains(Virtual(Larga(EST + '\origen')).ToLower) and not Nota.Txt.ToLower.Contains(PAPELERA.ToLower) and
    not Nota.Txt.ToLower.Contains('win64'), Corto(Nota.Txt));
  // ...con tope: 12 carpetas con estilos, nombra 10 y cuenta las otras 2 (ConTope)
  for var I := 0 to 10 do
    Guarda(EST + '\' + Format('tema%.2d', [I]) + '\T.style', ESTILO);
  D := TJson.De(Llama('delphi_styles', ['command', 'build', 'path', EST]));
  Nota := D['subfolderNote'];
  Check('G1b build: 12 en 12 subcarpetas, nombra 10 y "(and 2 more)" (ConTope; build escribe la misma nota que lint)',
    Nota.Trae(TrozoDeFormato(SN_STYLES_SUBCARPETAS_FMT, 0, [IntToStr(12)])) and Nota.Trae('(and 2 more)') and
    (Veces('\tema', Nota.Txt.ToLower) + Veces('\origen', Nota.Txt.ToLower) = 10), Corto(Nota.Txt));
  // G1c: una carpeta SIN estilos propios y uno en una subcarpeta: la negativa (STYLE-008, "point to the right folder") lleva
  // la nota con la carpeta, por lint y por build (medido en vivo al probar G1b). Desde la 1.31.0 en su campo, como en el
  // exito, y sin "more" (Hermes, dirigido de estilos de la 1.30.1: "un consumidor que parsee JSON solo vera la nota en el
  // exito"; "1 more" con ninguno en la carpeta)
  var Est2 := Jaula + '\Estilos2';
  Guarda(Est2 + '\temas\Claro.style', ESTILO);
  for var Orden in ['lint', 'build'] do
  begin
    R := Llama('delphi_styles', ['command', Orden, 'path', Est2]);
    Nota := TJson.De(R)['subfolderNote'];
    Check(Format('G1c %s de una carpeta sin estilos propios: STYLE-008 y la nota STYLE-070 con la carpeta temas EN SU ' +
        'CAMPO subfolderNote, como en el exito. ROJO contra 1.30.1 (en el texto del error)', [Orden]),
      Abre(R, SR_STYLES_NO_TEXT_FMT) and Abre(Nota.Txt, SN_STYLES_SUBCARPETAS_FMT) and
      Nota.Txt.ToLower.Contains(Virtual(Larga(Est2 + '\temas')).ToLower), Corto(R));
    Check(Format('G1c %s: la nota cuenta 1 sin decir "more" (en la carpeta no hay ninguno). ROJO contra 1.30.1', [Orden]),
      Nota.Trae(TrozoDeFormato(SN_STYLES_SUBCARPETAS_FMT, 0, [IntToStr(1)])), Corto(Nota.Txt));
  end;
  Guarda(Jaula + '\SinEstilos\sub\nada.txt', 'x');
  R := Llama('delphi_styles', ['command', 'lint', 'path', Jaula + '\SinEstilos']);
  Check('G1c control: una carpeta sin estilos en ningun sitio sigue siendo STYLE-008 a secas',
    Abre(R, SR_STYLES_NO_TEXT_FMT) and not Es(R, SN_STYLES_SUBCARPETAS_FMT), Corto(R));
  // G2
  var PRJ := Jaula + '\Ver1301';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Ver1301', 'dir', PRJ]);
  var Dproj := PRJ + '\Ver1301.dproj';
  Check('G2 preparacion: el proyecto', TFile.Exists(Dproj), Corto(R));
  R := Llama('delphi_config', ['command', 'set-version', 'project', Dproj, 'version', '1.2.3.4']);
  Check('G2 preparacion: set-version 1.2.3.4 (CFG-004)', Abre(R, SN_CONFIG_VERSION_OK_FMT), Corto(R));
  for var Clave in ['FileVersion', 'ProductVersion'] do
  begin
    R := Llama('delphi_config', ['command', 'get-property', 'project', Dproj, 'name', Clave]);
    Check(Format('G2 get-property %s: es una CLAVE de VerInfo_Keys y dice la del build (%s=1.2.3.4). ROJO contra ' +
        'produccion ("not set")', [Clave, Clave]), Abre(R, SN_CFG_PROPERTY_GET_FMT) and
      R.Contains('is a KEY inside VerInfo_Keys') and R.Contains(Format('%s=1.2.3.4', [Clave])) and not R.Contains('not set'),
      Corto(R));
  end;
  var Antes := BytesDe(Dproj);
  R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', 'FileVersion', 'value', '9.9.9.9']);
  Check('G2 set-property FileVersion: CFG-158 (es una clave, la version es set-version). ROJO contra produccion ' +
      '(CFG-136: escribia un <FileVersion> que nada lee)', Abre(R, SR_CFG_NAME_ES_CLAVE_DE_VERSION_FMT), Corto(R));
  Check('G2 ...y el .dproj sin tocar', BytesDe(Dproj) = Antes, Corto(R));
  // uno de antes (a mano, o de un set-property de antes de CFG-158), en el grupo base
  var Grupo := '<PropertyGroup Condition="''$(Base)''!=''''">';
  var Plantado := StringReplace(Antes, Grupo, Grupo + #13#10'        <FileVersion>5.5.5.5</FileVersion>', []);
  Check('G2 preparacion: un <FileVersion> plantado en el grupo base', Plantado <> Antes, Copy(Antes, 1, 200));
  EscribeCrudo(Dproj, Plantado);
  R := Llama('delphi_config', ['command', 'get-property', 'project', Dproj, 'name', 'FileVersion']);
  Check('G2 con el elemento de antes: get-property lo dice (5.5.5.5) y la clave AL LADO, que es lo que lleva el binario ' +
      '(FileVersion=1.2.3.4). ROJO contra produccion (solo 5.5.5.5)', R.Contains('= 5.5.5.5.') and
    R.Contains('is also a KEY inside VerInfo_Keys') and R.Contains('FileVersion=1.2.3.4'), Corto(R));
  R := Llama('delphi_config', ['command', 'remove-property', 'project', Dproj, 'name', 'FileVersion']);
  Check('G2 ...y remove-property lo quita (CFG-138): quitar no se niega', Abre(R, SN_CFG_PROPERTY_QUITADA_FMT) and
    not BytesDe(Dproj).Contains('<FileVersion>'), Corto(R));
  D := TJson.De(Llama('delphi_config', ['command', 'view', 'project', Dproj]));
  Check('G2 control: view sigue leyendo la version del build (1.2.3.4, por el lector que ahora comparte)',
    D['version'].Txt = '1.2.3.4', SoloEsos(D, ['version', 'versionIncluded']));
  R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', 'DCC_Define', 'value',
    'X1301;$(DCC_Define)']);
  Check('G2 control: una propiedad de verdad se sigue escribiendo (CFG-136)', Abre(R, SN_CFG_PROPERTY_PUESTA_FMT) and
    BytesDe(Dproj).Contains('X1301'), Corto(R));
  R := Llama('delphi_config', ['command', 'get-property', 'project', Dproj, 'name', 'NoEsNada1301']);
  Check('G2 control: un nombre que no es ni propiedad ni clave sigue diciendo "not set"', R.Contains('not set') and
    not R.Contains('KEY'), Corto(R));
  // G3
  R := Llama('delphi_move', ['path', UNO, 'dest', Jaula + '\Nueva' + '\', 'copy', True]);
  Check('G3 copy de UN fichero a "Nueva\": GUARD-025 dice el nombre entero del fichero (el suyo detras del separador). ' +
      'ROJO contra produccion ("or a file goes there")', Abre(R, SR_GUARD_BARRA_FINAL_FMT) and
    R.Contains('put the file''s name after it'), Corto(R));
  Check('G3 ...y nada creado', not Existe(Jaula + '\Nueva'), Corto(R));
  // G4 quien referencia lo borrado se busca subiendo desde su carpeta y, desde cada una, hasta 3 niveles por debajo
  // (NIVELES_BAJO_EL_COMUN, lo medido en 8.173 referencias reales); antes, la raiz entera desde su borde
  var Arbol := Jaula + '\Arbol';
  var Ucomun := Arbol + '\Lib\Comun\UComun.pas';
  var Unidad := '''
    unit %s;
    interface
    implementation
    end.

    ''';
  Guarda(Ucomun, Format(Unidad, ['UComun']));
  var APP := Programa(Arbol + '\Apps\App1\App1.dpr', 'App1', 2);
  // 3 por debajo del comun
  var Borde := Programa(Arbol + '\X\Y\Z\Borde.dpr', 'Borde', 3);
  // 4: ninguna medida
  var Fuera := Programa(Arbol + '\P\Q\R\S\Fuera.dpr', 'Fuera', 4);
  // con nombre de salida
  var Cerca := Arbol + '\Lib\Debug';
  Guarda(Cerca + '\Parche.pas', Format(Unidad, ['Parche']));
  // 6 bajo la raiz
  var Lejos := Jaula + '\Lejos\a\b\c\d\Android';
  Guarda(Lejos + '\Parche.pas', Format(Unidad, ['Parche']));
  R := Llama('delphi_delete', ['path', Ucomun]);
  Check('G4 preparacion: borrada, con la nota FILE-046', not Existe(Ucomun) and Es(R, SN_REFERENCIAS_A_LO_BORRADO_FMT),
    Corto(R));
  Check('G4 FILE-046 nombra al de la carpeta vecina (2 por debajo del comun) y al del borde medido (3)', Nombra(R, APP) and
    Nombra(R, Borde), Cola(R, 900));
  Check('G4 MOVE-007 nombra la carpeta con nombre de salida y fuentes que esta CERCA (Lib\Debug)',
    Es(R, SN_REUBICA_SALTADAS_FMT) and Nombra(R, Cerca), Cola(R, 900));
  Check('G4 ...y NO la de lejos (Lejos\...\Android, 6 por debajo de la raiz): la de otro proyecto. ROJO contra ' +
      'produccion (recorria la raiz entera)', not Nombra(R, Lejos), Cola(R, 900));
  Check('G4 el limite medido es el limite: uno 4 por debajo del comun ya no se mira (ninguna referencia real lo esta). ' +
      'ROJO contra produccion, que lo nombraba', not Nombra(R, Fuera), Cola(R, 900));
end;

initialization
  Apunta('completo_1301', '1.30.1: lo que encontro el test completo de Hermes (STYLE-070, claves de version, GUARD-025)',
    TCompleto1301);

end.
