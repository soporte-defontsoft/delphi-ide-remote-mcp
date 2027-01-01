unit Bat.RenameDudas141;

{ 1.41: tres dudas del renombrado que se negaban, o que no se decian.

    B1 Un texto del programa igual que el nombre (un boton que dice Guardar y un metodo Guardar) negaba el rename entero
       (RENAME-020). Nadie sabe decir si ese texto se busca al ejecutar: se renombra el codigo, el texto se queda, y se dice
       cual es, con su linea, para mirarlo (RENAME-051). Hubo quien cambio el texto del boton para poder pasar.
    B2 Tras renombrar en un proyecto que NO compilaba nunca se decia si despues compila: es la salida que manda RENAME-043
       (cambiar lo que falta, o renombrar de vuelta).
    B3 El nombre nuevo ya escrito en las llamadas, sin que nadie lo declare (quien cambia antes los usos), se negaba diciendo
       que "resuelven a otra unidad" (RENAME-023), y no resolvian a nada.

    D1 B1, preview: aplicable, con el texto y su linea, y sin contarlo otra vez entre las menciones
    D2 B1, apply: el codigo cambia, el texto se queda, y el aviso va en la respuesta
    D3 B2: un rename que no arregla el proyecto roto: RENAME-053, con el error
    D4 B3 y B2: las llamadas ya escritas con el nombre nuevo: RENAME-054, aplicado, y RENAME-052 (ya compila)
    D5 control: una llamada que SI va a otra unidad se sigue negando (RENAME-023), y no se escribe nada
    D6 (guarda) ...tambien si delante, en el mismo fichero, hay otra en un $IFDEF apagado
    D7 mas de veinticinco textos iguales que el nombre: los que no caben se cuentan, y se dice como verlos

  Rojo contra la 1.40.0: D1, D2, D3, D4, D7.

  De tests\python\test_rename_dudas_141.py. }

interface

implementation

uses
  System.SysUtils, System.Math, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK CRLF}

const
  UNIDAD_A = '''
    unit UA;

    interface

    procedure Guardar;

    implementation

    procedure Guardar;
    begin
      Writeln('Guardar');
    end;

    end.

    ''';
  UNIDAD_B = '''
    unit UB;

    interface

    procedure Llama;

    implementation

    uses %s;

    procedure Llama;
    begin
      %s;
    end;

    end.

    ''';
  UNIDAD_C = '''
    unit UC;

    interface

    procedure Salvar;

    implementation

    procedure Salvar;
    begin
    end;

    end.

    ''';

type
  TRenameDudas141 = class(TPrueba)
  strict private
    FJ: TJson;
    FAvisos, FNiega: string;
    function Fuente(const AUnidad: string): string;
    procedure Renombra(const ANuevo: string; const AModo: string = 'apply');
    function Dichos: string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRenameDudas141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TRenameDudas141.Fuente(const AUnidad: string): string;
begin
  Result := Jaula + '\' + AUnidad + '.pas';
end;

{ En FJ, FAvisos y FNiega, con el motor ya despierto. El procedimiento de UA esta en su linea 5. }
procedure TRenameDudas141.Renombra(const ANuevo, AModo: string);
begin
  var R := '';
  for var I := 1 to 60 do
  begin
    R := Llama('delphi_rename_symbol', ['path', Fuente('UA'), 'line', 4, 'character', 12, 'newname', ANuevo, 'mode', AModo], 300);
    if not Es(R, SR_LSP_WARMING) then
      Break;
  end;
  FJ := TJson.De(R);
  FAvisos := string.Join(' ', FJ['warnings'].Textos);
  FNiega := string.Join(' ', FJ['blockers'].Textos);
end;

function TRenameDudas141.Dichos: string;
begin
  Result := Dice([Copy(FNiega, 1, 500), Copy(FAvisos, 1, 700)]);
end;

procedure TRenameDudas141.Mide;
begin
  Arranca([], 300);
  var Proy := Jaula + '\App.dproj';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', Jaula]);
  Check('fixture: el proyecto nace', not Fallo(R) and Existe(Proy), Copy(R, 1, 300));
  EscribeCrudo(Fuente('UA'), UNIDAD_A);
  EscribeCrudo(Fuente('UB'), Format(UNIDAD_B, ['UA', 'Guardar']));
  EscribeCrudo(Fuente('UC'), UNIDAD_C);
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Proy, 'paths', ListaDe([Fuente('UA'), Fuente('UB'), Fuente('UC')])]);
  Check('fixture: sus tres unidades', not Fallo(R), Copy(R, 1, 300));

  Renombra('GuardarTodo', 'preview');
  Check('D1 un texto igual que el nombre, preview: aplicable, con RENAME-051, su linea y el texto, y sin contarlo entre las menciones',
    FJ['applicable'].Si and Es(FAvisos, SN_RENAME_STRINGS_FMT) and FAvisos.Contains('UA.pas:11 Writeln(''Guardar'');') and
    not Es(FAvisos, SN_RENAME_MENTIONS_FMT), Dichos);
  Renombra('GuardarTodo');
  Check('D2 ...y apply: el codigo cambia en las dos unidades, el texto se queda y el aviso va en la respuesta', FJ['applied'].Si and
    (Length(Crudo(Fuente('UA')).Split(['procedure GuardarTodo;'])) = 3) and Crudo(Fuente('UA')).Contains('Writeln(''Guardar'');') and
    Crudo(Fuente('UB')).Contains('  GuardarTodo;') and Es(FAvisos, SN_RENAME_STRINGS_FMT), Dichos);

  EscribeCrudo(Fuente('UB'), Format(UNIDAD_B, ['UA', 'Salvar']));
  Renombra('Otra');
  Check('D3 en un proyecto que no compilaba, uno que no lo arregla: aplicado, y RENAME-053 dice que sigue sin compilar y por que',
    FJ['applied'].Si and Es(FAvisos, SN_RENAME_SIGUE_SIN_COMPILAR_FMT) and
    FAvisos.Substring(FAvisos.IndexOf(Etiqueta(SN_RENAME_SIGUE_SIN_COMPILAR_FMT))).Contains('UB.pas(13) E2003'), Dichos);
  Renombra('Salvar');
  Check('D4 las llamadas ya escritas con el nombre nuevo, que nadie declara: aplicado, RENAME-054, y RENAME-052 dice que ya compila',
    FJ['applied'].Si and Es(FAvisos, SN_RENAME_YA_LO_LLAMAN_FMT) and Es(FAvisos, SN_RENAME_YA_COMPILA_FMT), Dichos);
  R := Llama('delphi_build', ['project', Proy], 300);
  Check('D4 ...y es verdad: compila', TJson.De(R)['success'].Si, Copy(R, 1, 400));

  EscribeCrudo(Fuente('UA'), UNIDAD_A);
  EscribeCrudo(Fuente('UB'), Format(UNIDAD_B, ['UC, UA', 'Salvar']));
  var Antes := Crudo(Fuente('UA'));
  Renombra('Salvar');
  Check('D5 control: una llamada que va a OTRA unidad, y que la renombrada se llevaria: RENAME-023, y nada escrito',
    FJ['applied'].No and Es(FNiega, SR_RENAME_CAMBIA_DESTINO_FMT) and (Crudo(Fuente('UA')) = Antes), Dichos);
  EscribeCrudo(Fuente('UB'), Format(UNIDAD_B, ['UC, UA', 'Salvar']).Replace('  Salvar;',
    '{$IFDEF VIEJO}'#13#10'  Salvar;'#13#10'{$ENDIF}'#13#10'  Salvar;'));
  Renombra('Salvar');
  Check('D6 ...y si delante hay otra en un {$IFDEF} apagado, que no va a ninguna, tambien: RENAME-023, y nada escrito',
    FJ['applied'].No and Es(FNiega, SR_RENAME_CAMBIA_DESTINO_FMT) and (Crudo(Fuente('UA')) = Antes), Dichos);

  var Treinta := '';
  for var I := 1 to 30 do
    Treinta := Treinta + '  Writeln(''Guardar'');'#13#10;
  EscribeCrudo(Fuente('UB'), Format(UNIDAD_B, ['UA', 'Guardar']).Replace('  Guardar;'#13#10, '  Guardar;'#13#10 + Treinta));
  Renombra('GuardarTodo', 'preview');
  Check('D7 treinta y un textos iguales: aplicable, veinticinco con su linea, y los seis que faltan, contados', FJ['applicable'].Si and
    (Length(FAvisos.Split(['.pas:'])) = 26) and FAvisos.Contains(Format(SF_RENAME_CADENAS_DE_MAS_FMT, [6, 'Guardar'])),
    Copy(FNiega, 1, 200) + FAvisos.Substring(Max(0, Length(FAvisos) - 500)));
end;

initialization
  Apunta('rename_dudas_141', 'rename, sus dudas 1.41', TRenameDudas141);

end.
