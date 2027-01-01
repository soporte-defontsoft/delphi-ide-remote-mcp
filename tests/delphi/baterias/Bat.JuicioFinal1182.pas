unit Bat.JuicioFinal1182;

{ H6 de Hermes (1.18.2, punto 9; informe 20261013-123547, medido el 13-oct con
  las sondas sonda_tanda_dsgn021 y sonda_changeset_dsgn021): el juicio del FORM
  (el parser del IDE, las propiedades, el enlace con su clase) salia del estado
  INTERMEDIO de una tanda y de un changeset. Un bloque quitado y puesto mas abajo,
  o un renombre .dfm + .pas por changeset (la forma que recomendamos), daban
  DSGN-021 "Fix it before deploying" de un form que acababa limpio. Ahora el
  juicio es del fichero entero, como el de la estructura: las entradas no lo
  hacen y quien agrupa lo hace UNA vez sobre lo escrito; el changeset juzga cada
  form que toco, por si mismo o por su unidad.

    J1 tanda que quita el bloque de Panel1 y lo pone tras Label1: sin DSGN-021
       (ROJO en produccion)
    J2 changeset que renombra Panel1 -> Panel2 en el .dfm y en el .pas: sin
       DSGN-021 (ROJO en produccion)
    J3 changeset que solo toca el .pas y le quita el campo a Panel1: DSGN-021
       (el enlace se rompe desde la unidad; ROJO en produccion: no se juzgaba)
    J4 control: una tanda que deja el form roto (quita el bloque y nada mas)
       sigue diciendo DSGN-021, UNA vez
    J5 control: un delphi_edit suelto sobre el .dfm sigue juzgandolo

  Y el juicio de lo que una escritura ALCANZA (JuicioDeLoEscrito, punto 7 y lo
  visto en vivo tras H6):
    J6 el changeset de J3 (solo el .pas) no dice EDIT-084 "edited" del .dfm, que
       no toco (ROJO en produccion tras H6, medido en vivo)
    J7 un delphi_edit SUELTO del .pas que quita el campo: DSGN-021 del form de la
       unidad (ROJO en produccion: no decia nada)
    J8 una tanda del .pas que quita el campo y lo vuelve a poner: sin DSGN-021 (el
       juicio, al final y una vez, tambien en un .pas). GUARDA: con la tanda sin
       aplazar (mutante) sigue verde, porque el aviso de cada entrada lleva la
       ruta del form delante y AvisosDelMotor solo recoge lo que empieza por ***
    J9 control: un delphi_edit del .pas que no toca el enlace: sin DSGN-021

  Y solo lo que se ESCRIBIO (W2 del revisor de cierre, medido), sobre un form que
  YA estaba roto (el .pas sin el campo de Panel1):
    J10 una tanda del .dfm sin ningun cambio: dice que no cambio nada y no juzga
        (ROJO en produccion: EDIT-114 y despues EDIT-084 'edited' y DSGN-021)
    J11 un changeset con un paso real en otro fichero y uno sin cambio en ese
        .pas: no juzga el form de una unidad que no se toco
    J12 el form en BINARIO (designer to-binary) y un delphi_edit del .pas que le
        quita el campo: DSGN-021 (W4 del revisor de cierre, medido; ROJO en
        produccion: el juicio leia el binario como texto y no decia nada)

  De tests\python\test_juicio_final_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  BLOQUE_P = '''
      object Panel1: TPanel
        Left = 8
        Top = 8
      end
    ''';
  BLOQUE_L = '''
      object Label1: TLabel
        Left = 8
        Top = 40
      end
    ''';

type
  TJuicioFinal1182 = class(TPrueba)
  strict private
    procedure Par(out ASale1: string; out ASale2: string; const Nombre: string);
    procedure ParRoto(out ASale1: string; out ASale2: string; const Nombre: string);
    function Dsgn021(const R: string): Integer;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TJuicioFinal1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TJuicioFinal1182.Par(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  CreaCarpeta(D);
  var Pas := D + '\Unit1.pas';
  var Dfm := D + '\Unit1.dfm';
  Escribe(Pas, Crlf('''
    unit Unit1;

    interface

    uses
      Vcl.Forms, Vcl.Controls, Vcl.ExtCtrls, Vcl.StdCtrls, System.Classes;

    type
      TForm1 = class(TForm)
        Panel1: TPanel;
        Label1: TLabel;
      end;

    var
      Form1: TForm1;

    implementation

    {$R *.dfm}

    end.

    '''));
  Escribe(Dfm, Crlf('''
    object Form1: TForm1
      Left = 0
      Top = 0
      Caption = 'Form1'

    ''' + BLOQUE_P + #10 + BLOQUE_L + #10'end'#10));
  ASale1 := Pas;
  ASale2 := Dfm;
end;

{ El par de par(), con el .pas SIN el campo de Panel1: el form ya roto. }
procedure TJuicioFinal1182.ParRoto(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var Pas: string;
  var Dfm: string;
  Par(Pas, Dfm, Nombre);
  var T := TextoUtf8(Pas).Replace('    Panel1: TPanel;'#10, '');
  Escribe(Pas, Crlf(T));
  ASale1 := Pas;
  ASale2 := Dfm;
end;

function TJuicioFinal1182.Dsgn021(const R: string): Integer;
begin
  Result := Veces(Copy(SN_DESIGNER_BINDING_LINT_HEADER, 1, 40), R);
end;

procedure TJuicioFinal1182.Mide;
begin
  // J12: to-binary es el ayudante de 32 bits (V71)
  Arranca([], 240);
  var Pas: string;
  var Dfm: string;
  Par(Pas, Dfm, 'j1');
  var R := Llama('delphi_edit', ['path', Dfm, 'edits',
    Lista([Obj(['old', BLOQUE_P, 'new', '']), Obj(['old', BLOQUE_L, 'new', BLOQUE_L + #10 + BLOQUE_P])])], 240);
  Check('J1 tanda que mueve el bloque de Panel1: sin DSGN-021 (el form final esta limpio)', not Fallo(R) and (Dsgn021(R) = 0),
    Copy(R, 1, 500));
  Par(Pas, Dfm, 'j2');
  var Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Dfm, 'old', '  object Panel1: TPanel',
    'new', '  object Panel2: TPanel']);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Pas, 'old', '    Panel1: TPanel;', 'new',
    '    Panel2: TPanel;']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 240);
  Check('J2 changeset que renombra Panel1 -> Panel2 en .dfm y .pas: sin DSGN-021', not Fallo(R) and (Dsgn021(R) = 0),
    Copy(R, 1, 600));
  Par(Pas, Dfm, 'j3');
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Pas, 'old', '    Panel1: TPanel;', 'new',
    '    // sin campo']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 240);
  Check('J3 changeset que solo le quita el campo al .pas: DSGN-021 (el enlace roto desde la unidad)', not Fallo(R) and
    (Dsgn021(R) = 1), Copy(R, 1, 600));
  Check('J6 ...y no dice EDIT-084 ("edited") del .dfm, que el lote no toco', not Fallo(R) and
    not Es(R, SN_EDIT_DESIGNER_FORMATO_TEXTO), Copy(R, 1, 600));
  Par(Pas, Dfm, 'j7');
  R := Llama('delphi_edit', ['path', Pas, 'old', '    Panel1: TPanel;', 'new', '    // sin campo'], 240);
  Check('J7 un delphi_edit SUELTO del .pas que quita el campo: DSGN-021 del form de su unidad', not Fallo(R) and
    (Dsgn021(R) = 1) and R.Contains('Unit1.dfm'), Copy(R, 1, 600));
  Par(Pas, Dfm, 'j8');
  R := Llama('delphi_edit', ['path', Pas, 'edits',
    Lista([Obj(['old', '    Panel1: TPanel;', 'new', '    // sin campo']),
    Obj(['old', '    Label1: TLabel;', 'new', '    Label1: TLabel;'#10'    Panel1: TPanel;'])])], 240);
  Check('J8 una tanda del .pas que quita el campo y lo vuelve a poner: sin DSGN-021', not Fallo(R) and (Dsgn021(R) = 0),
    Copy(R, 1, 600));
  Par(Pas, Dfm, 'j9');
  R := Llama('delphi_edit', ['path', Pas, 'old', '  Form1: TForm1;', 'new', '  Form1: TForm1; // la form'], 240);
  Check('J9 control: un delphi_edit del .pas que no toca el enlace: sin DSGN-021', not Fallo(R) and (Dsgn021(R) = 0),
    Copy(R, 1, 600));
  ParRoto(Pas, Dfm, 'j10');
  var Antes := Crudo(Dfm);
  R := Llama('delphi_edit', ['path', Dfm, 'edits',
    Lista([Obj(['old', '  Caption = ''Form1''', 'new', '  Caption = ''Form1''']),
    Obj(['old', '    Top = 40', 'new', '    Top = 40'])])], 240);
  Check('J10 una tanda SIN cambios sobre un form ya roto: dice que no cambio nada y no lo juzga',
    Es(R, SN_PATCH_EDITS_SIN_CAMBIOS_FMT) and not Es(R, SN_EDIT_DESIGNER_FORMATO_TEXTO) and (Dsgn021(R) = 0) and
    (Crudo(Dfm) = Antes), Copy(R, 1, 600));
  ParRoto(Pas, Dfm, 'j11');
  var Nota := ExtractFileDir(Pas) + '\notas.txt';
  EscribeDos(Nota, 'uno'#10);
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Nota, 'old', 'uno', 'new', 'dos']);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Pas, 'old', '    Label1: TLabel;', 'new',
    '    Label1: TLabel;']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 240);
  Check('J11 un changeset con un paso sin cambio en el .pas: no juzga el form de esa unidad', not Fallo(R) and
    (Dsgn021(R) = 0) and (Texto(Nota) = 'dos'#10), Copy(R, 1, 600));
  Par(Pas, Dfm, 'j12');
  var Rb := Llama('delphi_designer', ['command', 'to-binary', 'path', Dfm], 240);
  R := Llama('delphi_edit', ['path', Pas, 'old', '    Panel1: TPanel;', 'new', '    // sin campo'], 240);
  Check('J12 con el form en BINARIO, quitarle el campo en el .pas: DSGN-021 del form', not Fallo(Rb) and
    (Copy(Crudo(Dfm), 1, 1) = 'ÿ') and not Fallo(R) and (Dsgn021(R) = 1), Dice([Copy(Rb, 1, 200), Copy(R, 1, 600)]));
  Par(Pas, Dfm, 'j4');
  R := Llama('delphi_edit', ['path', Dfm, 'edits',
    Lista([Obj(['old', BLOQUE_P, 'new', '']), Obj(['old', '  Caption = ''Form1''', 'new', '  Caption = ''Form1b'''])])], 240);
  Check('J4 control: una tanda que deja el form roto dice DSGN-021, una vez', not Fallo(R) and (Dsgn021(R) = 1),
    Copy(R, 1, 500));
  // W12 del revisor de cierre: el caso .dfm + .pas que DEJA el enlace roto (el .pas se escribe, pero no su campo): el form lo
  // juzga su propia vuelta y el .pas omite ese form (AOmite): DSGN-021 UNA vez, no dos (guarda)
  Par(Pas, Dfm, 'j13');
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Dfm, 'old', '  object Panel1: TPanel',
    'new', '  object Panel2: TPanel']);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Pas, 'old', '  Form1: TForm1;', 'new',
    '  Form1: TForm1; // la unidad cambia, el campo no']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 240);
  Check('J13 changeset que renombra Panel1 solo en el .dfm y toca otra cosa del .pas: DSGN-021 UNA vez', not Fallo(R) and
    (Dsgn021(R) = 1), Copy(R, 1, 700));
  // W7 del revisor de cierre: insert=metodo y rutina-global visible=true hacen DOS DoEdit en el .pas, y con el form ya roto
  // cada uno juzgaba: DSGN-021 x2
  ParRoto(Pas, Dfm, 'j14');
  R := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', 'TForm1', 'code',
    'procedure Hola;'#10'begin'#10'end;'], 240);
  Check('J14 insert=metodo (dos mitades) en una unidad con el form ya roto: DSGN-021 UNA vez', not Fallo(R) and
    (Dsgn021(R) = 1), Copy(R, 1, 700));
  ParRoto(Pas, Dfm, 'j15');
  R := Llama('delphi_edit', ['path', Pas, 'insert', 'rutina-global', 'visible', True, 'code',
    'procedure Fuera;'#10'begin'#10'end;'], 240);
  Check('J15 insert=rutina-global visible=true (cuerpo + declaracion) con el form ya roto: DSGN-021 UNA vez', not Fallo(R) and
    (Dsgn021(R) = 1), Copy(R, 1, 700));
  // W6 del revisor de cierre: un changeset que CREA un form que el parser del IDE no lee decia DSGN-123 en el paso y otra vez
  // en el juicio final
  var D16 := Jaula + '\j16';
  CreaCarpeta(D16);
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'create', 'path', D16 + '\UMal.dfm', 'content', '''
    object Form1: TForm1
      // esto no lo lee el IDE
    end

    ''']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 240);
  // (B3 de la 1.28: un form ilegible ya no se escribe - el lote vuelve con DSGN-124 UNA vez, juzgado sobre lo que quedo y no
  // en el paso)
  Check('J16 changeset que crea un form ilegible: vuelve, DSGN-124 UNA vez y sin DSGN-123, y no existe',
    Abre(R, SR_CHANGESET_ROLLED_BACK_FMT) and (Veces(Etiqueta(SR_DSGN_PARSER_NO_ESCRIBE_FMT), R) = 1) and
    not Es(R, SN_DSGN_PARSER_FMT) and not Existe(D16 + '\UMal.dfm'), Copy(R, 1, 700));
  // W10 del revisor de cierre: en un changeset con move, el form que queda en disco es el DESTINO, y no se juzgaba (Seen
  // guardaba el origen). De la B de la 1.19.2 a la 1.22 un form no se movia por changeset (CHSET-033); desde V19 (1.23) se
  // mueve como cualquier fichero, y el juicio es el del DESTINO
  Par(Pas, Dfm, 'j17');
  Escribe(Dfm, Crlf('''
    object Form1: TForm1
      // esto no lo lee el IDE
    end

    '''));
  var Otro := ExtractFileDir(Dfm) + '\Otro.dfm';
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', Dfm, 'dest', Otro]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 240);
  Check('J17 changeset que MUEVE un form ilegible: movido, y se juzga el DESTINO (DSGN-123 una vez, Otro.dfm)',
    not Fallo(R) and Existe(Otro) and not Existe(Dfm) and (Veces(Etiqueta(SN_DSGN_PARSER_FMT), R) = 1) and
    Alguno(R.Replace('\n', #10).Split([#10]), function(const L: string): Boolean
begin
  Result := Es(L, SN_DSGN_PARSER_FMT) and L.Contains('Otro.dfm');
end), Copy(R, 1, 700));
  Par(Pas, Dfm, 'j5');
  R := Llama('delphi_edit', ['path', Dfm, 'old', '  object Panel1: TPanel', 'new', '  object Panel9: TPanel'], 240);
  Check('J5 control: un delphi_edit suelto del .dfm lo sigue juzgando (DSGN-021)', not Fallo(R) and (Dsgn021(R) = 1),
    Copy(R, 1, 500));
end;

initialization
  Apunta('juicio_final_1182', 'juicio del form al final de la tanda y del changeset 1182 (H6)', TJuicioFinal1182);

end.
