unit Bat.RaizDeDiseno1202;

{ Lo que es la raiz de un designer para el IDE, por sus JUECES (1.20.2).

  Lsp.ProjectUnits la decidia con una lista de nombres (TFrame, TCustomFrame,
  TDataModule, TForm, TCustomForm, TForm3D) por las clases de la propia unidad
  y, si la cadena salia de ella, por el SUFIJO de la ultima clase vista (TBaseFrame
  = frame); el ayudante, sin --root, por el nombre ('frame' dentro); check-binding
  por otra lista (RAICES_DE_FORM). Medido el 18-oct-2026 contra las 654 unidades
  con designer de los .dproj de los Samples: la lista fallaba en las 39 cuya
  cadena sale de la unidad (una base del usuario en otra unidad, TAndroidService,
  TDSServerModule, TWebModule). Ahora, por orden: lo que dice quien la crea
  (delphi_create), el registro del IDE (<DesignClass> del .dproj que la lista) y,
  sin el, la cadena por el motor hasta la primera clase que la tabla conoce, con
  su categoria por la jerarquia de la tabla. Lo que no se sabe, se dice (CFG-122).

    P1 un data module sobre una base del usuario en OTRA unidad (TBaseDM):
       (Datos: TDataModule), <DesignClass>TDataModule, CreateForm (ROJO: sin
       DesignClass, era una form)
    P2 un frame sobre una base del usuario en otra unidad (TBaseMarco): TFrame y
       SIN CreateForm (ROJO: el sufijo no decia frame, y le ponia CreateForm)
    P3 un TWebModule: (WM: TWebModule) y su DesignClass (ROJO: una form)
    P4 una form sobre TPanelFrame (otra unidad, = class(TForm)): form con
       CreateForm (ROJO: el sufijo Frame la hacia frame, sin CreateForm)
    P5 una base que nadie declara: la nota CFG-122 con su porque, registrada como
       form (ROJO: sin nota)
    P6 el registro del IDE: la base que el IDE nombra en un .dproj (TBaseDM) pasa
       al otro proyecto que la registra (ROJO: TDataModule o nada)
    P7 ...y un rename de la unidad no la pierde: desde V19 (1.23) un move es el
       del operador y no toca el .dproj (antes se re-apuntaba, y en la 1.20.2 la
       perdia); la nota nombra el proyecto y el .dfm que se quedo atras
    P8 preview de P2: el ayudante lo lee en un FRAME (root.kind) (ROJO: form)
    P9 check-binding del TWebModule con un componente sin campo: completo, lo
       nombra (ROJO: TWebModule no estaba en la lista; a medias y callado)
    C1 control: un frame sobre TFrame directo sigue sin CreateForm

  De tests\python\test_raiz_de_diseno_1202.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRaizDeDiseno1202 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
    procedure Unidad(const Dir: string; const Nombre: string; const Uses_: string; const Tipos: string; const Var_: string = '');
    function AddUnit(const Proyecto: string; const Pas: string): string;
    function EntradaDproj(const Dproj: string; const Include: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRaizDeDiseno1202.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TRaizDeDiseno1202.Guarda(const Ruta: string; const ElTexto: string);
begin
  Escribe(Ruta, Crlf(ElTexto));
end;

procedure TRaizDeDiseno1202.Unidad(const Dir: string; const Nombre: string; const Uses_: string; const Tipos: string; const Var_: string = '');
begin
  Guarda(Dir + '\' + Nombre + '.pas', Format('unit %s;'#10#10'interface'#10#10'uses'#10'  ' +
      '%s;'#10#10'type'#10'%s'#10'%simplementation'#10#10'{$R *.dfm}'#10#10'end.'#10,
    [Nombre, Uses_, Tipos, IfThen((Var_ <> ''), Format('var'#10'  %s'#10#10, [Var_]), '')]));
end;

function TRaizDeDiseno1202.AddUnit(const Proyecto: string; const Pas: string): string;
begin
  Result := Llama('delphi_config', ['project', Proyecto, 'command', 'add-unit', 'path', Pas], 300);
end;

function TRaizDeDiseno1202.EntradaDproj(const Dproj: string; const Include: string): string;
begin
  var M := TRegEx.Match(TalCual(Dproj), Format('<DCCReference Include="%s">(.*?)</DCCReference>', [TRegEx.Escape(Include)]),
    [roSingleLine]);
  if M.Success then
    Result := M.Groups[1].Value
  else
    Result := '';
end;

procedure TRaizDeDiseno1202.Mide;
begin
  Arranca([], 300);
  Check('preparacion: las tablas del disenador estan', Todos(Tablas(Srv), TablaLista));
  var PV := Jaula + '\vcl';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PRaiz', 'dir', PV]);
  Check('preparacion: proyecto VCL', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var DPR := PV + '\PRaiz.dpr';
  var Dproj_2 := PV + '\PRaiz.dproj';
  // P1: la base del usuario en otra unidad (la sigue el motor)
  Unidad(PV, 'UBaseDM', 'System.Classes', '  TBaseDM = class(TDataModule)'#10'  end;'#10);
  Guarda(PV + '\UBaseDM.dfm', '''
    object BaseDM: TBaseDM
      Height = 150
      Width = 215
    end

    ''');
  Unidad(PV, 'UDatos', 'System.Classes, UBaseDM', '  TDatos = class(TBaseDM)'#10'  end;'#10, 'Datos: TDatos;');
  Guarda(PV + '\UDatos.dfm', 'inherited Datos: TDatos'#10'end'#10);
  R := AddUnit(Dproj_2, PV + '\UDatos.pas');
  var DprLeido := TalCual(DPR);
  Check('P1 data module sobre una base de otra unidad: {Datos: TDataModule} y CreateForm',
    DprLeido.Contains('UDatos in ''UDatos.pas'' {Datos: TDataModule}') and DprLeido.Contains('CreateForm(TDatos, Datos)'),
    Copy(R, 1, 300) + DprLeido);
  Check('P1 ...y <DesignClass>TDataModule en el .dproj',
    EntradaDproj(Dproj_2, 'UDatos.pas').Contains('<DesignClass>TDataModule</DesignClass>'),
    EntradaDproj(Dproj_2, 'UDatos.pas'));
  // P2: un frame sobre una base de otra unidad cuyo nombre no dice frame
  Unidad(PV, 'UBaseMarco', 'Vcl.Forms', '  TBaseMarco = class(TFrame)'#10'  end;'#10);
  Guarda(PV + '\UBaseMarco.dfm', '''
    object BaseMarco: TBaseMarco
      Left = 0
      Top = 0
      Width = 320
      Height = 240
      TabOrder = 0
    end

    ''');
  Unidad(PV, 'UMarcoHijo', 'Vcl.Forms, UBaseMarco', '  TMarcoHijo = class(TBaseMarco)'#10'  end;'#10);
  Guarda(PV + '\UMarcoHijo.dfm', 'inherited MarcoHijo: TMarcoHijo'#10'end'#10);
  R := AddUnit(Dproj_2, PV + '\UMarcoHijo.pas');
  DprLeido := TalCual(DPR);
  Check('P2 frame sobre una base de otra unidad: {MarcoHijo: TFrame} y SIN CreateForm',
    DprLeido.Contains('{MarcoHijo: TFrame}') and not DprLeido.Contains('CreateForm(TMarcoHijo'), Copy(R, 1, 300) + DprLeido);
  // P3: un TWebModule
  Unidad(PV, 'UWeb', 'System.Classes, Web.HTTPApp', '  TWM = class(TWebModule)'#10'  end;'#10, 'WM: TWM;');
  Guarda(PV + '\UWeb.dfm', '''
    object WM: TWM
      Actions = <>
      Height = 230
      Width = 415
      object Timer1: TTimer
        Left = 24
        Top = 16
      end
    end

    ''');
  R := AddUnit(Dproj_2, PV + '\UWeb.pas');
  DprLeido := TalCual(DPR);
  Check('P3 un TWebModule: {WM: TWebModule} y su DesignClass', DprLeido.Contains('{WM: TWebModule}') and
    EntradaDproj(Dproj_2, 'UWeb.pas').Contains('<DesignClass>TWebModule</DesignClass>'), Copy(R, 1, 300) + DprLeido);
  // P4: el sufijo no es un hecho
  Unidad(PV, 'UPanelFrame', 'Vcl.Forms', '  TPanelFrame = class(TForm)'#10'  end;'#10);
  Guarda(PV + '\UPanelFrame.dfm', '''
    object PanelFrame: TPanelFrame
      Left = 0
      Top = 0
      ClientHeight = 100
      ClientWidth = 100
    end

    ''');
  Unidad(PV, 'UHostF', 'Vcl.Forms, UPanelFrame', '  TFormHostF = class(TPanelFrame)'#10'  end;'#10, 'FormHostF: TFormHostF;');
  Guarda(PV + '\UHostF.dfm', 'inherited FormHostF: TFormHostF'#10'end'#10);
  R := AddUnit(Dproj_2, PV + '\UHostF.pas');
  DprLeido := TalCual(DPR);
  Check('P4 una form sobre TPanelFrame (= class(TForm)): {FormHostF} y CreateForm', DprLeido.Contains('{FormHostF}') and
    DprLeido.Contains('CreateForm(TFormHostF, FormHostF)'), Copy(R, 1, 300) + DprLeido);
  // P5: sin juez, se dice
  Unidad(PV, 'UFantasma', 'Vcl.Forms', '  TFantasmaHija = class(TNoLaDeclaraNadie)'#10'  end;'#10,
    'FantasmaHija: TFantasmaHija;');
  Guarda(PV + '\UFantasma.dfm', 'object FantasmaHija: TFantasmaHija'#10'end'#10);
  R := AddUnit(Dproj_2, PV + '\UFantasma.pas');
  DprLeido := TalCual(DPR);
  Check('P5 una base que nadie declara: la nota con la clase en que se acaba, y registrada como form',
    Es(R, SN_UNIT_RAIZ_SIN_JUEZ_FMT) and R.Contains('TNoLaDeclaraNadie') and DprLeido.Contains('{FantasmaHija}'),
    Copy(R, 1, 500));
  // P6: el registro del IDE manda; aqui, la base del usuario que a veces nombra (TdmlMainComp en los Samples), escrita en el
  // .dproj de PRaiz
  var Xml := TalCual(Dproj_2);
  var Viejo := EntradaDproj(Dproj_2, 'UDatos.pas');
  Escribe(Dproj_2, Xml.Replace(Viejo, Viejo.Replace('<DesignClass>TDataModule</DesignClass>',
    '<DesignClass>TBaseDM</DesignClass>')));
  // (en una carpeta hermana: el registro lo encuentra subiendo desde la unidad)
  var PD := Jaula + '\dos';
  R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PDos', 'dir', PD]);
  Check('preparacion: un segundo proyecto al lado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Dproj2 := PD + '\PDos.dproj';
  R := AddUnit(Dproj2, PV + '\UDatos.pas');
  Check('P6 el registro del IDE de OTRO proyecto: {Datos: TBaseDM} y su DesignClass',
    TalCual(PD + '\PDos.dpr').Contains('{Datos: TBaseDM}') and
    EntradaDproj(Dproj2, '..\vcl\UDatos.pas').Contains('<DesignClass>TBaseDM</DesignClass>'), Copy(R, 1, 300) +
    EntradaDproj(Dproj2, '..\vcl\UDatos.pas'));
  // P7: un rename de la unidad, como un operador: el .dproj no se toca (lo que registro el IDE se queda donde estaba) y la
  // nota lo dice, con el .dfm que se quedo atras
  var Antes7 := Crudo(Dproj_2);
  R := Llama('delphi_move', ['path', PV + '\UDatos.pas', 'dest', PV + '\UDatosB.pas']);
  Check('P7 rename: el .dproj byte a byte (con su <DesignClass>TBaseDM), la nota nombra el proyecto y el .dfm',
    (Crudo(Dproj_2) = Antes7) and EntradaDproj(Dproj_2, 'UDatos.pas').Contains('<DesignClass>TBaseDM</DesignClass>') and
    R.ToLower.Contains((Virtual(Larga(DPR)) + ' (1 ').ToLower) and Es(R, SN_FILE_PAR_PARTIDO_FMT) and R.Contains('UDatos.dfm'),
    Cola(R, 800));
  // P8: el --root del preview, por el mismo juez
  R := Llama('delphi_designer', ['command', 'preview', 'path', PV + '\UMarcoHijo.dfm'], 300);
  var D := TJson.De(R);
  Check('P8 preview del frame de P2: el ayudante lo lee en un frame', D['root']['kind'].Txt = 'frame', Copy(R, 1, 400));
  // P9: check-binding del TWebModule: completo
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', PV + '\UWeb.dfm']);
  D := TJson.De(R);
  Check('P9 check-binding de un TWebModule: completo, nombra el Timer1 sin campo', not (D['partialNote'].Algo) and
    Alguno(D['componentsWithoutField'].Textos, function(const XLeido: string): Boolean
begin
  Result := XLeido.Contains('Timer1');
end), Copy(R, 1, 500));
  // C1: control
  R := Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarcoDirecto', 'project', Dproj_2]);
  DprLeido := TalCual(DPR);
  Check('C1 control: un frame de delphi_create sigue con TFrame y sin CreateForm',
    DprLeido.Contains('{FrameUMarcoDirecto: TFrame}') and not DprLeido.Contains('CreateForm(TFrameUMarcoDirecto'),
    Copy(R, 1, 300));
end;

initialization
  Apunta('raiz_de_diseno_1202', 'raiz de diseno por sus jueces 1202', TRaizDeDiseno1202);

end.
