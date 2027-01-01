unit Bat.LectorOtroFichero128;

{ C9 de la 1.28: lo que dice el lector del IDE se atribuye al componente del form
  SOLO si lo dijo leyendo ESE form (TIgnorada.Fichero), no un frame en linea ni un
  ancestro con un componente que se llama igual; y lo que una clase define POR CODIGO
  sin escritor (su DefineProperties) no es "el valor que ya da la clase".

  Medido en produccion (e331d4c, 5-nov-2026, sandbox C9Lectura):
    - un frame en linea cuyo propio .fmx tiene su Edit1 con FontColor = -65536 (el
      lector no lo carga): set del Edit1 del FORM, FontColor = claRed, escribia DOS
      lineas - TextSettings.FontColor = claRed, la del escritor, y ademas la suya
      FontColor = claRed, porque el salto del frame se tomaba por el del form
      (ConLasPropiedadesDelIde);
    - un ancestro con ese Edit1 roto: set del Edit1 de la HIJA, FontColor = claRed,
      se negaba con DSGN-149 "el lector no carga ESE valor", cuando el que no carga
      es el -65536 del ancestro (CargaLoPuesto); la politica es escribirlo con
      readerNote DSGN-159 (el form ya no cargaba);
    - set Label1.Font.Size = 20 en un TLabel FMX escribe TextSettings.Font.Size = 20
      y contestaba notStored DSGN-165 "es el valor que la clase ya da": FMX define
      Font.Size por codigo, solo para leer, y su lector lo pone en TextSettings.

    O1 frame roto: set del Edit1 del form escribe la linea del escritor y NO la suya
       (ROJO en produccion: las dos)
    O2 ancestro roto: set del Edit1 de la hija no se niega (ROJO en produccion: DSGN-149)
    O3 ...y la respuesta dice que no se juzgo (readerNote DSGN-159) (ROJO contra 10dd26b3: la hija, sin su
       ancestro de la carpeta, salia a medias y el juez de lo que guarda el IDE se quedaba con eso)
    O3b lo mismo con el ancestro en OTRA carpeta del proyecto (lo trae FormsLejanos): DSGN-159 (ROJO
       contra 41e0f2fd y contra la 1.34: el juez se quedaba con la vuelta sin el, la de preview)
    O4 guarda: el valor malo en el PROPIO form se sigue negando (DSGN-149): el fichero
       que dice el lector del form propuesto es el form
    O5 Font.Size de un TLabel FMX: storedIn con TextSettings.Font.Size, no notStored
       (ROJO en produccion: DSGN-165)
    O6 FontColor de un TEdit FMX: storedIn con TextSettings.FontColor (ROJO en
       produccion: DSGN-165)
    O7 la nota de O5 dice que su clase solo la lee por codigo, no "stored False"
       (ROJO contra el primer arreglo, c9-lector: lo decia de Font.Size)

  De tests\python\test_lector_otro_fichero_128.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  CABECERA = '  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''F'''#13#10'  ClientHeight = 480'#13#10'  ClientWidth = ' +
      '640'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  FormFactor.Devices = ' +
      '[Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10;
  EDIT1 = '  object Edit1: TEdit'#13#10'{malo}    Position.X = 10.000000000000000000'#13#10'    Position.Y = ' +
      '10.000000000000000000'#13#10'    TabOrder = 0'#13#10'  end'#13#10;
  MALO = '    FontColor = -65536'#13#10;
  LA_USES = 'uses'#13#10'  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,'#13#10'  ' +
      'FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls, FMX.Edit{mas};'#13#10;

type
  TLectorOtroFichero128 = class(TPrueba)
  strict private
    function Guarda(const Nombre: string; const Ext: string; const ElTexto: string; Dir: string = ''): string;
    procedure Unidad(const Nombre: string; const Clase: string; const Ancestro: string; const Campos: string; const MasUses: string = ''; Dir: string = '');
    function Bloque(const P: string; const Nombre: string): TArray<string>;
    function Setp(const P: string; const Comp: string; const Prop: string; const Valor: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLectorOtroFichero128.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLectorOtroFichero128.Guarda(const Nombre: string; const Ext: string; const ElTexto: string; Dir: string = ''): string;
begin
  if Dir = '' then
    Dir := Jaula;
  CreaCarpeta(Dir);
  var P := Dir + '\' + Nombre + Ext;
  EscribeCrudo(P, 'ï»¿' + AUtf8(ElTexto));
  Result := P;
end;

procedure TLectorOtroFichero128.Unidad(const Nombre: string; const Clase: string; const Ancestro: string; const Campos: string; const MasUses: string = ''; Dir: string = '');
begin
  if Dir = '' then
    Dir := Jaula;
  Guarda(Nombre, '.pas', Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'%s'#13#10'type'#13#10'  %s = ' +
      'class(%s)'#13#10'%s  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.fmx}'#13#10#13#10'end.'#13#10,
    [Nombre, LA_USES.Replace('{mas}', MasUses), Clase, Ancestro, Campos]), Dir);
end;

{ Las lineas del objeto Nombre en el form p (de su 'object/inherited' a su 'end'). }
function TLectorOtroFichero128.Bloque(const P: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := TalCual(P).Split([#13#10]);
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    if ((L.Trim.Split([':'])[0]).Split([' '])[High((L.Trim.Split([':'])[0]).Split([' ']))] = Nombre) and
      (L.Trim.StartsWith('object ') or L.Trim.StartsWith('inherited ')) then
    begin
      var Sangria := Length(L) - Length(L.TrimLeft);
      for var J := I + 1 to Length(LasLineas) - 1 do
      begin
        if (LasLineas[J].Trim = 'end') and (Length(LasLineas[J]) - Length(LasLineas[J].TrimLeft) = Sangria) then
          Exit(Cada(Tajada(LasLineas, I + 1, J), function(X: string): string
begin
  Result := X.Trim;
end));
      end;
    end;
  end;
  Result := nil;
end;

function TLectorOtroFichero128.Setp(const P: string; const Comp: string; const Prop: string; const Valor: string): string;
begin
  Result := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', Comp, 'prop', Prop, 'value', Valor], 240);
end;

procedure TLectorOtroFichero128.Mide;
begin
  // el frame en linea, con SU Edit1 roto
  Guarda('UMarcoM', '.fmx', 'object FrameM: TFrameM'#13#10'  Size.Width = 320.000000000000000000'#13#10'  Size.Height = ' +
      '240.000000000000000000'#13#10'  Size.PlatformDefault = False'#13#10 + EDIT1.Replace('{malo}', MALO) + 'end'#13#10);
  Unidad('UMarcoM', 'TFrameM', 'TFrame', '    Edit1: TEdit;'#13#10);
  var PF := Guarda('UFormF', '.fmx', 'object FormF: TFormF'#13#10 + CABECERA + EDIT1.Replace('{malo}', '') +
    '  inline Marco1: TFrameM'#13#10'    Position.X = 10.000000000000000000'#13#10'    Position.Y = ' +
        '60.000000000000000000'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10);
  Unidad('UFormF', 'TFormF', 'TForm', '    Edit1: TEdit;'#13#10'    Marco1: TFrameM;'#13#10, ', UMarcoM');
  // el ancestro con su Edit1 roto, y la hija que lo hereda
  Guarda('UBaseB', '.fmx', 'object FormB: TFormB'#13#10 + CABECERA + EDIT1.Replace('{malo}', MALO) + 'end'#13#10);
  Unidad('UBaseB', 'TFormB', 'TForm', '    Edit1: TEdit;'#13#10);
  var PH := Guarda('UHijaH', '.fmx', 'inherited FormH: TFormH'#13#10'  Caption = ''H'''#13#10'  inherited Edit1: ' +
      'TEdit'#13#10'    Position.X = 20.000000000000000000'#13#10'  end'#13#10'end'#13#10);
  Unidad('UHijaH', 'TFormH', 'TFormB', '', ', UBaseB');
  // un form sano, con un TLabel
  var PG := Guarda('UFormG', '.fmx', 'object FormG: TFormG'#13#10 + CABECERA + EDIT1.Replace('{malo}', '') +
    '  object Label1: TLabel'#13#10'    Position.X = 10.000000000000000000'#13#10'    Position.Y = ' +
        '60.000000000000000000'#13#10'    Text = ''Label1'''#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10);
  Unidad('UFormG', 'TFormG', 'TForm', '    Edit1: TEdit;'#13#10'    Label1: TLabel;'#13#10);
  // O3b: el ancestro roto y la hija, cada uno en SU carpeta de un proyecto (el .dpr los lista: FormsLejanos lo trae)
  var LEJ := Jaula + '\lej';
  Guarda('UBaseL', '.fmx', 'object FormBL: TFormBL'#13#10 + CABECERA + EDIT1.Replace('{malo}', MALO) + 'end'#13#10, LEJ +
    '\base');
  Unidad('UBaseL', 'TFormBL', 'TForm', '    Edit1: TEdit;'#13#10, '', LEJ + '\base');
  var PHL := Guarda('UHijaL', '.fmx', 'inherited FormHL: TFormHL'#13#10'  Caption = ''HL'''#13#10'  inherited Edit1: ' +
      'TEdit'#13#10'    Position.X = 20.000000000000000000'#13#10'  end'#13#10'end'#13#10, LEJ + '\hija');
  Unidad('UHijaL', 'TFormHL', 'TFormBL', '', ', UBaseL', LEJ + '\hija');
  Guarda('App', '.dpr', 'program App;'#13#10#13#10'uses'#13#10'  FMX.Forms,'#13#10'  UBaseL in ''base\UBaseL.pas'' ' +
      '{FormBL},'#13#10'  UHijaL in ''hija\UHijaL.pas'' {FormHL};'#13#10#13#10'begin'#13#10'end.'#13#10, LEJ);
  Arranca([], 240);
  var R := Setp(PF, 'Edit1', 'FontColor', 'claRed');
  var B := Bloque(PF, 'Edit1');
  Check('O1 frame roto: set del Edit1 del form escribe TextSettings.FontColor y NO su FontColor = claRed', not Fallo(R) and
    MatchStr('TextSettings.FontColor = claRed', B) and not MatchStr('FontColor = claRed', B),
    Dice([Copy(R, 1, 300), Junta(B)]));
  var Antes := Crudo(PH);
  R := Setp(PH, 'Edit1', 'FontColor', 'claRed');
  Check('O2 ancestro roto: set del Edit1 de la hija no se niega por el valor del ancestro (DSGN-149)', not Fallo(R) and
    not Es(R, SR_DESIGNER_SET_NO_CARGA_FMT) and (Crudo(PH) <> Antes), Copy(R, 1, 400));
  var Nota := TJson.De(R)['readerNote'];
  Check('O3 ...y la respuesta dice que Edit1.FontColor = claRed no se juzgo (readerNote DSGN-159)',
    Abre(Nota.Txt, SN_DESIGNER_SET_SIN_JUZGAR_FMT) and Nota.Trae('Edit1.FontColor = claRed'), Copy(R, 1, 400));
  Antes := Crudo(PHL);
  R := Setp(PHL, 'Edit1', 'FontColor', 'claRed');
  Nota := TJson.De(R)['readerNote'];
  Check('O3b ancestro roto en OTRA carpeta del proyecto: el set se escribe y dice que no se juzgo (DSGN-159)',
    not Fallo(R) and (Crudo(PHL) <> Antes) and Abre(Nota.Txt, SN_DESIGNER_SET_SIN_JUZGAR_FMT) and
    Nota.Trae('Edit1.FontColor = claRed'), Copy(R, 1, 500));
  Antes := Crudo(PG);
  R := Setp(PG, 'Edit1', 'FontColor', '-65536');
  Check('O4 guarda: el valor malo en el PROPIO form se sigue negando (DSGN-149) y el form queda igual',
    Abre(R, SR_DESIGNER_SET_NO_CARGA_FMT) and (Crudo(PG) = Antes), Copy(R, 1, 300));
  R := Setp(PG, 'Label1', 'Font.Size', '20');
  var J := TJson.De(R);
  Check('O5 Font.Size de un TLabel FMX (por codigo): storedIn con TextSettings.Font.Size, no notStored',
    J['storedIn'].Trae('TextSettings.Font.Size = 20') and not (J['notStored'].Algo) and
    Alguno(Bloque(PG, 'Label1'), function(const X: string): Boolean
begin
  Result := X.StartsWith('TextSettings.Font.Size = 20');
end), Copy(R, 1, 400));
  Nota := J['storedNote'];
  Check('O7 ...y su nota dice que la clase solo la LEE por codigo, no que la declare stored False (DSGN-167)',
    Abre(Nota.Txt, SN_DESIGNER_IDE_GUARDA_EN_OTRAS_FMT) and Nota.Trae(SF_DESIGNER_IDE_SOLO_SE_LEE) and
    not Nota.Trae(SF_DESIGNER_IDE_STORED_FALSE), Nota.Txt);
  R := Setp(PG, 'Edit1', 'FontColor', 'claBlue');
  J := TJson.De(R);
  Check('O6 FontColor de un TEdit FMX (por codigo): storedIn con TextSettings.FontColor, no notStored',
    J['storedIn'].Trae('TextSettings.FontColor = claBlue') and not (J['notStored'].Algo) and
    MatchStr('TextSettings.FontColor = claBlue', Bloque(PG, 'Edit1')) and
    not MatchStr('FontColor = claBlue', Bloque(PG, 'Edit1')), Copy(R, 1, 400));
end;

initialization
  Apunta('lector_otro_fichero_128', 'lo que dice el lector, del fichero que leia; lo definido por codigo, donde quedo ' +
      '(C9 de la 1.28)', TLectorOtroFichero128);

end.
