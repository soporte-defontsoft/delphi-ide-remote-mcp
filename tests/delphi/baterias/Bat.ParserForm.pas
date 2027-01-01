unit Bat.ParserForm;

{ EL PARSER DEL IDE juzga los forms y los estilos (8.10 y 9.B de la 1.18.0):
  lint y los escritores de delphi_designer y delphi_styles preguntaban a una
  gramatica propia y no al parser que carga el form (ObjectTextToBinary, el de
  DesignerAFlujo). Medido el 8-oct: un // en un .fmx pasaba delphi_edit, lint
  decia CLEAN y solo preview (el IDE) lo rechazaba: "Identifier expected on line
  2". Ahora lo dice el parser, con su linea:

    P1  lint de un .fmx con un // : DSGN-123 con la linea 2 y su texto
    P2  preview del mismo: DSGN-126 ANTES de lanzar el renderizador
    P3  set sobre ese form YA roto: DSGN-125 (ya no se leia), y no escribe
    P4  delphi_styles set con un bloque (zz) (la gramatica propia lo da por
        bueno: "un bloque cerrado"): DSGN-124 y el .style no cambia
    P5  los controles: el form arreglado se lee (lint sin DSGN-123, preview sin
        DSGN-126) y un set de un valor bueno en el estilo se escribe
    P6  un set sobre un form de texto en UTF-16: DSGN-122 y no escribe - el IDE
        no lo carga (A28 de la 1.23; lo escribia y decia que el IDE lo abria) -
    P7  (B3 de la 1.28) delphi_edit que mete un // en un .fmx que se leia NO lo
        escribe: DSGN-124, como el disenador. Desde la M-B del revisor 2 de la
        noche lo escribia y avisaba DSGN-123 despues (roja contra 578ccf2)
    P7b ...sobre un form YA roto se escribe y se avisa (DSGN-123): quien lo
        arregla a mano escribe pasos que aun no se leen; P7c el paso que lo
        arregla se escribe sin aviso
    P8  la tanda (edits) que deja un // en un form sano vuelve entera: DSGN-124
        y el form byte a byte; P8b juzgada por lo que QUEDA: un paso intermedio
        ilegible que el siguiente quita se escribe. Y lo que va debajo de un
        aviso *** (B-8) sigue en su resumen

  De tests\python\test_parser_form.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TParserForm = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TParserForm.Mide;
begin
  var FMX := Jaula + '\UComent.fmx';
  var Roto := 'object Form1: TForm1'#13#10'  // un comentario que el parser del IDE no lee'#13#10'  Caption = ' +
      '''Form1'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Button1: TButton'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    Text = ' +
      '''Button1'''#13#10'  end'#13#10'end'#13#10;
  EscribeCrudo(FMX, Roto);
  var Style := Jaula + '\Estilo.style';
  var Estilo := 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''mibtn'''#13#10'    Align = ' +
      'Client'#13#10'  end'#13#10'end'#13#10;
  EscribeCrudo(Style, Estilo);
  Arranca([], 300);
  var R := Llama('delphi_designer', ['command', 'lint', 'path', FMX], 200);
  Check('P1 lint de un .fmx con un //: DSGN-123 con la linea 2 y su texto', Es(R, SN_DSGN_PARSER_FMT) and
    R.Contains('Line 2: // un comentario'), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'preview', 'path', FMX], 200);
  // '(line 2: <la cita>' es NUESTRO: el 'on line 2' lo trae ya el mensaje de la RTL y no media la linea (revisor 2 de la
  // noche, B-11)
  Check('P2 preview del mismo: DSGN-126 antes de lanzar el renderizador, con su linea',
    Abre(R, SR_DSGN_PREVIEW_PARSER_FMT) and R.Contains('(line 2: // un comentario'), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'set', 'path', FMX, 'component', 'Button1', 'prop', 'Text', 'value', 'Otro'], 200);
  Check('P3 set sobre un form YA roto: DSGN-125 y el form no cambia', Abre(R, SR_DSGN_PARSER_YA_ROTO_FMT) and
    (Crudo(FMX) = Roto), Copy(R, 1, 400));
  R := Llama('delphi_styles', ['command', 'set', 'path', Style, 'style', 'mibtn', 'prop', 'Opacity', 'value', '{zz}'], 120);
  // (desde F11 del cierre de la 1.34 la forma de un valor la juzga EL parser en la puerta, EsValorDeUnaLinea: ya no hay
  // gramatica propia que lo de por bueno, y niega STYLE-019 nombrando al parser; DSGN-124 queda de segunda barrera)
  Check('P4 delphi_styles set de un bloque {zz} que el parser no lee: negado (STYLE-019, por el parser) y el .style no cambia',
    Abre(R, SR_STYLES_VALUE_GRAMMAR_FMT) and R.Contains('form parser') and (Crudo(Style) = Estilo), Copy(R, 1, 400));
  // P5: los controles
  EscribeCrudo(FMX, Roto.Replace('  // un comentario que el parser del IDE no lee'#13#10, ''));
  R := Llama('delphi_designer', ['command', 'lint', 'path', FMX], 200);
  // (revisor de baterias, 18-oct-2026) ausencias sobre respuestas que podian ser error: el lint CONTESTA (limpio), y el
  // preview pasa la puerta del parser y llega a la del renderizador - que este servidor no lleva: DSGN-060
  Check('P5 el form arreglado: lint limpio, sin DSGN-123', Abre(R, SN_DESIGNER_LINT_OK_FMT) and not Es(R, SN_DSGN_PARSER_FMT),
    Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'preview', 'path', FMX], 200);
  Check('P5 ...y preview pasa el parser (sin DSGN-126) hasta el renderizador, que aqui no esta (DSGN-060)',
    not Es(R, SR_DSGN_PREVIEW_PARSER_FMT) and Abre(R, SR_DESIGNER_SIN_RENDER_FMT), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'set', 'path', Style, 'style', 'mibtn', 'prop', 'Opacity', 'value', '0.5'], 120);
  Check('P5 ...y un set bueno en el estilo se escribe', not Fallo(R) and Crudo(Style).Contains('Opacity = 0.5'),
    Copy(R, 1, 300));
  // P6: un form de texto en UTF-16 (FF FE): set lo niega, como lint (A28 de la 1.23)
  var F16 := Jaula + '\UAncho.fmx';
  EscribeCrudo(F16, 'ÿþ' + AUtf16(Roto.Replace('  // un comentario que el parser del IDE no lee'#13#10, '')));
  R := Llama('delphi_designer', ['command', 'set', 'path', F16, 'component', 'Button1', 'prop', 'Text', 'value', 'Ancho'], 200);
  var B16 := Crudo(F16);
  Check('P6 set en un form UTF-16: DSGN-122 (el IDE no lo carga) y el form intacto',
    Abre(R, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and B16.StartsWith('ÿþ') and not DeUtf16(B16.Substring(2)).Contains('Ancho'),
    Copy(R, 1, 400));
  // P7: delphi_edit sobre el form arreglado de P5, metiendo un //: no se escribe
  var Antes7 := Crudo(FMX);
  R := Llama('delphi_edit', ['path', FMX, 'old', 'object Form1: TForm1', 'new',
    'object Form1: TForm1'#10'  // otro comentario'], 200);
  Check('P7 delphi_edit que mete un // en un .fmx sano: DSGN-124 y el form intacto (niega, como el disenador)',
    Abre(R, SR_DSGN_PARSER_NO_ESCRIBE_FMT) and (Crudo(FMX) = Antes7), Copy(R, 1, 500));
  // P7b/P7c: un form YA roto se sigue arreglando a mano, paso a paso
  var Roto7 := Jaula + '\URoto7.fmx';
  EscribeCrudo(Roto7, Roto);
  R := Llama('delphi_edit', ['path', Roto7, 'old', '    Text = ''Button1''', 'new', '    Text = ''Boton'''], 200);
  Check('P7b delphi_edit en un form YA roto: se escribe y avisa DSGN-123 (el arreglo a mano sigue abierto)', not Fallo(R) and
    Es(R, SN_DSGN_PARSER_FMT) and Crudo(Roto7).Contains('Text = ''Boton'''), Cola(R, 600));
  R := Llama('delphi_edit', ['path', Roto7, 'old', '  // un comentario que el parser del IDE no lee', 'delete', True], 200);
  Check('P7c ...y el paso que lo arregla se escribe, ya sin DSGN-123', not Fallo(R) and not Es(R, SN_DSGN_PARSER_FMT) and
    not Crudo(Roto7).Contains('//'), Cola(R, 600));
  // P8: lo mismo por la tanda, en otro form sano: vuelve entera
  var Tanda := Jaula + '\UTanda.fmx';
  EscribeCrudo(Tanda, Roto.Replace('  // un comentario que el parser del IDE no lee'#13#10, ''));
  var Antes8 := Crudo(Tanda);
  R := Llama('delphi_edit', ['path', Tanda, 'edits',
    EnJson(Lista([Obj(['old', 'Caption = ''Form1''', 'new', 'Caption = ''Form1'''#10'  // de la tanda'])]))], 200);
  Check('P8 la tanda que deja un // en un form sano: DSGN-124 y el form intacto, byte a byte',
    Abre(R, SR_DSGN_PARSER_NO_ESCRIBE_FMT) and (Crudo(Tanda) = Antes8), Copy(R, 1, 500));
  // (en su propio form: con el de P8, un P8 rojo le dejaba su // y P8b fallaba por el)
  var Tanda3 := Jaula + '\UTanda3.fmx';
  EscribeCrudo(Tanda3, Antes8);
  R := Llama('delphi_edit', ['path', Tanda3, 'edits',
    EnJson(Lista([Obj(['old', 'Caption = ''Form1''', 'new', 'Caption = ''Form1'''#10'  // de paso']),
    Obj(['old', '  // de paso', 'delete', True]), Obj(['old', '    Text = ''Button1''', 'new', '    Text = ''Tanda'''])]))],
    200);
  Check('P8b ...juzgada sobre lo que QUEDA: un paso intermedio ilegible que el siguiente quita, se escribe', not Fallo(R) and
    Crudo(Tanda3).Contains('Text = ''Tanda''') and not Crudo(Tanda3).Contains('//'), Cola(R, 600));
  // ...y lo que va DEBAJO de un aviso *** (revisor 3, B-2: DSGN-123 ya llevaba ***, y el filtro viejo de solo las lineas ***
  // tambien lo pasaba): la lista de EDIT-076, cuya linea no lleva marca
  var Tanda2 := Jaula + '\UTanda2.fmx';
  EscribeCrudo(Tanda2, Roto.Replace('  // un comentario que el parser del IDE no lee'#13#10, ''));
  R := Llama('delphi_edit', ['path', Tanda2, 'edits',
    EnJson(Lista([Obj(['old', '    Text = ''Button1''', 'new', '    Text = ''Button1'''#10'    Inventada = 1'])]))], 200);
  Check('P8 ...y lo que va debajo de un aviso *** (la propiedad que nombra EDIT-076), no solo su cabecera', not Fallo(R) and
    Es(R, SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT) and R.Contains('"Inventada" does not exist'), Cola(R, 800));
end;

initialization
  Apunta('parser_form', 'parser del IDE', TParserForm);

end.
