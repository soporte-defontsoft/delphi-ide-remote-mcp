unit Bat.BuildCualifica1211;

{ BUILD-049 (1.21.1): un F2613 de una unit sin ambito que SI existe bajo uno.
  Hermes (punto 9 de la 1.18.2) escribio `uses Dialogs` en un proyecto FMX: F2613,
  sin candidatas, y la nota mandaba a add-searchpath o a "el componente no esta
  instalado" - y lo que faltaba era escribirla cualificada (FMX.Dialogs), porque
  los ambitos del proyecto (DCC_Namespace) no incluyen FMX ni Vcl. El juez es lo
  que hay en disco (los <ambito>.<unit>.pas de las raices y de la biblioteca), no
  una lista de ambitos.

    Q1 uses Dialogs en una consola: F2613, Dialogs sin sourceFolders y con
       qualified = FMX.Dialogs y Vcl.Dialogs; la nota lleva BUILD-049
    Q2 el consejo cierra el bucle: con Vcl.Dialogs compila
    Q3 una unit que no existe con ningun nombre: ni qualified ni BUILD-049
    Q4 una unit cualificada del PROPIO workspace (Casa.UQualX.pas): qualified
    Q5 una cualificada detras de un junction a FUERA de la jaula: no se ofrece

  Q1 y Q4 son ROJAS contra 1.21.0 (pasar su exe como argumento).

  De tests\python\test_build_cualifica_1211.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  UNIDAD = '''
    unit %s;

    interface

    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
      Result := 1;
    end;

    end.

    ''';

type
  TBuildCualifica1211 = class(TPrueba)
  strict private
    DPR: string;
    Dproj: string;
    Original: string;
    procedure Compila(out ASale1: TJson; out ASale2: string; const Usos: string);
    function Falta(const J: TJson; const UnidadLeido: string): TJson;
  public
    procedure Mide; override;
  end;

{ Compila la consola con esos usos delante de los suyos; el JSON del build. }
procedure TBuildCualifica1211.Compila(out ASale1: TJson; out ASale2: string; const Usos: string);
begin
  Escribe(DPR, Crlf(StringReplace(Original, 'uses', 'uses'#10'  ' + Usos + ',', [])));
  var R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 600);
  try
    ASale1 := TJson.Cargado(R);
    ASale2 := R;
    Exit;
  except
    ASale1 := TJson.De('{}');
    ASale2 := R;
    Exit;
  end;
end;

function TBuildCualifica1211.Falta(const J: TJson; const UnidadLeido: string): TJson;
begin
  Result := Primero(J['missingUnits'].Lista, function(const M: TJson): Boolean
begin
  Result := (M['unit'].Txt = UnidadLeido);
end);
end;

procedure TBuildCualifica1211.Mide;
begin
  var P := Jaula + '\cual';
  var Vend := Jaula + '\vendor';
  CreaCarpeta(Vend);
  var Fuera := OtraCarpeta('build_cualifica_1211-fuera');
  Arranca([], 600);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Cual', 'dir', P]);
  Check('preparacion: consola Cual', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  DPR := P + '\Cual.dpr';
  Dproj := P + '\Cual.dproj';
  Original := TextoUtf8(DPR);
  var J: TJson;
  Compila(J, R, 'Dialogs');
  var D := Falta(J, 'Dialogs');
  var Nota := J['missingUnitsNote'];
  Check('Q1 uses Dialogs: F2613 y Dialogs sin sourceFolders (el caso existe en esta maquina)', J['success'].No and
    D.Hay and not (D['sourceFolders'].Algo), Copy(R, 1, 400));
  Check('Q1b ...con qualified = FMX.Dialogs y Vcl.Dialogs', D.Hay and
    (Menos(['FMX.Dialogs', 'Vcl.Dialogs'], Menos(D['qualified'].Textos, nil)) = nil), D.Txt);
  Check('Q1c ...y la nota dice que se cualifique (BUILD-049)', Es(Nota.Txt, SN_BUILD_MISSING_UNITS_QUALIFY),
    Copy(Nota.Txt, 1, 400));
  Compila(J, R, 'Vcl.Dialogs');
  Check('Q2 cualificada como dice, compila', J['success'].Si, Copy(R, 1, 300));
  Compila(J, R, 'NoSuchUnitXyzQ');
  D := Falta(J, 'NoSuchUnitXyzQ');
  Check('Q3 una unit que no existe con ningun nombre: ni qualified ni BUILD-049', D.Hay and not D.Trae('qualified') and
    not Es(J['missingUnitsNote'].Txt, SN_BUILD_MISSING_UNITS_QUALIFY), Copy(R, 1, 400));
  Escribe(Vend + '\Casa.UQualX.pas', Crlf(Format(UNIDAD, ['Casa.UQualX'])));
  Compila(J, R, 'UQualX');
  D := Falta(J, 'UQualX');
  Check('Q4 una cualificada del propio workspace: qualified = Casa.UQualX', D.Hay and
    Iguales(D['qualified'].Textos, ['Casa.UQualX']), Copy(BoolToStr(D.Algo or J.Algo, True), 1, 300));
  Escribe(Fuera + '\Fuera.UQualY.pas', Crlf(Format(UNIDAD, ['Fuera.UQualY'])));
  var Enlace := Jaula + '\enlace-fuera';
  if Junction(Enlace, Fuera) then
  begin
    Compila(J, R, 'UQualY');
    D := Falta(J, 'UQualY');
    Check('Q5 una cualificada detras de un junction a fuera de la jaula no se ofrece', D.Hay and not D.Trae('qualified'),
      Copy(BoolToStr(D.Algo or J.Algo, True), 1, 300));
    // el enlace, no lo de detras
    Borra(Enlace);
  end
  else
    Check('Q5 (preparacion): el junction se pudo crear', False, Enlace);
end;

initialization
  Apunta('build_cualifica_1211', 'build cualifica 1.21.1', TBuildCualifica1211);

end.
