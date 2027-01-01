unit Bat.ControlEnRuta1294;

{ 1.29.4: GUARD-032 dice CUAL caracter de control lleva la ruta, como lo escribe el JSON y DONDE.

  Hermes (24-nov-2026, de 00:21 a 00:44) mando doce rutas con \r delante de _ . - y \b en vez de \\
  ("srvn:\backslashCodeSandBox"). La puerta las paraba todas con "control character 13 (U+0000..U+001F)", y tardo
  23 minutos en dar con lo que escribia mal. Ahora el texto lleva cuantos hay, el primero por su nombre (U+000D), como
  lo escribe el JSON (\r, \t, \u0001: el codificador de la casa, TextoEnJson) y lo que va delante (enmascarado,
  como toda ruta de una respuesta).

    C1 delphi_read con \r delante de "_" y un \b detras: GUARD-032 entero (2, U+000D, \r, tras la unidad), sin la
       letra real (ROJO contra la 1.29.3: "control character 13")
    C2 delphi_list con un \t al principio: "at the start of the path"
    C3 delphi_textedit create con un U+0001 tras un nombre largo: \u0001 y el final de lo de delante con "...";
       y no se crea nada
    C4 control: la misma ruta sin los controles se lee

  De tests\python\test_control_en_ruta_1294.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TControlEnRuta1294 = class(TPrueba)
  strict private
    function ErrorDe(const R: string): string;
    function Esperado(Cuantos: Integer; const Nombre: string; const EnJson_: string; Delante: string): string;
  public
    procedure Mide; override;
  end;

{ El texto de la negativa: el campo error de un JSON, o el texto tal cual. }
function TControlEnRuta1294.ErrorDe(const R: string): string;
begin
  if R.TrimLeft.StartsWith('{') then
  begin
    var E := TJson.De(R)['error'];
    Exit(IfThen(E.EsTexto, E.Txt, R));
  end;
  Result := R;
end;

{ GUARD-032 como lo compone el servidor, con lo de delante como lo ensena (FinalDeTexto de 40, enmascarado). }
function TControlEnRuta1294.Esperado(Cuantos: Integer; const Nombre: string; const EnJson_: string; Delante: string): string;
var
  Donde: string;
begin
  if Delante = '' then
  begin
    Donde := SF_GUARD_CONTROL_AL_INICIO;
  end
  else
  begin
    if Length(Delante) > 40 then
      Delante := '...' + Cola(Delante, 40);
    Donde := Format(SF_GUARD_CONTROL_TRAS_FMT, [Virtual(Delante)]);
  end;
  Result := Format(SR_GUARD_CONTROL_EN_RUTA_FMT, [Cuantos, Nombre, EnJson_, Donde]);
end;

procedure TControlEnRuta1294.Mide;
begin
  var SUB := Jaula + '\src';
  CreaCarpeta(SUB);
  var PAS := SUB + '\_dos.pas';
  Escribe(PAS, Crlf('''
    unit _dos;

    interface

    implementation

    end.

    '''));
  // 'X:\' de la jaula: corta, para ver la ruta enmascarada entera
  var Unidad := Copy(Jaula, 1, 3);
  Arranca([], 120);
  var R := Llama('delphi_read', ['path', Unidad + #13 + PAS.Substring(3).Replace('_dos', '_dos'#8)]);
  var E := ErrorDe(R);
  var Quiere := Esperado(2, 'U+000D', '\r', Unidad);
  Check('C1 delphi_read con \r y \b: GUARD-032 con 2, U+000D, como lo escribe el JSON (\r) y tras la unidad (ROJO: ' +
      '"control character 13")', Abre(R, SR_GUARD_CONTROL_EN_RUTA_FMT) and (E = Quiere),
    Dice([Copy(E, 1, 400), Copy(Quiere, 1, 400)]));
  Check('C1 ...y la unidad va enmascarada: ninguna letra real en la respuesta', FugaDeLetra(R) = nil, Junta(FugaDeLetra(R)));
  R := Llama('delphi_list', ['root', #9 + SUB]);
  E := ErrorDe(R);
  Quiere := Esperado(1, 'U+0009', '\t', '');
  Check('C2 delphi_list con un \t al principio: "at the start of the path"', Abre(R, SR_GUARD_CONTROL_EN_RUTA_FMT) and
    (E = Quiere), Dice([Copy(E, 1, 400), Copy(Quiere, 1, 400)]));
  var Antes := Nombres(SUB);
  var Largo := SUB + '\' + StringOfChar('x', 50);
  R := Llama('delphi_textedit', ['path', Largo + #1'.txt', 'create', True, 'content', 'hola'#10]);
  E := ErrorDe(R);
  Quiere := Esperado(1, 'U+0001', '\u0001', Largo);
  Check('C3 delphi_textedit create con U+0001 tras un nombre largo: \u0001 y el final de lo de delante con "..."',
    Abre(R, SR_GUARD_CONTROL_EN_RUTA_FMT) and (E = Quiere), Dice([Copy(E, 1, 400), Copy(Quiere, 1, 400)]));
  Check('C3 ...y no se crea nada', Iguales(Nombres(SUB), Antes), Dice([Junta(Antes), Junta(Nombres(SUB))]));
  R := Llama('delphi_read', ['path', PAS]);
  Check('C4 control: la misma ruta sin los controles se lee', not Fallo(R) and R.Contains('unit _dos;'), Copy(R, 1, 300));
end;

initialization
  Apunta('control_en_ruta_1294', 'GUARD-032 dice cual, como en JSON y donde 1.29.4', TControlEnRuta1294);

end.
