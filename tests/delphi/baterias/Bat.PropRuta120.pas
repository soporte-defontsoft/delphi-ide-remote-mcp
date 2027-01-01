unit Bat.PropRuta120;

{ delphi_designer prop con una ruta con punto, y el enlace a la clase (1.20).

  Medido en las rondas del 27B de Hermes (16-oct, encargo dirigido de la 1.20,
  lo de Hermes aparte): tras DSGN-087 por Alignment en un TLabel FMX, el modelo
  adivino bien TextSettings.HorzAlign y, ANTES de escribirlo, lo pregunto con
  prop -> "TextSettings.HorzAlign is not a published property of TLabel", que
  set escribe sin rechistar. prop buscaba la propiedad solo en el primer nivel
  de la clase, y no con EL juez de set (JuzgaPropiedad), que baja por la
  propiedad objeto y por la descendiente que guarda la instancia
  (TLabelTextSettings). Lo mismo en VCL con Font.Size. El agente que preguntaba
  antes de escribir salia peor parado que el que no (Flash: 1 llamada; el 27B:
  7 y una pausa de su puente).

  Y lo que pidio David, como el enlace de la ayuda de Delphi: una propiedad que
  es un objeto dice que su clase se pregunta con info, y la lista cortada de
  "it publishes: ..." enlaza con la entera. Sin equivalencias entre marcos.

    P1  prop TLabel fmx TextSettings.HorzAlign: TTextAlign con sus valores
        (ROJO en produccion: DSGN-016)
    P2  prop TLabel vcl Font.Size: la hoja, no DSGN-016
    P3  prop TLabel fmx TextSettings: un objeto, DSGN-155 con el enlace a info
        de TTextSettings y "set writes them dotted"
    P4  prop TLabel fmx Alignment: DSGN-016 con las palabras del juez, la pista
        del TLabel de la VCL y el enlace a la lista entera
    P5  prop TLabel fmx TextSettings.Foo120: lo que no publica nadie de la familia
    P6  control: prop TButton vcl Caption sigue igual (una hoja de primer nivel)
    P7  control: prop TLabel fmx FontColor (guardado por codigo, el juez calla):
        el DSGN-016 de antes
    P8  set Alignment en un form FMX: el enlace a la lista entera tambien ahi
    P9  el enlace lleva a algo: info TLabel fmx trae TextSettings kind=class, y
        su nota explica el enlace
    P10 lo que prop dice que existe, set lo escribe: TextSettings.HorzAlign
    P11 prop TButton vcl PopupMenu: una REFERENCIA a un componente, sin DSGN-155
        (0c0dfcd le decia "set writes them dotted": EsObjetoPropio, la regla de set)
    P12 info TLabel fmx filter=Horz: TextSettings.HorzAlign un nivel por dentro
        (decia "no such member": en el 27B acabo en HorzTextAlign, la vieja)
    P13 info TButton vcl filter=AutoPopup: una referencia no se abre (DSGN-048)
    P14 info TLabel vcl filter=Size: Font.Size, tambien en VCL
    P15 control: info TLabel fmx sin filtro, solo el primer nivel
    P16 info TTextSettings fmx filter=color: la clase no publica nada y su familia
        si, y el filtro lo encuentra (decia "no such member" junto a un
        descendantsPublish con FontColor; DSGN-155 manda ahi: Flash, 16-oct)

  De tests\python\test_prop_ruta_120.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  FMX = 'object FormF: TFormF'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''F'''#13#10'  ClientHeight = ' +
      '480'#13#10'  ClientWidth = 640'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  ' +
      'FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'  object Label1: TLabel'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    Text = ' +
      '''Label1'''#13#10'  end'#13#10'end'#13#10;
  PAS_FMX = 'unit UF;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Types, System.UITypes, ' +
      'System.Classes, System.Variants,'#13#10'  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, ' +
      'FMX.StdCtrls, FMX.Controls.Presentation;'#13#10#13#10'type'#13#10'  TFormF = class(TForm)'#13#10'    Label1: ' +
      'TLabel;'#13#10'  end;'#13#10#13#10'var'#13#10'  FormF: TFormF;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.fmx}'#13#10#13#10'end.'#13#10;

type
  TPropRuta120 = class(TPrueba)
  strict private
    function Plano(const R: string): string;
    function Prop(const Clase: string; const Fw: string; const P: string): string;
    function Info(const Clase: string; const Fw: string; const Filtro: string = ''): string;
  public
    procedure Mide; override;
  end;

{ La respuesta con las comillas como las escribe el servidor (en una respuesta JSON van escapadas). }
function TPropRuta120.Plano(const R: string): string;
begin
  Result := R.Replace('\"', '"');
end;

function TPropRuta120.Prop(const Clase: string; const Fw: string; const P: string): string;
begin
  Result := Plano(Llama('delphi_designer', ['command', 'prop', 'classname', Clase, 'framework', Fw, 'prop', P]));
end;

function TPropRuta120.Info(const Clase: string; const Fw: string; const Filtro: string = ''): string;
begin
  var A := Obj(['command', 'info', 'classname', Clase, 'framework', Fw]);
  if Filtro <> '' then
    Anade(A, ['filter', Filtro]);
  Result := Plano(Llama('delphi_designer', A));
end;

procedure TPropRuta120.Mide;
var
  R: string;
begin
  // lo que dice el servidor, por sus formatos del catalogo (texto NUESTRO: Lsp.Texts), no copiado en ingles
  var EnlaceTlabelFMX := Format(SF_DSGN_LISTA_ENTERA_FMT, ['TLabel', 'fmx']);
  // lo que toma un entero con constantes con nombre: uno de sus tres textos (LoQueToma)
  var TomaConstantes: TArray<string> := [PatronDeFormato(SF_DESIGNER_TOMA_CONSTANTE, '.*'), PatronDeFormato(SF_DESIGNER_TOMA_CONSTANTES_FMT, '.*'),
    PatronDeFormato(SF_DESIGNER_TOMA_ABIERTA_FMT, '.*')];
  Arranca([], 240);
  // la pista pregunta a la tabla del OTRO marco sin esperar: tienen que estar
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('P0 la tabla %s esta lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  var Pf := Jaula + '\UF.fmx';
  EscribeCrudo(Pf, 'ï»¿' + AUtf8(FMX));
  EscribeCrudo(Jaula + '\UF.pas', AUtf8(PAS_FMX));
  R := Prop('TLabel', 'fmx', 'TextSettings.HorzAlign');
  Check('P1 prop TLabel fmx TextSettings.HorzAlign: TTextAlign con Trailing', not Fallo(R) and
    R.Contains('"type":"TTextAlign"') and R.Contains('Trailing') and R.Contains('"property":"TextSettings.HorzAlign"'),
    Copy(R, 1, 500));
  R := Prop('TLabel', 'vcl', 'Font.Size');
  Check('P2 prop TLabel vcl Font.Size: la hoja, no DSGN-016', not Fallo(R) and not Es(R, SR_DESIGNER_PROP_FMT) and
    R.Contains('"property":"Font.Size"'), Copy(R, 1, 500));
  R := Prop('TLabel', 'fmx', 'TextSettings');
  // (DSGN-155 entero, por su formato: clase, clase, marco y la ruta con punto)
  Check('P3 prop TLabel fmx TextSettings: un objeto, con el enlace a info de su clase', not Fallo(R) and
    R.Contains('"kind":"class"') and Es(R, SN_DESIGNER_PROP_CLASE_FMT) and
    R.Contains(TrozoDeFormato(SN_DESIGNER_PROP_CLASE_FMT, 0, ['TTextSettings', 'TTextSettings', 'fmx', 'TextSettings'])),
    Copy(R, 1, 600));
  R := Prop('TLabel', 'fmx', 'Alignment');
  Check('P4 prop TLabel fmx Alignment: el juez, la pista de la VCL y el enlace a la lista entera',
    Es(R, SR_DESIGNER_PROP_FMT) and R.Contains(TrozoDeFormato(SR_DESIGNER_PROP_FMT, 0, ['Alignment', 'TLabel'])) and
    R.Contains(TrozoDeFormato(SF_DSGN_NO_EXISTE_SEGUN_FRAMEWORK_FMT, 0, ['Alignment', 'TLabel'])) and
    R.Contains(TrozoDeFormato(SF_DSGN_EN_EL_OTRO_MARCO_FMT, 0, ['Alignment', 'VCL', 'TLabel'])) and
    R.Contains(EnlaceTlabelFMX), Copy(R, 1, 900));
  // ' nor in any class that descends from it, ...', de su formato (SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT)
  var Familia := TrozoDeFormato(SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT, 2);
  R := Prop('TLabel', 'fmx', 'TextSettings.Foo120');
  Check('P5 prop TLabel fmx TextSettings.Foo120: no lo publica nadie de la familia', Es(R, SR_DESIGNER_PROP_FMT) and
    R.Contains(Familia), Copy(R, 1, 700));
  R := Prop('TButton', 'vcl', 'Caption');
  Check('P6 control: prop TButton vcl Caption, una hoja de primer nivel, igual que antes', not Fallo(R) and
    R.Contains('"property":"Caption"') and R.Contains('"type":"TCaption"'), Copy(R, 1, 500));
  R := Prop('TLabel', 'fmx', 'FontColor');
  Check('P7 control: FontColor del TLabel FMX (guardado por codigo): el DSGN-016 de antes', Es(R, SR_DESIGNER_PROP_FMT) and
    R.Contains(TrozoDeFormato(SR_DESIGNER_PROP_FMT, 0, ['FontColor', 'TLabel'])), Copy(R, 1, 500));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Label1', 'prop', 'Alignment', 'value',
    'taRightJustify']));
  Check('P8 set Alignment en un form FMX: el enlace a la lista entera tambien en set', Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    R.Contains(EnlaceTlabelFMX), Copy(R, 1, 900));
  var Ri := Llama('delphi_designer', ['command', 'info', 'classname', 'TLabel', 'framework', 'fmx']);
  R := Plano(Ri);
  // (la nota es DSGN-018 entera, del catalogo: la que explica los objetos de clase, no su ingles)
  Check('P9 el enlace lleva a algo: info TLabel fmx trae TextSettings como clase, y la nota lo explica',
    R.Contains('{"name":"TextSettings","kind":"class","type":"TTextSettings"}') and
    TJson.De(Ri)['note'].Trae(SN_DESIGNER_INFO_NOTE), Cola(R, 700));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Label1', 'prop', 'TextSettings.HorzAlign',
    'value', 'Trailing']));
  Check('P10 lo que prop dice que existe, set lo escribe', not Fallo(R) and
    TalCual(Pf).Contains('TextSettings.HorzAlign = Trailing'), Copy(R, 1, 500));
  R := Prop('TButton', 'vcl', 'PopupMenu');
  Check('P11 prop TButton vcl PopupMenu: una referencia, sin el enlace de los objetos (DSGN-155)', not Fallo(R) and
    R.Contains('"kind":"class"') and not Es(R, SN_DESIGNER_PROP_CLASE_FMT) and not R.Contains('dotted'), Copy(R, 1, 500));
  R := Info('TLabel', 'fmx', 'Horz');
  Check('P12 info TLabel fmx filter=Horz: TextSettings.HorzAlign por dentro, sin DSGN-048',
    R.Contains('{"name":"TextSettings.HorzAlign","kind":"enum","type":"TTextAlign"}') and
    not Es(R, SN_DESIGNER_INFO_FILTRO_VACIO_FMT), Copy(R, 1, 700));
  R := Info('TButton', 'vcl', 'AutoPopup');
  Check('P13 info TButton vcl filter=AutoPopup: PopupMenu es una referencia y no se abre',
    not R.Contains('PopupMenu.AutoPopup') and Es(R, SN_DESIGNER_INFO_FILTRO_VACIO_FMT), Copy(R, 1, 700));
  R := Info('TLabel', 'vcl', 'Size');
  Check('P14 info TLabel vcl filter=Size: Font.Size, tambien en VCL', R.Contains('"name":"Font.Size"'), Copy(R, 1, 700));
  R := Info('TLabel', 'fmx');
  Check('P15 control: info sin filtro, solo el primer nivel (nada con punto)', R.Contains('"name":"TextSettings"') and
    not R.Contains('"name":"TextSettings.'), Copy(R, 1, 300));
  R := Info('TTextSettings', 'fmx', 'color');
  Check('P16 info TTextSettings fmx filter=color: FontColor de su familia, sin DSGN-048', R.Contains('"name":"FontColor"') and
    not Es(R, SN_DESIGNER_INFO_FILTRO_VACIO_FMT) and R.Contains('descendantsPublish'), Copy(R, 1, 700));
  // 1.20.1: prop de un entero con constantes dice lo que toma, con EL texto que da set al negar (LoQueToma). Decia solo el
  // tipo y Flash tuvo que provocar DSGN-093 para saber cla*/cl*/xNN
  var R17 := Prop('TLabel', 'fmx', 'TextSettings.FontColor');
  R := R17;
  Check('P17 prop TLabel fmx TextSettings.FontColor (TAlphaColor): takes con sus nombres y la forma x+hexadecimal',
    not Fallo(R) and R.Contains('"takes":') and R.Contains('claAliceblue') and R.Contains('xFF00FF00'), Copy(R, 1, 900));
  R := Prop('TLabel', 'vcl', 'Font.Color');
  Check('P18 prop TLabel vcl Font.Color (TColor): takes con sus constantes con nombre', not Fallo(R) and
    Alguno(TomaConstantes, function(const Suyo: string): Boolean
      begin
        Result := TRegEx.IsMatch(TJson.De(R)['takes'].Txt, '\A(?:' + Suyo + ')\z', [roSingleLine]);
      end), Copy(R, 1, 900));
  var T := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Label1', 'prop',
    'TextSettings.FontColor', 'value', 'Rojo']));
  var Toma := TJson.De(R17)['takes'];
  Check('P19 ...y es EL mismo texto que da set al negar un valor (Rojo en el TAlphaColor de un form FMX)',
    Es(T, SR_DESIGNER_SET_TIPO_FMT) and (Toma.Txt <> '') and T.Contains(Toma.Txt),
    Dice([Copy(Toma.Txt, 1, 200), Copy(T, 1, 600)]));
  R := Prop('TLabel', 'fmx', 'TextSettings.HorzAlign');
  // contesta, y es el enumerado (sin takes); "no lleva takes" sobre un error pasaba (revisor de baterias, 18-oct-2026)
  Check('P20 control: un enumerado no lleva takes (sus members ya lo dicen)', not Fallo(R) and R.Contains('TTextAlign') and
    not R.Contains('"takes"'), Copy(R, 1, 400));
end;

initialization
  Apunta('prop_ruta_120', 'prop con una ruta con punto, el enlace a la clase y el filtro por dentro 120 (DSGN-016, ' +
      'DSGN-155, DSGN-048)', TPropRuta120);

end.
