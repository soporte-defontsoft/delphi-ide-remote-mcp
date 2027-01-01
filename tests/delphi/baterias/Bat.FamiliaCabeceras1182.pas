unit Bat.FamiliaCabeceras1182;

{ Punto 6 de la 1.18.2 (rondas de la 1.18.1: "via override en cabeceras de
  metodos, familyNote enganoso"; MEDIDO en produccion el 14-oct): references de
  TBase.Q marca con via:"override" las CABECERAS de TDer.Q - su declaracion
  'procedure Q; override;' y su implementacion 'procedure TDer.Q;' - igual que
  la llamada D.Q, y LSP-012 dice de todas que son llamadas ("counted as its uses
  on purpose: a call through a variable of the child class..."). Ahora las
  cabeceras de un pariente llevan header:true, y la nota distingue.

    F1 la declaracion y la implementacion de TDer.Q: via override y header:true
       (ROJO en produccion)
    F2 la llamada D.Q: via override SIN header
    F3 control: lo de TBase (sus cabeceras y B.Q) sigue confirmado sin via

  Y "un metodo &Begin y una clase generica, verificar contra el motor" (MEDIDO
  en produccion el 14-oct): el generico va bien; con &Begin cada 'begin' del
  proyecto - la PALABRA reservada - salia candidato sin verificar, y la llamada
  C.&Begin queda sin verificar porque el MOTOR no la resuelve (null; la cabecera
  si): eso es honrado y se queda.
    G1 references de &Begin: ninguna linea 'begin' entre lo encontrado (ROJO en
       produccion: 7)
    G2 sus dos cabeceras, confirmadas
    G3 control: el metodo de la clase generica, 4 confirmadas

  Y un metodo DE CLASE (M2 del revisor de cierre, medido): el lector de cabeceras
  (ColumnaDelNombreDeRutina) no admitia 'class' delante, y las cabeceras de
  TDer.Q salian como llamadas:
    H1 references de TBase.Q (class procedure): las cabeceras de TDer.Q con
       header:true (ROJO en produccion)
    H2 la llamada TDer.Q: via override sin header

  De tests\python\test_familia_cabeceras_1182.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  UNIDAD = '''
    unit UFamilia;

    interface

    type
      TBase = class
      public
        procedure Q; virtual;
      end;

      TDer = class(TBase)
      public
        procedure Q; override;
      end;

    procedure Usa;

    implementation

    procedure TBase.Q;
    begin
    end;

    procedure TDer.Q;
    begin
      inherited;
    end;

    procedure Usa;
    var
      B: TBase;
      D: TDer;
    begin
      B := TBase.Create;
      D := TDer.Create;
      B.Q;
      D.Q;
      B.Free;
      D.Free;
    end;

    end.

    ''';
  ESCAPADOS = '''
    unit UEscapados;

    interface

    type
      TCosa = class
      public
        procedure &Begin;
      end;

      TLista<T> = class
      public
        procedure Agrega(const A: T);
      end;

    procedure Usa;

    implementation

    procedure TCosa.&Begin;
    begin
    end;

    procedure TLista<T>.Agrega(const A: T);
    begin
    end;

    procedure Usa;
    var
      C: TCosa;
      L: TLista<Integer>;
    begin
      C := TCosa.Create;
      C.&Begin;
      L := TLista<Integer>.Create;
      L.Agrega(1);
      L.Agrega(2);
      C.Free;
      L.Free;
    end;

    end.

    ''';
  CLASE = '''
    unit UClase;

    interface

    type
      TBaseC = class
      public
        class procedure Q; virtual;
      end;

      TDerC = class(TBaseC)
      public
        class procedure Q; override;
      end;

    procedure UsaC;

    implementation

    class procedure TBaseC.Q;
    begin
    end;

    class procedure TDerC.Q;
    begin
      inherited;
    end;

    procedure UsaC;
    begin
      TBaseC.Q;
      TDerC.Q;
    end;

    end.

    ''';

type
  TFamiliaCabeceras1182 = class(TPrueba)
  strict private
    function Hits(const R: string): TJson;
  public
    procedure Mide; override;
  end;

function TFamiliaCabeceras1182.Hits(const R: string): TJson;
var
  J: TJson;
begin
  try
    J := TJson.Cargado(R);
  except
    Exit(TJson.De('{}'));
  end;
  var Sale := TJSONObject.Create;
  for var D in J['confirmed'].Lista do
  begin
    for var F in D['files'].Lista do
    begin
      for var H in F['hits'].Lista do
      begin
        // la misma linea dos veces: vale la ultima
        Sale.RemovePair(H.Debe('line0').Txt).Free;
        Sale.AddPair(H.Debe('line0').Txt, TJSONObject.ParseJSONValue(H.Txt));
      end;
    end;
  end;
  Result := TJson.De(Sale.ToJSON);
  Sale.Free;
end;

procedure TFamiliaCabeceras1182.Mide;
begin
  var LC := CLASE.Split([#10]);
  Arranca([], 300);
  var D := Jaula + '\P';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UFamilia', 'project', D + '\P.dpr', 'content', UNIDAD], 120);
  var Pas := D + '\UFamilia.pas';
  var R := Llama('delphi_references', ['path', Pas, 'line', 7, 'character', 14], 240);
  var H := Hits(R);
  Check('F1 las cabeceras de TDer.Q (declaracion e implementacion): via override y header:true',
    Todos([IntToStr(12), IntToStr(23)], function(const N: string): Boolean
begin
  Result := (H[N]['via'].Txt = 'override') and H[N]['header'].Si;
end), Copy(R, 1, 600));
  Check('F2 la llamada D.Q: via override sin header', (H[IntToStr(36)]['via'].Txt = 'override') and
    not H[IntToStr(36)].Trae('header'), H[IntToStr(36)].Txt);
  Check('F3 control: las de TBase y B.Q, confirmadas sin via',
    Todos([IntToStr(7), IntToStr(19), IntToStr(35)], function(const N: string): Boolean
begin
  Result := H.Trae(N) and not H.Debe(N).Trae('via');
end), Junta(Ordena(H.Textos)));
  Llama('delphi_create', ['kind', 'unit', 'name', 'UEscapados', 'project', D + '\P.dpr', 'content', ESCAPADOS], 120);
  Pas := D + '\UEscapados.pas';
  R := Llama('delphi_references', ['path', Pas, 'line', 7, 'character', 15], 240);
  var Textos: TArray<string> := nil;
  try
    var J := TJson.Cargado(R);
    for var Grupo in ['confirmed', 'unverified'] do
    begin
      for var Dd in J[Grupo].Lista do
      begin
        for var F in Dd['files'].Lista do
        begin
          for var X in F['hits'].Lista do
            Textos := Textos + [X.Debe('text').Txt.Trim];
        end;
      end;
    end;
  except
  end;
  Check('G1 references de &Begin: ninguna linea begin (la palabra) entre lo encontrado', (Textos <> nil) and
    not Alguno(Textos, function(const T: string): Boolean
begin
  Result := (T.ToLower = 'begin');
end), Junta(Textos));
  H := Hits(R);
  Check('G2 las dos cabeceras de &Begin, confirmadas', H.Trae(IntToStr(7)) and H.Trae(IntToStr(19)), Junta(Ordena(H.Textos)));
  R := Llama('delphi_references', ['path', Pas, 'line', 12, 'character', 15], 240);
  Check('G3 control: el metodo de la clase generica, 4 confirmadas', Length(Hits(R).Textos) = 4, Junta(Ordena(Hits(R).Textos)));
  Llama('delphi_create', ['kind', 'unit', 'name', 'UClase', 'project', D + '\P.dpr', 'content', CLASE], 120);
  Pas := D + '\UClase.pas';
  var Decl := IndexStr('    class procedure Q; virtual;', LC);
  R := Llama('delphi_references', ['path', Pas, 'line', Decl, 'character', LC[Decl].IndexOf('Q')], 240);
  H := Hits(R);
  var Cabeceras: TArray<string> := [IntToStr(IndexStr('    class procedure Q; override;', LC)),
    IntToStr(IndexStr('class procedure TDerC.Q;', LC))];
  Check('H1 las cabeceras de un metodo de CLASE del hijo: via override y header:true',
    Todos(Cabeceras, function(const N: string): Boolean
begin
  Result := (H[N]['via'].Txt = 'override') and H[N]['header'].Si;
end), Copy(R, 1, 700));
  var Llamada := IndexStr('  TDerC.Q;', LC);
  Check('H2 la llamada TDerC.Q: via override sin header', (H[IntToStr(Llamada)]['via'].Txt = 'override') and
    not H[IntToStr(Llamada)].Trae('header'), H[IntToStr(Llamada)].Txt);
end;

initialization
  Apunta('familia_cabeceras_1182', 'references: las cabeceras de la familia 1182 (punto 6)', TFamiliaCabeceras1182);

end.
