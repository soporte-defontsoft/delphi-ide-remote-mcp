unit Bat.ReferenciasFamilia1192;

{ R1 de la 1.19.2 (medido el 15-oct al reproducir el H5-01 de Hermes):
  references y rename_symbol daban por CONFIRMADOS, marcados via:"override",
  simbolos que solo se llamaban igual. El parentesco entre clases se decidia por
  el NOMBRE simple de la clase (sin su unidad) y una clase contaba como pariente
  de si misma, asi que:

    - una clase TFoo declarada en DOS unidades sin relacion: todo lo de la otra
      unidad salia confirmado (y rename lo escribia: filesTouched 2);
    - una SOBRECARGA Sobre(string) salia como override de Sobre(Integer);
    - dos jerarquias homonimas (TBaseH/TDerH en dos unidades) se mezclaban.

  Ahora el parentesco lo verifica EL MOTOR salto a salto (la definicion del
  ancestro escrito en class(...)), una clase no es pariente de si misma, y el
  TFoo de una cabecera cualificada 'procedure TFoo.Pinta;' - que el motor
  resuelve al METODO - es la propia clase (un miembro suyo), no un pariente.

    R1 TFoo de UHomoA: nada de UHomoB confirmado            (ROJO en produccion)
    R2 ...y su cabecera 'procedure TFoo.Pinta;' confirmada SIN via (ROJO: via override)
    R3 Pinta de UHomoA: nada de UHomoB confirmado           (ROJO)
    R4 rename TFoo de UHomoA: UN solo fichero, y los TFoo de UHomoB listados como parecidos (ROJO: 2). Desde la 1.38
       el compilador dice que son otra clase y el rename se deja; hasta la 1.37 se negaba (RENAME-017)
    O1 Sobre(Integer): ninguna confirmada via override      (ROJO)
    O2 ...la sobrecarga Sobre(string) y su llamada, rechazadas (ROJO)
    O3 control: Sobre(1) y su cabecera, confirmadas
    J1 control: la familia real (TDerH.Pinta y D.Pinta de UHier1), via override
    J2 nada de UHier2 (la jerarquia homonima, con las MISMAS lineas) confirmado (ROJO)
    J3 LSP-003 de rename dice que las lineas aqui son 0-based (ROJO: "delphi_read gives you line and column")

  De tests\python\test_referencias_familia_1192.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  SOBRECARGA = '''
    unit UOver;

    interface

    type
      TCosa = class
        procedure Sobre(A: Integer); overload;
        procedure Sobre(const S: string); overload;
        procedure Pinta;
      end;

    implementation

    procedure TCosa.Sobre(A: Integer);
    begin
    end;

    procedure TCosa.Sobre(const S: string);
    begin
    end;

    procedure TCosa.Pinta;
    begin
      Sobre(1);
      Sobre('x');
    end;

    end.

    ''';

type
  TReferenciasFamilia1192 = class(TPrueba)
  strict private
    function Homonima(const Nombre: string): string;
    function Jerarquia(const Nombre: string): string;
    function J(const T: string): TJson;
    function Hits(const T: string; const Campo: string; const Fichero: string = ''): TArray<TJson>;
    function Textos(const T: string; const Campo: string; const Fichero: string = ''): TArray<string>;
  public
    procedure Mide; override;
  end;

function TReferenciasFamilia1192.Homonima(const Nombre: string): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'type'#10'  TFoo = class'#10'    procedure Pinta;'#10'  ' +
      'end;'#10#10'implementation'#10#10'procedure TFoo.Pinta;'#10'begin'#10'end;'#10#10'procedure Usa;'#10'var'#10'  ' +
      'F: TFoo;'#10'begin'#10'  F := TFoo.Create;'#10'  F.Pinta;'#10'  F.Free;'#10'end;'#10#10'end.'#10, [Nombre]);
end;

function TReferenciasFamilia1192.Jerarquia(const Nombre: string): string;
begin
  // las dos con las MISMAS lineas: un parentesco comparado solo por linea las mezcla
  Result := Format('unit %s;'#10#10'interface'#10#10'type'#10'  TBaseH = class'#10'    procedure Pinta; virtual;'#10'   ' +
      ' // la linea de debajo de la declaracion, con texto en su columna (J3)'#10'  end;'#10#10'  TDerH = ' +
      'class(TBaseH)'#10'    procedure Pinta; override;'#10'  end;'#10#10'procedure ' +
      'Usa;'#10#10'implementation'#10#10'procedure TBaseH.Pinta;'#10'begin'#10'end;'#10#10'procedure ' +
      'TDerH.Pinta;'#10'begin'#10'  inherited;'#10'end;'#10#10'procedure Usa;'#10'var'#10'  D: TDerH;'#10'begin'#10'  D ' +
      ':= TDerH.Create;'#10'  D.Pinta;'#10'  D.Free;'#10'end;'#10#10'end.'#10, [Nombre]);
end;

function TReferenciasFamilia1192.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TReferenciasFamilia1192.Hits(const T: string; const Campo: string; const Fichero: string = ''): TArray<TJson>;
begin
  Result := LosQue(Aciertos(TJson.De(T), Campo), function(const H: TJson): Boolean
begin
  Result := (Fichero = '') or H['path'].Txt.EndsWith(Fichero);
end);
end;

function TReferenciasFamilia1192.Textos(const T: string; const Campo: string; const Fichero: string = ''): TArray<string>;
begin
  Result := Ordena(Cada(Hits(T, Campo, Fichero), function(const H: TJson): string
begin
  Result := H.Debe('text').Txt.Trim;
end));
end;

{ Los aciertos, por el texto de su linea sin blancos. }
function PorSuTexto(const A: TArray<TJson>): TJson;
begin
  var Todo := TJSONObject.Create;
  try
    for var H in A do
    begin
      Todo.RemovePair(H['text'].Txt.Trim).Free;
      Todo.AddPair(H['text'].Txt.Trim, H.Copia);
    end;
    Result := TJson.De(Todo.ToJSON);
  finally
    Todo.Free;
  end;
end;

procedure TReferenciasFamilia1192.Mide;
begin
  Arranca([], 300);
  var D := Jaula + '\P';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  var Dpr := D + '\P.dpr';
  var Filas1: TArray<TArray<string>> := [
    ['UHomoA', Homonima('UHomoA')],
    ['UHomoB', Homonima('UHomoB')],
    ['UOver', SOBRECARGA],
    ['UHier1', Jerarquia('UHier1')],
    ['UHier2', Jerarquia('UHier2')]];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var ElTexto := Fila[1];
    Llama('delphi_create', ['kind', 'unit', 'name', Nombre, 'project', Dpr, 'content', ElTexto], 120);
  end;
  // las homonimas: TFoo y Pinta de UHomoA
  var LA := Homonima('UHomoA').Split([#10]);
  var PasA := D + '\UHomoA.pas';
  var Decl := IndexStr('  TFoo = class', LA);
  var R := Llama('delphi_references', ['path', PasA, 'line', Decl, 'character', 3], 240);
  Check('R1 TFoo de UHomoA: nada de UHomoB entre las confirmadas', (Hits(R, 'confirmed') <> nil) and
    (Hits(R, 'confirmed', 'UHomoB.pas') = nil), UnoUOtro(Junta(Textos(R, 'confirmed', 'UHomoB.pas')), Copy(R, 1, 300)));
  var Cab := LosQue(Hits(R, 'confirmed', 'UHomoA.pas'), function(const H: TJson): Boolean
begin
  Result := (H.Debe('text').Txt.Trim = 'procedure TFoo.Pinta;');
end);
  Check('R2 ...y la cabecera procedure TFoo.Pinta; de UHomoA confirmada, SIN via (es la propia clase)', (Length(Cab) = 1) and
    not Cab[0].Trae('via'), UnoUOtro(Juntos(Cab), Junta(Textos(R, 'confirmed', 'UHomoA.pas'))));
  var Pinta := IndexStr('    procedure Pinta;', LA);
  R := Llama('delphi_references', ['path', PasA, 'line', Pinta, 'character', LA[Pinta].IndexOf('Pinta')], 240);
  Check('R3 Pinta de UHomoA: nada de UHomoB entre las confirmadas', (Hits(R, 'confirmed') <> nil) and
    (Hits(R, 'confirmed', 'UHomoB.pas') = nil), UnoUOtro(Junta(Textos(R, 'confirmed', 'UHomoB.pas')), Copy(R, 1, 300)));
  R := Llama('delphi_rename_symbol', ['path', PasA, 'line', Decl, 'character', 3, 'newname', 'TFoo2'], 240);
  var JLeido := J(R);
  // (en produccion: applicable=true y filesTouched=2, los TFoo de UHomoB entre los cambios. Son "parecidos" que resuelven a
  // OTRA definicion: no se escriben. Hasta la 1.37 negaban el rename (RENAME-017, la barrera del 25-ago-2026, que se queda
  // para lo que nadie sabe decir); desde la 1.38 el compilador dice que son otra clase (RENAME-046), el rename se deja y ellos
  // siguen listados)
  var Look := Aciertos(TJson.De(R), 'lookalikes');
  Check('R4 rename TFoo de UHomoA (preview): no escribe en UHomoB - sus TFoo son parecidos, el compilador dice que ' +
      'son otra clase (RENAME-046) y los cambios son de UN fichero', JLeido['applicable'].Si and
    Es(string.Join(' ', JLeido['warnings'].Textos), SN_RENAME_RESUELTOS_FMT) and
    not Alguno(Aciertos(TJson.De(R), 'changes'), function(const H: TJson): Boolean
    begin
      Result := H['path'].Txt.EndsWith('UHomoB.pas');
    end) and (JLeido['filesTouched'].Num = 1) and (Look <> nil) and Todos(Look, function(const H: TJson): Boolean
    begin
      Result := H['path'].Txt.EndsWith('UHomoB.pas');
    end), Dice([SoloEsos(JLeido, ['applicable', 'filesTouched', 'blockers']), Juntos(Look)]));
  // la sobrecarga
  var LO := SOBRECARGA.Split([#10]);
  var PasO := D + '\UOver.pas';
  var Ent := IndexStr('    procedure Sobre(A: Integer); overload;', LO);
  R := Llama('delphi_references', ['path', PasO, 'line', Ent, 'character', LO[Ent].IndexOf('Sobre')], 240);
  var Conf := Hits(R, 'confirmed');
  Check('O1 Sobre(Integer): ninguna confirmada via override (una sobrecarga no es un override)', (Conf <> nil) and
    not Alguno(Conf, function(const H: TJson): Boolean
begin
  Result := H['via'].Algo;
end), UnoUOtro(Junta(Cada(LosQue(Conf, function(const H: TJson): Boolean
begin
  Result := H['via'].Algo;
end), function(const H: TJson): string
begin
  Result := H.Debe('text').Txt.Trim;
end)), Copy(R, 1, 300)));
  var Rech := Textos(R, 'rejected');
  Check('O2 ...la sobrecarga Sobre(string): su cabecera y su llamada, rechazadas (no confirmadas)',
    MatchStr('Sobre(''x'');', Rech) and MatchStr('procedure TCosa.Sobre(const S: string);', Rech) and
    not MatchStr('Sobre(''x'');', Textos(R, 'confirmed')), Junta(Rech));
  Check('O3 control: Sobre(1) y la cabecera de Sobre(Integer), confirmadas', MatchStr('Sobre(1);', Textos(R, 'confirmed')) and
    MatchStr('procedure TCosa.Sobre(A: Integer);', Textos(R, 'confirmed')), Junta(Textos(R, 'confirmed')));
  // las dos jerarquias homonimas
  var LH := Jerarquia('UHier1').Split([#10]);
  var PasH := D + '\UHier1.pas';
  var Virt := IndexStr('    procedure Pinta; virtual;', LH);
  R := Llama('delphi_references', ['path', PasH, 'line', Virt, 'character', LH[Virt].IndexOf('Pinta')], 240);
  var De1 := PorSuTexto(Hits(R, 'confirmed', 'UHier1.pas'));
  Check('J1 control: la familia real de UHier1 (TDerH.Pinta y D.Pinta), via override',
    (De1['procedure TDerH.Pinta;']['via'].Txt = 'override') and (De1['D.Pinta;']['via'].Txt = 'override') and
    De1['procedure TBaseH.Pinta;'].Hay and not De1['procedure TBaseH.Pinta;'].Trae('via'), Junta(De1.Textos));
  Check('J2 nada de UHier2 (la jerarquia homonima, con las mismas lineas) entre las confirmadas',
    Hits(R, 'confirmed', 'UHier2.pas') = nil, Junta(Textos(R, 'confirmed', 'UHier2.pas')));
  // el texto de LSP-003: la linea 1-based de delphi_read en el parametro 0-based (el H5-01 de Hermes)
  R := Llama('delphi_rename_symbol', ['path', PasH, 'line', Virt + 1, 'character', LH[Virt].IndexOf('Pinta'), 'newname',
    'Pinta2'], 240);
  Check('J3 LSP-003 de rename dice que las lineas son 0-based aqui (N de un read es N-1), y no manda a delphi_read',
    Es(R, SR_REFS_NO_DEFINITION_FMT) and R.Contains('N-1') and not R.Contains('gives you line and column'), Copy(R, 1, 400));
end;

initialization
  Apunta('referencias_familia_1192', 'references y rename: el parentesco lo verifica el motor (R1 de la 1.19.2)',
    TReferenciasFamilia1192);

end.
