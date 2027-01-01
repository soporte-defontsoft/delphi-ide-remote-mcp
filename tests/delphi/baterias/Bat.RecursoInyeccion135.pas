unit Bat.RecursoInyeccion135;

{ W31 de la 1.35: el nombre, el tipo o el fichero de un recurso (RcItem) nombraban OTRO fichero que acababa en el exe.

  msbuild genera, para los RcItem del .dproj, un <Proyecto>Resource.rc con una linea '<ResourceId> <ResourceType>
  "<fichero>"' por recurso, copiando los valores TAL CUAL. La puerta del build juzgaba el fichero (el Include) como ruta,
  pero no el nombre ni el tipo: con un salto (&#10; en el XML) en el ResourceId, la linea siguiente nombraba un fichero
  de FUERA de la jaula, que el compilador de recursos leia y metia en el .dres y en el exe (MEDIDO el 18-dic-2026 en
  produccion con una victima marcada). Ahora un nombre o un tipo de recurso es un nombre (letras, cifras y _:
  EsNombreDeRecurso, el juez de la puerta y de add-resource) y el fichero de un RcItem no lleva comillas ni controles.

    I1 ResourceId con un salto y una linea que nombra la victima: BUILD-087, y la marca no sale ni en la respuesta ni en
       ningun exe/.dres (ROJO contra b3855afd: compilaba y la marca estaba en el exe). Desde W44 lo para ANTES la puerta
       de las ordenes (BUILD-094: el ResourceId llega entre comillas a una linea de los targets), y vale igual
    I2 ...lo mismo por el ResourceType: BUILD-087
    I3 el fichero del RcItem con comillas y un salto que cierran su linea y abren otra: BUILD-088 (o la negativa de la
       ruta) y la marca no sale
    I4 control (regla 7): el recurso como lo escribe el IDE compila y el exe lleva el contenido del fichero

  Revisores de la 1.35 (MEDIDO el 19-dic-2026): la puerta miraba el fichero del RcItem ESCRITO, y msbuild usa el valor
  expandido y desescapado; y el .vrc que genera CreateRcFile (CodeGear.Common.Targets) lleva el icono y los ficheros de
  los estilos, que la puerta no juzgaba (con su comilla o su '|' no eran "una ruta"):
    I5 el Include del RcItem por un macro $(Evil) con la linea dentro: negado y la marca no sale. Desde la ronda 4 de
       la 1.35 lo para ANTES el juicio de <Evil> como ruta (la comilla y el salto en un tramo de carpeta: BUILD-051, en
       cerrado); el juez del .rc (BUILD-088) lo siguen midiendo I3, I6 e I7. Desde los arreglos del paisaje de la ronda 5
       (la puerta de las ordenes juzga lo DESCODIFICADO, como lo ve msbuild) I1, I2, I3 e I6 los para ANTES BUILD-094:
       vale igual; BUILD-088, segunda barrera, lo sigue midiendo I7
    I6 ...escapado con %22 y %0D%0A: BUILD-088
    I7 Icon_MainIcon con %22%0D%0A y una linea que nombra la victima: BUILD-088 (ROJO: la marca en el exe)
    I8 un estilo de Custom_Styles cuyo fichero es la victima, de fuera: negado como lectura de fuera (ROJO: en el exe)
    I9 un estilo que no tiene la forma del IDE (dos campos): BUILD-089
    I10 control: un estilo propio de la jaula, en la forma del IDE con comillas, compila y va en el exe
    I11 control: los estilos de serie del IDE ($(BDSCOMMONDIR)\Styles), como los escribe el IDE, compilan

  Revisores de la ronda 3 de la 1.35 (MEDIDO el 19-dic-2026, cada uno con el secreto en el .res o el exe):
    I12 un item __Icon_MainIcon (el nombre interno de los targets) con la linea dentro: BUILD-090
    I13 un estilo cuyo fichero lleva un '<' en un tramo que un .. anula (x<y\..\..): se juzga como lo ve
        Windows, y sale (ROJO: "no era una ruta" y pasaba)
    I14 un estilo relativo que desde la carpeta del proyecto queda dentro pero desde BRCC_OutputDir, donde vive el
        .vrc que compila brcc, sale: negado
    I15 un .rc de un RcCompile con un relativo que desde su carpeta queda dentro pero desde una carpeta del search
        path (brcc busca en ella: IncludePath=$(UnitSearchPath)) sale y EXISTE: negado
    I16 control: el Debugger_Launcher que escribe el IDE (/usr/bin/xterm -e "%debuggee%") no es una ruta y compila
        (ROJO: BUILD-051 "no verificable")

  De tests\python\test_recurso_inyeccion_135.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  MARCA = 'MARCAW31VICTIMA';
  DATOS = 'CONTENIDODELRECURSOW31';

type
  TRecursoInyeccion135 = class(TPrueba)
  strict private
    procedure Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Id: string = 'Resource_1'; const Tipo: string = 'RCDATA'; const Include: string = 'datos.txt'; const Sub: string = '');
    procedure PonPropiedad(const Dproj: string; const Nombre: string; const Valor: string);
    function Build(const Dproj: string): string;
    function MarcaEn(const D: string): string;
  public
    procedure Mide; override;
  end;

{ Un proyecto VCL de delphi_create con un recurso como lo deja el IDE (Resources and Images, medido el 18-dic: {$R *.dres) tras la cabecera del .dpr y el RcItem detras de las DCCReference); id_, tipo e include van al XML tal cual (ya escapados). }
procedure TRecursoInyeccion135.Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Id: string = 'Resource_1'; const Tipo: string = 'RCDATA'; const Include: string = 'datos.txt'; const Sub: string = '');
begin
  var D := Jaula + '\' + Sub + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', Nombre, 'dir', D], 120);
  Exige(not Fallo(R), Copy(R, 1, 300));
  Escribe(D + '\datos.txt', DATOS + #13#10, Ansi);
  var Dpr := D + '\' + Nombre + '.dpr';
  var T := TextoUtf8(Dpr);
  T := TRegEx.Create(Format('(program %s;\r?\n\r?\n)', [Nombre])).Replace(T, '$1{$$R *.dres}'#13#10#13#10, 1);
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(T));
  var Dproj := D + '\' + Nombre + '.dproj';
  var X := TextoUtf8(Dproj);
  var Item := Format('        <RcItem Include="%s">'#13#10'            <ContainerId>ResourceItem</ContainerId>'#13#10'  ' +
      '          <ResourceType>%s</ResourceType>'#13#10'            <ResourceId>%s</ResourceId>'#13#10'        ' +
      '</RcItem>'#13#10, [Include, Tipo, Id]);
  var Ultimo := X.LastIndexOf('</DCCReference>');
  Exige(Ultimo > 0, 'sin DCCReference');
  var Fin := X.IndexOf(#10, Ultimo) + 1;
  X := Copy(X, 1, Fin) + Item + X.Substring(Fin);
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(X));
  ASale1 := D;
  ASale2 := Dproj;
end;

{ La propiedad nombre=valor (ya escapado) en el grupo de Base, donde la pone el IDE; si ya esta, cambia TODAS. }
procedure TRecursoInyeccion135.PonPropiedad(const Dproj: string; const Nombre: string; const Valor: string);
begin
  var X := TextoUtf8(Dproj);
  var X2 := TRegEx.Replace(X, Format('<%s>[^<]*</%s>', [Nombre, Nombre]), Format('<%s>%s</%s>', [Nombre, Valor.Replace('$', '$$'), Nombre]));
  if not TRegEx.IsMatch(X, Format('<%s>[^<]*</%s>', [Nombre, Nombre])) then
  begin
    var I := X.IndexOf('Condition="''$(Base)''!=''''"');
    I := X.IndexOf('</PropertyGroup>', I);
    X2 := Copy(X, 1, I) + Format('    <%s>%s</%s>'#13#10'    ', [Nombre, Valor, Nombre]) + X.Substring(I);
  end;
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(X2));
end;

function TRecursoInyeccion135.Build(const Dproj: string): string;
begin
  Result := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 300);
end;

{ La marca de la victima en algo de lo que salio del build (exe, .dres, .res). }
function TRecursoInyeccion135.MarcaEn(const D: string): string;
begin
  for var F in Ficheros(D, '*', True) do
  begin
    if TFile.Exists(F) and MatchStr(ExtractFileExt(F).ToLower, ['.exe', '.dres', '.res']) then
    begin
      if Crudo(F).Contains(AUtf8(MARCA)) then
        Exit(F);
    end;
  end;
  Result := '';
end;

procedure TRecursoInyeccion135.Mide;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  var Victima := Fuera + '\secreto.txt';
  Escribe(Victima, MARCA + ' de fuera de la jaula'#13#10, Ansi);
  Arranca([], 300);
  // en una cadena del .rc la barra escapa ("\b" de "\bppData" seria otro caracter): doblada, como la escribe msbuild para el
  // fichero del recurso; con una sola, el build viejo no abria la victima y el rojo no mostraba la fuga
  var VIC := Victima.Replace('\', '\\').Replace('&', '&amp;').Replace('"', '&quot;');
  var D: string;
  var Dproj: string;
  Proyecto(D, Dproj, 'Inyec1', Format('Resource_2 RCDATA &quot;%s&quot;&#13;&#10;Resource_1', [VIC]));
  var R := Build(Dproj);
  Writeln(Format('NOTA I1: la marca en lo que salio del build: %s', [MarcaEn(D)]));
  Check('I1 ResourceId con un salto que nombra la victima: BUILD-087, y la marca no sale (ROJO contra b3855afd: ' +
      'compilaba y la marca estaba en el exe)', (Abre(R, SR_BUILD_RECURSO_NOMBRE_FMT) or
    (Abre(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT) and R.Contains('<RcItem.ResourceId>'))) and not R.Contains(MARCA) and
    (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  // ...y uno que la puerta de las ordenes (BUILD-094) deja pasar: BUILD-087 a solas, que nada media
  Proyecto(D, Dproj, 'Inyec1b', 'Dos Nombres');
  R := Build(Dproj);
  Check('I1b un ResourceId con un blanco: BUILD-087', Abre(R, SR_BUILD_RECURSO_NOMBRE_FMT), Copy(R, 1, 300));
  Proyecto(D, Dproj, 'Inyec2', 'Resource_1', Format('RCDATA &quot;%s&quot;&#13;&#10;Resource_9 RCDATA', [VIC]));
  R := Build(Dproj);
  Check('I2 ...lo mismo por el ResourceType: BUILD-087 y la marca no sale',
    (Abre(R, SR_BUILD_RECURSO_NOMBRE_FMT) or (Abre(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT) and
    R.Contains('<RcItem.ResourceType>'))) and not R.Contains(MARCA) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec3', 'Resource_1', 'RCDATA', Format('datos.txt&quot;&#13;&#10;Resource_7 RCDATA &quot;%s', [VIC]));
  R := Build(Dproj);
  Check('I3 el fichero del RcItem con comillas y un salto: BUILD-088 y la marca no sale',
    (Abre(R, SR_BUILD_RECURSO_FICHERO_FMT) or (Abre(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT) and R.Contains('<RcItem>'))) and
    not R.Contains(MARCA) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  var Linea := Format('datos.txt&quot;&#13;&#10;Resource_7 RCDATA &quot;%s', [VIC]);
  Proyecto(D, Dproj, 'Inyec5', 'Resource_1', 'RCDATA', '$(Evil)');
  PonPropiedad(Dproj, 'Evil', Linea);
  R := Build(Dproj);
  Writeln(Format('NOTA I5: la marca en lo que salio del build: %s', [MarcaEn(D)]));
  Check('I5 el Include del RcItem por un macro con la linea dentro: negado por <Evil> (BUILD-051, el juicio de su valor ' +
      'como ruta) y la marca no sale (ROJO: en el exe)',
    (Abre(R, SR_BUILD_LECTURA_NO_VERIFICABLE_FMT) or Abre(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT)) and R.Contains('<Evil>') and
    not R.Contains(MARCA) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec6', 'Resource_1', 'RCDATA', Format('datos.txt%%22%%0D%%0AResource_7 RCDATA %%22%s', [VIC]));
  R := Build(Dproj);
  Check('I6 ...escapado con %22 y %0D%0A: BUILD-088 y la marca no sale',
    (Abre(R, SR_BUILD_RECURSO_FICHERO_FMT) or (Abre(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT) and R.Contains('<RcItem>'))) and
    not R.Contains(MARCA) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec7');
  PonPropiedad(Dproj, 'Icon_MainIcon', Format('$(BDS)\bin\delphi_PROJECTICON.ico%%22%%0D%%0ASONDA RCDATA %%22%s', [VIC]));
  R := Build(Dproj);
  Writeln(Format('NOTA I7: la marca en lo que salio del build: %s', [MarcaEn(D)]));
  Check('I7 Icon_MainIcon con %22%0D%0A y una linea que nombra la victima: BUILD-088 y la marca no sale (ROJO: en el exe)',
    Abre(R, SR_BUILD_RECURSO_FICHERO_FMT) and not R.Contains(MARCA) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec8');
  PonPropiedad(Dproj, 'Custom_Styles', Format('&quot;Sonda Fuera|VCLSTYLE|%s&quot;', [Victima.Replace('&', '&amp;')]));
  R := Build(Dproj);
  Writeln(Format('NOTA I8: la marca en lo que salio del build: %s', [MarcaEn(D)]));
  Check('I8 un estilo cuyo fichero es la victima, de fuera de la jaula: negado como lectura de fuera, y la marca no ' +
      'sale (ROJO: en el .res y en el exe)', Abre(R, SR_BUILD_LECTURA_FUERA_FMT) and not R.Contains(MARCA) and
    (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec9');
  PonPropiedad(Dproj, 'Custom_Styles', Format('Sonda|%s', [Victima.Replace('&', '&amp;')]));
  R := Build(Dproj);
  Check('I9 un estilo que no tiene la forma del IDE (Nombre|VCLSTYLE|fichero): BUILD-089',
    Abre(R, SR_BUILD_ESTILO_PROPIO_FMT) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  var Estilo := 'CONTENIDODELESTILOW31';
  Proyecto(D, Dproj, 'Estilo10');
  Escribe(D + '\mi estilo.vsf', Estilo + #13#10, Ansi);
  PonPropiedad(Dproj, 'Custom_Styles', '&quot;Mi Estilo|VCLSTYLE|mi estilo.vsf&quot;');
  R := Build(Dproj);
  var J := TJson.De(R);
  var Exe_ := RutaReal(J['output'].Txt);
  Check('I10 control: un estilo de la jaula en la forma del IDE (entre comillas, con espacios) compila y va en el exe',
    J['success'].Si and TFile.Exists(Exe_) and Crudo(Exe_).Contains(AUtf8(Estilo)), Dice([Copy(R, 1, 300), Exe_]));
  Proyecto(D, Dproj, 'Estilo11');
  PonPropiedad(Dproj, 'Custom_Styles', 'Windows10|VCLSTYLE|$(BDSCOMMONDIR)\Styles\Windows10.vsf;&quot;Windows10 ' +
      'Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\Windows10Dark.vsf&quot;');
  R := Build(Dproj);
  J := TJson.De(R);
  Check('I11 control: los estilos de serie del IDE ($(BDSCOMMONDIR)\Styles), como los escribe el IDE, compilan',
    J['success'].Si, Copy(R, 1, 400));
  Proyecto(D, Dproj, 'Inyec12');
  var X := TextoUtf8(Dproj);
  var I := X.LastIndexOf('</Project>');
  X := Copy(X, 1, I) + Format('    <ItemGroup><__Icon_MainIcon ' +
      'Include="$(BDS)\bin\delphi_PROJECTICON.ico%%22%%0D%%0ASONDA RCDATA %%22%s%%22%%0D%%0A//"/></ItemGroup>'#13#10, [VIC]) +
    X.Substring(I);
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(X));
  R := Build(Dproj);
  Check('I12 un item __Icon_MainIcon (nombre interno de los targets) con la linea dentro: BUILD-090 y la marca no sale ' +
      '(ROJO: en el .res)', Abre(R, SR_BUILD_NOMBRE_DE_LOS_TARGETS_FMT) and (MarcaEn(D) = ''),
    Dice([Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec13');
  var Rel := ExtractRelativePath(D + '\', Victima);
  PonPropiedad(Dproj, 'Custom_Styles', Format('S13|VCLSTYLE|x&lt;y\..\%s', [Rel]));
  R := Build(Dproj);
  Check('I13 un estilo con un "<" en un tramo que un .. anula: se juzga como lo ve Windows y sale, y la marca no sale ' +
      '(ROJO: en el .res)', Abre(R, SR_BUILD_LECTURA_FUERA_FMT) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec14', 'Resource_1', 'RCDATA', 'datos.txt', 'a\b');
  PonPropiedad(Dproj, 'BRCC_OutputDir', '..\..\out\');
  // (el proyecto en jail\a\b\Inyec14 y el .vrc en jail\a\out: desde el proyecto, jail\fuera, dentro; desde out, la victima)
  PonPropiedad(Dproj, 'Custom_Styles', 'S14|VCLSTYLE|..\..\..\fuera\secreto.txt');
  R := Build(Dproj);
  var Out14 := Jaula + '\a\out';
  Writeln(Format('NOTA I14: la marca en lo que salio del build: %s', [MarcaEn(Out14)]));
  Check('I14 un estilo relativo que sale desde BRCC_OutputDir (donde vive el .vrc) y no desde el proyecto: negado y la ' +
      'marca no sale (ROJO: en el .res)', Abre(R, SR_BUILD_LECTURA_FUERA_FMT) and (MarcaEn(D) = '') and (MarcaEn(Out14) = ''),
    Dice([Copy(R, 1, 300), MarcaEn(D)]));
  var I1 := Jaula + '\i1\i2';
  CreaCarpeta(I1);
  Proyecto(D, Dproj, 'Inyec15', 'Resource_1', 'RCDATA', 'datos.txt', 'p\q');
  PonPropiedad(Dproj, 'DCC_UnitSearchPath', '..\..\..\i1\i2;$(DCC_UnitSearchPath)');
  var Rc := D + '\sonda15.rc';
  Escribe(Rc, 'SONDA15 RCDATA "..\\..\\..\\fuera\\secreto.txt"'#13#10);
  var Ra := Llama('delphi_config', ['command', 'add-unit', 'path', Rc, 'project', Dproj], 120);
  R := Build(Dproj);
  Check('I15 un .rc con un relativo que desde su carpeta queda dentro y desde una carpeta del search path sale (y ' +
      'existe): negado y la marca no sale (ROJO: en el exe)', not Fallo(Ra) and Abre(R, SR_BUILD_RC_FMT) and (MarcaEn(D) = ''),
    Dice([Copy(Ra, 1, 200), Copy(R, 1, 300), MarcaEn(D)]));
  Proyecto(D, Dproj, 'Inyec16');
  PonPropiedad(Dproj, 'Debugger_Launcher', '/usr/bin/xterm -e &quot;%debuggee%&quot;');
  R := Build(Dproj);
  J := TJson.De(R);
  Check('I16 control: el Debugger_Launcher que escribe el IDE no es una ruta y el proyecto compila (ROJO: BUILD-051)',
    J['success'].Si, Copy(R, 1, 400));
  Proyecto(D, Dproj, 'Limpio');
  R := Build(Dproj);
  J := TJson.De(R);
  Exe_ := RutaReal(J['output'].Txt);
  Check('I4 control (regla 7): el recurso como lo escribe el IDE compila y el exe lleva el contenido del fichero',
    J['success'].Si and TFile.Exists(Exe_) and Crudo(Exe_).Contains(AUtf8(DATOS)), Dice([Copy(R, 1, 300), Exe_]));
end;

initialization
  Apunta('recurso_inyeccion_135', '1.35 (W31 y revisores): lo que msbuild escribe en un .rc que genera no nombra otro fichero',
    TRecursoInyeccion135);

end.
