unit Bat.DesignerCarga1182;

{ H2 de Hermes (1.18.2, punto 9): designer set sobre una propiedad que la
  clase guarda POR CODIGO (DefineProperties: sin hoja de tipo en la tabla) la
  escribia sin juzgar su valor, contestaba "ok" y dejaba un form que el cargador
  del designer no leia. Medido en produccion el 14-oct: FontColor = -65536 en un
  TEdit FMX -> ok; preview -> DSGN-061 EReadError "Error reading
  Edit1.FontColor: Invalid property value". El juez es el cargador (norma 6):
  set le pregunta (ComoLoEscribeElIde) cuando la tabla no juzgo el valor, y
  niega (DSGN-149) si lo que no carga es ESA propiedad de ESE componente - lo
  dicen las partes del error, que da el ayudante partido con el formato que lo
  compuso: el lector habla el idioma de Windows (rtl370.de/.fr/.ja junto a
  rtl370.bpl) y el servidor lo partia con el ingles; medido el 18-oct-2026, en
  aleman no nombraba nada y el valor se escribia sin juzgar y sin decirlo.
  Si falla otra cosa, se le pregunta por el form como estaba: si ese carga, lo
  rompe el cambio (DSGN-158); si tampoco, o no se le pudo preguntar, el valor
  se escribe sin juzgar y la respuesta lo dice (readerNote, DSGN-159).
  DSGN-158 no se provoca aqui: con los componentes de serie, el error de una
  propiedad guardada por codigo siempre es del lector y la nombra (haria falta
  un componente que falle en su Loaded por ese valor).

    C1 set Edit1.FontColor = -65536: DSGN-149 y el form intacto (ROJO en
       produccion: ok y el form no carga)
    C2 set Edit1.HorzTextAlign = taRightJustify (el nombre VCL): DSGN-149
       (ROJO en produccion)
    C3 lo mismo por props (FontColor=-65536;TabOrder=1): DSGN-149, nada
       escrito (ROJO en produccion)
    C4 el control: FontColor = claRed se escribe y el form carga (preview)
    C5 un form que YA no cargaba por OTRO componente (Edit2 con el valor malo):
       set de Edit1.FontColor = claRed no se niega por eso (guarda)
    C6 ...y la respuesta dice que Edit1.FontColor no se juzgo (readerNote
       DSGN-159; ROJO en produccion: nada)
    C7 con el lector en ALEMAN, a mano (el idioma de un exe no se elige dentro del
       contenedor; el servidor lee sus partes en una unitaria): FontColor = -65536
       lo dice en aleman y partido, propiedad y motivo
    C8 el control en aleman: FontColor = claRed no dice nada
    C9 el lector no se pudo preguntar (un literal del form nombra un fichero del
       sistema, lo que el contenedor leeria): el valor se escribe y readerNote lo
       dice (ROJO en produccion: nada)

  De tests\python\test_designer_carga_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  FMX = 'object FormC: TFormC'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''C'''#13#10'  ClientHeight = ' +
      '480'#13#10'  ClientWidth = 640'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  ' +
      'FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'{otro}  object Edit1: TEdit'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    TabOrder = 0'#13#10' ' +
      ' end'#13#10'end'#13#10;
  EDIT2_MALO = '  object Edit2: TEdit'#13#10'    FontColor = -65536'#13#10'    Position.X = ' +
      '10.000000000000000000'#13#10'    Position.Y = 40.000000000000000000'#13#10'    TabOrder = 1'#13#10'  end'#13#10;
  EDIT2_LITERAL = '  object Edit2: TEdit'#13#10'    Text = ''{ruta}'''#13#10'    Position.X = ' +
      '10.000000000000000000'#13#10'    Position.Y = 40.000000000000000000'#13#10'    TabOrder = 1'#13#10'  end'#13#10;
  PAS = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Types, System.UITypes, ' +
      'System.Classes, System.Variants,'#13#10'  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, ' +
      'FMX.Edit;'#13#10#13#10'type'#13#10'  TFormC = class(TForm)'#13#10'{campos}  end;'#13#10#13#10'var'#13#10'  ' +
      'FormC: TFormC;'#13#10#13#10'implementation'#13#10#13#10'{$R *.fmx}'#13#10#13#10'end.'#13#10;

type
  TDesignerCarga1182 = class(TPrueba)
  strict private
    Dijo: string;
    function DijoElLector(const R: string): string;
    function Motivo(const D: string): string;
    function Form(const Nombre: string; ConEdit2: Boolean = False; Edit2: string = ''): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerCarga1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Lo que dijo el lector en un DSGN-149 (el (%s) de su formato); '' si no lo lleva. }
function TDesignerCarga1182.DijoElLector(const R: string): string;
begin
  var M := TRegEx.Match(IfThen(R <> '', R, ''), Dijo);
  if M.Success then
    Result := M.Groups[1].Value.Trim
  else
    Result := '';
end;

{ El motivo que da el ayudante de Edit1.FontColor (sus partes), en el idioma de su RTL. }
function TDesignerCarga1182.Motivo(const D: string): string;
begin
  Result := LoQueDijoElLector(D, 'Edit1', 'FontColor')[0];
end;

function TDesignerCarga1182.Form(const Nombre: string; ConEdit2: Boolean = False; Edit2: string = ''): string;
begin
  Edit2 := IfThen(ConEdit2, EDIT2_MALO, Edit2);
  var ElTexto := FMX.Replace('{otro}', Edit2);
  var Campos := IfThen((Edit2 <> ''), '    Edit2: TEdit;'#13#10'    Edit1: TEdit;'#13#10, '    Edit1: TEdit;'#13#10);
  var P := Jaula + '\' + Nombre + '.fmx';
  EscribeCrudo(P, 'ï»¿' + AUtf8(ElTexto));
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', AUtf8(PAS.Replace('{u}', Nombre).Replace('{campos}', Campos)));
  Result := P;
end;

procedure TDesignerCarga1182.Mide;
var
  D: string;
begin
  // un Text que nombra un fichero del sistema, lo que el contenedor leeria: el servidor no le da el form al lector
  // (LiteralesDeRenderDenegados)
  // DSGN-149 lleva entre parentesis lo que dijo el lector, en el idioma de su RTL: se mira que lo lleve por el formato del
  // catalogo, no por su texto en ingles (Invalid property value) (su hueco 4, entre los trozos 3 y 4 del formato, hasta el
  // punto de la frase)
  Dijo := TRegEx.Escape(TrozoDeFormato(SR_DESIGNER_SET_NO_CARGA_FMT, 3)) + '([^)]+)' +
    TRegEx.Escape(TrozoDeFormato(SR_DESIGNER_SET_NO_CARGA_FMT, 4).Split(['.'])[0]);
  Arranca([], 240);
  var P := Form('UC1');
  var Antes := Crudo(P);
  var R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'Edit1', 'prop', 'FontColor', 'value',
    '-65536'], 240);
  Check('C1 set FontColor=-65536 (por codigo): DSGN-149 con lo que dijo el lector, y el form intacto',
    Abre(R, SR_DESIGNER_SET_NO_CARGA_FMT) and R.Contains('Edit1.FontColor = -65536') and (DijoElLector(R) <> '') and
    (Crudo(P) = Antes), Copy(R, 1, 300));
  P := Form('UC2');
  Antes := Crudo(P);
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'Edit1', 'prop', 'HorzTextAlign', 'value',
    'taRightJustify'], 240);
  Check('C2 set HorzTextAlign=taRightJustify (el nombre VCL): DSGN-149 y el form intacto',
    Abre(R, SR_DESIGNER_SET_NO_CARGA_FMT) and (Crudo(P) = Antes), Copy(R, 1, 300));
  P := Form('UC3');
  Antes := Crudo(P);
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'Edit1', 'props', 'FontColor=-65536;TabOrder=1'],
    240);
  Check('C3 lo mismo por props: DSGN-149 y nada escrito (todo o nada)', Es(R, SR_DESIGNER_SET_NO_CARGA_FMT) and
    Rechazado(R) and (Crudo(P) = Antes), Copy(R, 1, 300));
  P := Form('UC4');
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'Edit1', 'prop', 'FontColor', 'value', 'claRed'],
    240);
  var Pv := Llama('delphi_designer', ['path', P, 'command', 'preview', 'maxwidth', 200], 240);
  // not fallo: DSGN-061 es INTERNAL y "not rechazado" lo dejaba pasar (revisor de baterias, 18-oct-2026)
  Check('C4 el control: FontColor=claRed se escribe y el form carga (preview sin DSGN-061)', not Fallo(R) and
    Crudo(P).Contains('FontColor = claRed') and not Fallo(Pv), Dice([Copy(R, 1, 200), Copy(Pv, 1, 200)]));
  P := Form('UC5', True);
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'Edit1', 'prop', 'FontColor', 'value', 'claRed'],
    240);
  Check('C5 un form que ya no cargaba por OTRO componente (Edit2): el set de Edit1 no se niega por eso', not Fallo(R) and
    Crudo(P).Contains('FontColor = claRed'), Copy(R, 1, 300));
  var Nota := IfThen(TJson.De(R)['readerNote'].Algo, TJson.De(R)['readerNote'].Txt, '');
  Check('C6 ...y la respuesta dice que Edit1.FontColor = claRed se escribio sin juzgar, por Edit2 (readerNote)',
    Abre(Nota, SN_DESIGNER_SET_SIN_JUZGAR_FMT) and Nota.Contains('Edit1.FontColor = claRed') and
    Nota.Contains('Edit2.FontColor'), Copy(R, 1, 400));
  // el lector en aleman, a mano: el ayudante que lanza ESTE servidor (copia_exe lo puso a su lado)
  var Render := ExtractFileDir(Exe) + '\DelphiFormRenderFmx.exe';
  P := Form('UC7');
  var T := StringReplace(Crudo(P), '    Position.X', '    FontColor = -65536'#13#10'    Position.X', []);
  EscribeCrudo(P, T);
  // en aleman = el motivo NO es el de la base (el RTL sin recursos de idioma: 'EN' no tiene rtlNNN.en); sin el rtlNNN.de del
  // IDE junto a su rtlNNN.bpl no hay aleman que medir
  if RtlTieneIdioma('DE') then
  begin
    D := JuezEnIdioma(Render, P, 'DE');
    var LaBase := Motivo(JuezEnIdioma(Render, P, 'EN'));
    Check('C7 con el lector en aleman: FontColor=-65536 lo dice en aleman y partido, propiedad y motivo',
      (Motivo(D) <> '') and (LaBase <> '') and (Motivo(D) <> LaBase), Dice([LaBase, Copy(D, 1, 600)]));
  end
  else
    Writeln('SKIP C7: el RTL del IDE no trae el aleman (rtlNNN.de junto a rtlNNN.bpl)');
  P := Form('UC8');
  T := StringReplace(Crudo(P), '    Position.X', '    FontColor = claRed'#13#10'    Position.X', []);
  EscribeCrudo(P, T);
  D := JuezEnIdioma(Render, P, 'DE');
  Check('C8 el control en aleman: FontColor=claRed no dice nada', not D.Contains('FontColor|') and D.Contains('WRITTEN='),
    Copy(D, 1, 600));
  P := Form('UC9', False, EDIT2_LITERAL.Replace('{ruta}', GetEnvironmentVariable('WINDIR') + '\win.ini'));
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'Edit1', 'prop', 'FontColor', 'value', 'claRed'],
    240);
  Nota := IfThen(TJson.De(R)['readerNote'].Algo, TJson.De(R)['readerNote'].Txt, '');
  Check('C9 el lector no se pudo preguntar (un literal fuera de la jaula): se escribe y readerNote lo dice', not Fallo(R) and
    Crudo(P).Contains('FontColor = claRed') and Abre(Nota, SN_DESIGNER_SET_SIN_JUZGAR_FMT), Copy(R, 1, 400));
end;

initialization
  Apunta('designer_carga_1182', 'designer set: el cargador juzga lo que la tabla no 1182 (H2)', TDesignerCarga1182);

end.
