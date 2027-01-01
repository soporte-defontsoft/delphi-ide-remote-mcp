unit Bat.ToBinary1182;

{ delphi_designer to-binary lee el form como lo leen el IDE y dcc (1.18.2,
  punto 4, M2). Tenia su camino propio: el texto ya decodificado, recodificado a
  ANSI. Negaba (DSGN-045) un UTF-8 o UTF-16 con BOM que lint daba por limpio y
  que dcc compila entero. Ahora le da los BYTES de disco al parser por el
  alimentador de lint (DesignerAFlujo, tal cual) y el binario es el que compila dcc de
  ese fichero. Rojo contra produccion (cfea828): B1, B4 y B6; B2, B3 y B5 ya
  pasaban (el llamador decodificaba un form sin BOM en ANSI, como dcc): son
  GUARDAS de que el camino nuevo no cambia lo que estaba bien.

  Medido contra dcc el 13-oct (un exe compilado de estos mismos forms): con BOM,
  'ok ✔ Ж' entra como vaUTF8String entero; sin BOM, 'Configuración' entra
  con la ó partida en dos letras (C3 B3 leidos en la ANSI 1252).

    B1 UTF-8 con BOM con caracteres fuera de la ANSI: lint limpio Y to-binary
       convierte; el Caption del binario es el de dcc (vaUTF8String 'ok ✔ Ж')
    B2 UTF-8 SIN BOM con una o con tilde: el Caption es el de dcc (C3 83 C2 B3,
       solo en una maquina 1252)
    B3 ANSI con la o con tilde en crudo (F3): 'Configuración' entero
    B4 UTF-16 LE con BOM: desde A28 de la 1.23 el IDE no lo carga, y lint y
       to-binary lo niegan los dos (DSGN-122, el form intacto); convertia
    B5 un NOMBRE con letra fuera de ASCII en un form ANSI: el parser no lo lee y
       la negativa dice cual y en que linea (DSGN, el mensaje claro de antes)
    B6 la regla de M2 en todos: lint limpio <=> to-binary convierte

  Y lo del revisor propio del punto 4 (13-oct):
    B7 UTF-32 LE / B8 UTF-32 BE: lo mismo que B4 (convertian, por UTF-16)
    B9 UTF-16 con medio caracter: DSGN-122 tambien y el form intacto (R7: salia
       U+FFFD sin decir nada; el suelto lo niega ahora to-text, DSGN-147, que es
       quien lo convierte: test_form_ancho_1230 T3)
    B10 UTF-8 con BOM, nombre no ASCII en la linea 2 y una cadena sin cerrar en
       la 3: el error del parser, no DSGN-120 (R2: con BOM el parser lee el nombre)
    B11 ANSI, cadena sin cerrar en la 2 y nombre no ASCII en la 4: el error del
       parser, no DSGN-120 (R2: el nombre no esta en la linea que nombra)

  De tests\python\test_to_binary_1182.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  CABEZA = 'object FormA: TFormA'#13#10'  Left = 0'#13#10'  Top = 0'#13#10;
  PIE = '  ClientHeight = 100'#13#10'  ClientWidth = 200'#13#10'end'#13#10;

type
  TToBinary1182 = class(TPrueba)
  strict private
    Desacuerdos: TArray<string>;
    function Form(const Nombre: string; const CuerpoBytes: string): string;
    procedure CaptionDelBinario(out ASale1: Integer; out ASale2: string; const P: string);
    procedure Prueba(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Contenido: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TToBinary1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TToBinary1182.Form(const Nombre: string; const CuerpoBytes: string): string;
begin
  var P := Jaula + '\' + Nombre;
  EscribeCrudo(P, CuerpoBytes);
  Result := P;
end;

{ (tipo, bytes) del Caption del primer objeto del .dfm binario. }
procedure TToBinary1182.CaptionDelBinario(out ASale1: Integer; out ASale2: string; const P: string);
begin
  ASale1 := 0;
  ASale2 := '';
  var B := Crudo(P);
  var J := Pos(#7'Caption', B);
  if J = 0 then
    Exit;
  Inc(J, 8); // el tipo del valor
  ASale1 := Ord(B[J]);
  // vaString: un byte de largo
  if ASale1 = 6 then
    ASale2 := Copy(B, J + 2, Ord(B[J + 1]));
  // vaWString / vaUTF8String: cuatro bytes de largo
  if (ASale1 = 18) or (ASale1 = 20) then
  begin
    var N := Ord(B[J + 1]) or Ord(B[J + 2]) shl 8 or Ord(B[J + 3]) shl 16 or Ord(B[J + 4]) shl 24;
    ASale2 := Copy(B, J + 5, N * (if ASale1 = 18 then 2 else 1));
  end;
end;

procedure TToBinary1182.Prueba(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Contenido: string);
begin
  var P := Form(Nombre, Contenido);
  var Rl := Llama('delphi_designer', ['path', P, 'command', 'lint']);
  var Rb := Llama('delphi_designer', ['path', P, 'command', 'to-binary']);
  if (not Fallo(Rl) and Es(Rl, SN_DESIGNER_LINT_OK_FMT)) <> not Fallo(Rb) then
    Desacuerdos := Desacuerdos + [Nombre];
  ASale1 := P;
  ASale2 := Rl;
  ASale3 := Rb;
end;

procedure TToBinary1182.Mide;
begin
  // el conversor es el ayudante de 32 bits (V71)
  var ACP := Integer(GetACP);
  Arranca;
  // B1 UTF-8 con BOM, fuera de la ANSI
  var Txt := CABEZA + '  Caption = ''ok ✔ Ж'''#13#10 + PIE;
  var P: string;
  var Rl: string;
  var Rb: string;
  Prueba(P, Rl, Rb, 'B1.dfm', 'ï»¿' + AUtf8(Txt));
  var T: Integer;
  var C: string;
  CaptionDelBinario(T, C, P);
  Check('B1 UTF-8 con BOM fuera de la ANSI: lint limpio y to-binary convierte, Caption = el de dcc',
    Es(Rl, SN_DESIGNER_LINT_OK_FMT) and not Fallo(Rb) and (T = 20) and (C = AUtf8('ok ✔ Ж')),
    Dice([Copy(Rl, 1, 120), Copy(Rb, 1, 200), T, C]));
  // B2 UTF-8 SIN BOM: como dcc, en la ANSI de la maquina
  Txt := CABEZA + '  Caption = ''Configuración'''#13#10 + PIE;
  Prueba(P, Rl, Rb, 'B2.dfm', AUtf8(Txt));
  CaptionDelBinario(T, C, P);
  if ACP = 1252 then
    Check('B2 UTF-8 SIN BOM: el Caption es el de dcc (C3 B3 leidos en 1252: C3 83 C2 B3)', not Fallo(Rb) and
      (C = AUtf8('ConfiguraciÃ³n')), Dice([Copy(Rb, 1, 200), T, C]))
  else
    Writeln(Format('NOTA B2: la ANSI de esta maquina es %d, no 1252: el Caption de dcc es otro y no se mide', [ACP]));
  // B3 ANSI con la o con tilde en crudo
  Txt := CABEZA + '  Caption = ''Configuración'''#13#10 + PIE;
  Prueba(P, Rl, Rb, 'B3.dfm', (if (ACP = 1252) then AAnsi(Txt) else Txt.Replace('ó', '''#243''')));
  CaptionDelBinario(T, C, P);
  Check('B3 ANSI con la o con tilde: el Caption sale entero', not Fallo(Rb) and (C = AUtf8('Configuración')),
    Dice([Copy(Rb, 1, 200), T, C]));
  // B4 UTF-16 LE con BOM
  Txt := CABEZA + '  Caption = ''ok ✔ Ж'''#13#10 + PIE;
  var Antes := 'ÿþ' + AUtf16(Txt);
  Prueba(P, Rl, Rb, 'B4.dfm', Antes);
  Check('B4 UTF-16 con BOM: lint y to-binary lo niegan (DSGN-122, el IDE no lo carga) y el form intacto',
    Abre(Rl, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and Abre(Rb, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and (Crudo(P) = Antes),
    Dice([Copy(Rl, 1, 120), Copy(Rb, 1, 200)]));
  // B5 un NOMBRE fuera de ASCII en un form ANSI: el mensaje claro
  if ACP = 1252 then
  begin
    Txt := 'object FormA: TFormA'#13#10'  object Botón1: TButton'#13#10'  end'#13#10'end'#13#10;
    Prueba(P, Rl, Rb, 'B5.dfm', AAnsi(Txt));
    Check('B5 un nombre con letra fuera de ASCII en un form ANSI: negado diciendo cual y donde',
      Abre(Rb, SR_DSGN_NOMBRE_NO_ASCII_BINARIO_FMT) and Rb.Contains('Botón1'), Copy(Rb, 1, 300));
  end
  else
    Writeln(Format('NOTA B5: la ANSI de esta maquina es %d, no 1252: no se mide', [ACP]));
  // B7 UTF-32 LE dentro de la ANSI
  Txt := CABEZA + '  Caption = ''Configuración'''#13#10 + PIE;
  Antes := 'ÿþ'#0#0 + Codifica(Txt, 'utf-32-le');
  Prueba(P, Rl, Rb, 'B7.dfm', Antes);
  Check('B7 UTF-32 LE: lint y to-binary lo niegan (DSGN-122) y el form intacto', Abre(Rl, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and
    Abre(Rb, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and (Crudo(P) = Antes), Dice([Copy(Rl, 1, 120), Copy(Rb, 1, 200)]));
  // B8 UTF-32 BE fuera de la ANSI
  Txt := CABEZA + '  Caption = ''ok ✔ Ж'''#13#10 + PIE;
  Antes := #0#0'þÿ' + Codifica(Txt, 'utf-32-be');
  Prueba(P, Rl, Rb, 'B8.dfm', Antes);
  Check('B8 UTF-32 BE: lint y to-binary lo niegan (DSGN-122) y el form intacto', Abre(Rl, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and
    Abre(Rb, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and (Crudo(P) = Antes), Dice([Copy(Rl, 1, 120), Copy(Rb, 1, 200)]));
  // B9 UTF-16 con medio caracter: negado por ancho, el form intacto (fuera de B6)
  Txt := CABEZA + '  Caption = ''a'#$D800'b'''#13#10 + PIE;
  Antes := 'ÿþ' + AUtf16(Txt);
  P := Form('B9.dfm', Antes);
  Rb := Llama('delphi_designer', ['path', P, 'command', 'to-binary']);
  Check('B9 UTF-16 con medio caracter: DSGN-122 (no U+FFFD callado) y el form intacto',
    Abre(Rb, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and (Crudo(P) = Antes), Copy(Rb, 1, 300));
  // B10 con BOM: el error de otra linea no lo tapa un nombre no ASCII
  Txt := 'object FormA: TFormA'#13#10'  object BotónÑ: TButton'#13#10'    Caption = ''abc'#13#10'  end'#13#10'end'#13#10;
  Prueba(P, Rl, Rb, 'B10.dfm', 'ï»¿' + AUtf8(Txt));
  Check('B10 UTF-8 con BOM, cadena sin cerrar en la 3: el error del parser (DSGN-046, line 3), no DSGN-120',
    Abre(Rb, SR_DSGN_NO_PUDE_CONVERTIR_BINARIO_FMT) and Rb.Contains('line 3'), Copy(Rb, 1, 300));
  // B11 sin BOM: el nombre no esta en la linea que nombra el parser
  if ACP = 1252 then
  begin
    Txt := 'object FormA: TFormA'#13#10'  Caption = ''abc'#13#10'  Left = 0'#13#10'  object Botón1: TButton'#13#10'  ' +
        'end'#13#10'end'#13#10;
    Prueba(P, Rl, Rb, 'B11.dfm', AAnsi(Txt));
    Check('B11 ANSI, cadena sin cerrar en la 2 y nombre no ASCII en la 4: DSGN-046 (line 2), no DSGN-120',
      Abre(Rb, SR_DSGN_NO_PUDE_CONVERTIR_BINARIO_FMT) and Rb.Contains('line 2'), Copy(Rb, 1, 300));
  end
  else
    Writeln(Format('NOTA B11: la ANSI de esta maquina es %d, no 1252: no se mide', [ACP]));
  // B6 la regla de M2: lint limpio <=> to-binary convierte
  Check('B6 en todos los forms, lint limpio <=> to-binary convierte (la regla de M2)', Desacuerdos = nil, Junta(Desacuerdos));
end;

initialization
  Apunta('to_binary_1182', 'to-binary como dcc 1182', TToBinary1182);

end.
