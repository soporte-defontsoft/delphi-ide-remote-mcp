unit Bat.RevisorPaisaje1280;

{ Los fallos de hoy que encontro el revisor del paisaje sobre TODO src antes del ritual de la 1.28 (J1-J11
  de la lista de cierre, seccion J), los que se ven desde fuera. J2 va en test_set_propiedad_usuario_1192
  (S17b), J10 en test_remoterun, J7 y J8 en test_paisaje (sus reglas, con mutante); J9 (delete del disenador
  con el cerrojo) no tiene una prueba de fuera barata: lo que hace delete lo cubren las del disenador.

    R1 (J1) insert=metodo de un metodo GENERICO que ya tiene su implementacion: negado entero y el fichero
       como estaba (escribia una segunda: E2004 en dcc)
    R2 (J3) set-property con un $(X) en el valor: sin la pisada falsa ("msbuild reads ... instead")
    R2b control: un grupo de esa plataforma escrito DESPUES gana de verdad, y eso si se dice
    R3 (J4) un form de clase TBaseForm llamado FormMain: create kind=form-vcl ancestor=TBaseForm lo hereda
       (era CREATE-038: se buscaba por T + su nombre)
    R4 (J5) una DCCReference ".\UMain.pas" con el .dpr 'UMain.pas': view la ve y remove-unit la quita
    R5 (J6) create kind=include con project=<algo que no es un proyecto>: negado y nada creado
    R6 (J11) get-sdk active=xyz: PAS-073 antes de nada (se tomaba por un no sin decirlo); active=on pasa

  Rojo contra eefa8b8 (cfg036): R1-R6.

  De tests\python\test_revisor_paisaje_1280.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRevisorPaisaje1280 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
    procedure Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
  public
    procedure Mide; override;
  end;

procedure TRevisorPaisaje1280.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, 'ï»¿' + AUtf8(ElTexto.Replace(#10, #13#10)));
end;

procedure TRevisorPaisaje1280.Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', Nombre, 'dir', D]);
  ASale1 := D;
  ASale2 := D + '\' + Nombre + '.dpr';
  ASale3 := D + '\' + Nombre + '.dproj';
end;

procedure TRevisorPaisaje1280.Mide;
var
  N: string;
  U: TJson;
begin
  Arranca([], 300);
  // R1 (J1)
  var D1: string;
  var Nada1: string;
  var Nada2: string;
  Proyecto(D1, Nada1, Nada2, 'PGen');
  var Ugen := D1 + '\UGen.pas';
  Guarda(Ugen, '''
    unit UGen;

    interface

    type
      TFoo = class
      public
        procedure Bar<T>(X: T);
      end;

    implementation

    procedure TFoo.Bar<T>(X: T);
    begin
    end;

    end.

    ''');
  var Antes := TalCual(Ugen);
  var R := Llama('delphi_edit', ['path', Ugen, 'insert', 'metodo', 'inclass', 'TFoo', 'code',
    'procedure Bar<T>(X: T);'#10'begin'#10'end;']);
  Check('R1 insert=metodo de un metodo generico que ya esta entero: negado y el fichero como estaba',
    Es(R, SR_EDIT_EXISTE_ENTERO_DECLARACION_LINEA_FMT) and (TalCual(Ugen) = Antes),
    Dice([Copy(R, 1, 300), Cola(TalCual(Ugen), 160)]));
  // R2 (J3)
  var D2: string;
  var Dproj2: string;
  Proyecto(D2, Nada1, Dproj2, 'PProp');
  R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj2, 'name', 'MiSalida', 'value', '.\$(Platform)\bin',
    'platform', 'Win32', 'config', 'Debug']);
  Check('R2 set-property con $(Platform) en el valor: puesta y sin la pisada falsa', Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and
    not R.Contains('msbuild reads'), Copy(R, 1, 400));
  // control: un grupo de Win32 escrito al final, que msbuild lee despues que el de Win32 Debug
  var B := Crudo(Dproj2);
  var I := B.LastIndexOf('</Project>');
  B := Copy(B, 1, I) + '    <PropertyGroup Condition="''$(Platform)''==''Win32''">'#13#10'        ' +
      '<MiOtra>tarde</MiOtra>'#13#10'    </PropertyGroup>'#13#10 + B.Substring(I);
  EscribeCrudo(Dproj2, B);
  R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj2, 'name', 'MiOtra', 'value', 'temprano', 'platform',
    'Win32', 'config', 'Debug']);
  Check('R2b control: un grupo posterior que gana de verdad SI se dice, con lo que lee msbuild',
    Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and R.Contains('msbuild reads tarde instead'), Copy(R, 1, 400));
  // R3 (J4)
  var D3: string;
  var Dproj3: string;
  Proyecto(D3, Nada1, Dproj3, 'PBase');
  for var F in ['UMain.pas', 'UMain.dfm', 'PBase.dpr'] do
  begin
    var P := D3 + '\' + F;
    B := Crudo(P);
    N := B.Replace('TFormMain', 'TBaseForm');
    Exige(N <> B, F);
    EscribeCrudo(P, N);
  end;
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UHija', 'project', Dproj3, 'ancestor', 'TBaseForm']);
  var Hija := D3 + '\UHija.pas';
  Check('R3 un form de clase TBaseForm llamado FormMain: create ancestor=TBaseForm lo hereda (era CREATE-038)',
    not Fallo(R) and Existe(Hija) and TalCual(Hija).Contains('(TBaseForm)'), Copy(R, 1, 300));
  // R4 (J5)
  var D4: string;
  var Dproj4: string;
  Proyecto(D4, Nada1, Dproj4, 'PRef');
  B := Crudo(Dproj4);
  N := B.Replace('<DCCReference Include="UMain.pas">', '<DCCReference Include=".\UMain.pas">');
  Exige(N <> B, Cola(B, 600));
  EscribeCrudo(Dproj4, N);
  R := Llama('delphi_config', ['command', 'view', 'project', Dproj4, 'section', 'units']);
  try
    U := TJson.Cargado(R)['units'];
  except
    U := TJson.De('[]');
  end;
  Check('R4a una DCCReference ".\UMain.pas" con el .dpr UMain.pas: view la ve en el .dproj (decia dproj:false)',
    Alguno(U.Lista, function(const XLeido: TJson): Boolean
begin
  Result := (XLeido['unit'].Txt = 'UMain') and (XLeido['dproj'].Si or not XLeido.Trae('dproj'));
end), Copy(R, 1, 300));
  R := Llama('delphi_config', ['command', 'remove-unit', 'project', Dproj4, 'path', D4 + '\UMain.pas']);
  Check('R4b remove-unit la quita tambien del .dproj (quedaba huerfana)', Abre(R, SN_UNIT_REMOVED_FMT) and
    not TalCual(Dproj4).Contains('UMain.pas'), Dice([Copy(R, 1, 300), Cola(TalCual(Dproj4), 500)]));
  // R5 (J6)
  var D5: string;
  Proyecto(D5, Nada1, Nada2, 'PInc');
  R := Llama('delphi_create', ['kind', 'include', 'name', 'Notas', 'project', D5 + '\.gitignore', 'content',
    '{$DEFINE SONDA}']);
  Check('R5 create kind=include con project=.gitignore: negado y nada creado (lo creaba y callaba)', Rechazado(R) and
    Es(R, SR_UNIT_PROJECT_EXT_FMT) and not Existe(D5 + '\Notas.inc'), Copy(R, 1, 300));
  // R6 (J11)
  R := Llama('delphi_paserver', ['command', 'get-sdk', 'name', 'NoExiste', 'active', 'xyz']);
  Check('R6 get-sdk active=xyz: PAS-073 antes de nada (se tomaba por un no sin decirlo)', Rechazado(R) and
    Es(R, SR_PASERVER_ACTIVE_NO_ES_SINO_FMT), Copy(R, 1, 300));
  R := Llama('delphi_paserver', ['command', 'get-sdk', 'name', 'NoExiste', 'active', 'on']);
  Check('R6b active=on es de la gramatica: sigue hasta el perfil (no PAS-073)', Rechazado(R) and
    NoEs(R, SR_PASERVER_ACTIVE_NO_ES_SINO_FMT) and R.Contains('NoExiste'), Copy(R, 1, 300));
end;

initialization
  Apunta('revisor_paisaje_1280', 'revisor del paisaje 1.28 (J1-J11)', TRevisorPaisaje1280);

end.
