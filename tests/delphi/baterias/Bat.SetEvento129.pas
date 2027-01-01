unit Bat.SetEvento129;

{ 1.29 (C7): delphi_designer set On<Evento>=<metodo> enlaza un evento a su manejador, por EL juez que comparte con
  check-binding (Lsp.DesignerBinding.FalloDeManejador): el primer metodo PUBLICADO de ese nombre en la cadena de la
  clase del form (como lo busca el cargador, MethodAddress), de instancia y con la FORMA de la firma del tipo del evento
  (hecho F de las tablas: palabra, cuantos parametros, modo de cada uno, array abierto, resultado; los nombres de los
  tipos no se juzgan: TKeyEvent de FMX declara WideChar y el IDE escribe Char). nil quita la linea. Hasta la 1.28 set
  negaba todo evento (DSGN-088) y el agente escribia la linea a mano; la medida de la demanda, en la fila C7 del vault.

    E1 VCL: OnClick=Boton1Click (publicado, procedure(TObject)) se escribe sin comillas en el bloque del boton.
       ROJO contra 166bea8b (DSGN-088 siempre: 14 de 31 en rojo, todo lo que no es un fixture)
    E2 ...y check-binding dice clean
    E3 un metodo que no existe: DSGN-088 con SF_MANEJADOR_NO_ESTA_FMT, nada escrito
    E4 uno privado: DSGN-088 con SF_MANEJADOR_NO_PUBLICADO_FMT
    E5 uno con otra forma (procedure(TObject; Integer)): DSGN-088 con las dos firmas legibles
    E6 uno de clase: DSGN-088 con SF_MANEJADOR_DE_CLASE_FMT
    E7 un valor que no es un nombre ('Boton1Click' entre comillas): SF_MANEJADOR_NO_ES_NOMBRE_FMT
    E8 otro evento con var (OnKeyPress = procedure(TObject; var Char)): enlazado
    E9 nil quita la linea (removed)
    E10 check-binding: una linea escrita a mano a un manejador con otra forma -> eventsWithOtherSignature.
        ROJO contra c166 (no habia esa lista)
    E11 ...y el lint la dice (DesignerBindingWarnings)
    E12 la clase sigue en una base de OTRA unidad: un metodo que no esta aqui, SF_MANEJADOR_FUERA_FMT
    F1 FMX: OnKeyDown=Edicion1KeyDown con var KeyChar: Char contra el WideChar de TKeyEvent: enlazado (la forma).
       ROJO contra c166
    F2 FMX: uno de OnClick en OnKeyDown: DSGN-088 con la firma del evento (var WideChar). La tabla FMX lee
       tambien editores VCL: con el tipo de evento por su nombre pelado, los dos TKeyEvent eran uno con dos firmas
       y no se juzgaba (generacion 20: por su identidad con la unidad)
    F3 prop de un evento dice la firma de su manejador (signature)

  De tests\python\test_set_evento_129.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSetEvento129 = class(TPrueba)
  strict private
    function Proyecto(const Nombre: string; const Kind: string): string;
    function BytesDe(const Ruta: string): string;
    function Dsg(const Kw: array of const): string;
    function ClaseDelForm(const Pas: string): string;
    procedure Metodo(const Pas: string; const Codigo: string; const Visibilidad: string = 'published');
    function Dijo(const T: string; const Nombre: string): Boolean;
    function Bloque(const Form: string; const Nombre: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSetEvento129.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TSetEvento129.Proyecto(const Nombre: string; const Kind: string): string;
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Kind, 'name', 'App', 'dir', D]);
  Check(Format('fixture: %s (%s)', [Nombre, Kind]), not Fallo(R), Copy(R, 1, 200));
  Result := D;
end;

function TSetEvento129.BytesDe(const Ruta: string): string;
begin
  Result := Crudo(Ruta);
end;

function TSetEvento129.Dsg(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

function TSetEvento129.ClaseDelForm(const Pas: string): string;
begin
  var M := TRegEx.Match(TalCual(Pas), '\b(T\w+)\s*=\s*class\(TForm\)');
  if M.Success then
    Result := M.Groups[1].Value
  else
    Result := '?';
end;

procedure TSetEvento129.Metodo(const Pas: string; const Codigo: string; const Visibilidad: string = 'published');
begin
  var R := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', ClaseDelForm(Pas), 'visibility', Visibilidad,
    'code', Codigo]);
  Check(Format('fixture: metodo %s (%s)', [Codigo.Split(['('])[0], Visibilidad]), not Fallo(R), Copy(R, 1, 300));
end;

{ El motivo del juez (un SF_ sin etiqueta), por su formato. }
function TSetEvento129.Dijo(const T: string; const Nombre: string): Boolean;
begin
  Result := TRegEx.Match(T, PatronDeFormato(Nombre), [roSingleLine]).Success;
end;

{ Las lineas del bloque del componente NOMBRE, hasta su end. }
function TSetEvento129.Bloque(const Form: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(TalCual(Form));
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    if TRegEx.Match(L, '\A' + Format('\s*object %s:', [Nombre])).Success then
    begin
      var Sangria := Length(L) - Length(L.TrimLeft);
      for var J := I + 1 to Length(LasLineas) - 1 do
      begin
        if (LasLineas[J].Trim = 'end') and (Length(LasLineas[J]) - Length(LasLineas[J].TrimLeft) = Sangria) then
          Exit(Tajada(LasLineas, I, J + 1));
      end;
    end;
  end;
  Result := nil;
end;

procedure TSetEvento129.Mide;
var
  R: string;
begin
  Arranca([], 600);
  // VCL
  var V := Proyecto('Vcl', 'project-vcl');
  var DFM := V + '\UMain.dfm';
  var PAS_2 := V + '\UMain.pas';
  var Filas1: TArray<TArray<string>> := [
    ['TButton', 'Boton1'],
    ['TEdit', 'Edicion1']];
  for var Fila in Filas1 do
  begin
    var Clase := Fila[0];
    var Nombre := Fila[1];
    R := Dsg(['command', 'insert', 'path', DFM, 'classname', Clase, 'component', Nombre]);
    Check(Format('fixture: insert %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  end;
  Metodo(PAS_2, 'procedure Boton1Click(Sender: TObject);'#10'begin'#10'end;');
  Metodo(PAS_2, 'procedure Oculto(Sender: TObject);'#10'begin'#10'end;', 'private');
  Metodo(PAS_2, 'procedure OtraForma(Sender: TObject; X: Integer);'#10'begin'#10'end;');
  Metodo(PAS_2, 'class procedure DeClase(Sender: TObject);'#10'begin'#10'end;');
  Metodo(PAS_2, 'procedure Edicion1KeyPress(Sender: TObject; var Key: Char);'#10'begin'#10'end;');
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Boton1', 'prop', 'OnClick', 'value', 'Boton1Click']);
  Check('E1 VCL: OnClick=Boton1Click enlazado, sin comillas, en el bloque del boton. ROJO contra c166', not Fallo(R) and
    MatchStr('OnClick = Boton1Click', Cada(Bloque(DFM, 'Boton1'), function(L: string): string
begin
  Result := L.Trim;
end)), Copy(R, 1, 400));
  R := Dsg(['command', 'check-binding', 'path', DFM]);
  Check('E2 ...y check-binding dice clean', TJson.De(R)['clean'].Si, Copy(R, 1, 600));
  var Antes := BytesDe(DFM);
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Boton1', 'prop', 'OnClick', 'value', 'NoExiste']);
  Check('E3 un metodo que no existe: DSGN-088 (no esta declarado), nada escrito', Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and
    Dijo(R, SF_MANEJADOR_NO_ESTA_FMT) and (BytesDe(DFM) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Boton1', 'prop', 'OnClick', 'value', 'Oculto']);
  Check('E4 uno privado: DSGN-088 (no publicado), nada escrito', Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and
    Dijo(R, SF_MANEJADOR_NO_PUBLICADO_FMT) and (BytesDe(DFM) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Boton1', 'prop', 'OnClick', 'value', 'OtraForma']);
  Check('E5 uno con otra forma: DSGN-088 con las dos firmas legibles, nada escrito', Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and
    Dijo(R, SF_MANEJADOR_OTRA_FIRMA_FMT) and R.Contains('procedure(TObject; Integer)') and
    R.Contains('procedure(TObject)') and (BytesDe(DFM) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Boton1', 'prop', 'OnClick', 'value', 'DeClase']);
  Check('E6 uno de clase: DSGN-088 (de clase), nada escrito', Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and
    Dijo(R, SF_MANEJADOR_DE_CLASE_FMT) and (BytesDe(DFM) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Boton1', 'prop', 'OnClick', 'value', '''Boton1Click''']);
  Check('E7 un valor que no es un nombre: DSGN-088 (no es el nombre de un metodo), nada escrito',
    Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and Dijo(R, SF_MANEJADOR_NO_ES_NOMBRE_FMT) and (BytesDe(DFM) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Edicion1', 'prop', 'OnKeyPress', 'value', 'Edicion1KeyPress']);
  Check('E8 OnKeyPress (procedure(TObject; var Char)): enlazado', not Fallo(R) and
    MatchStr('OnKeyPress = Edicion1KeyPress', Cada(Bloque(DFM, 'Edicion1'), function(L: string): string
begin
  Result := L.Trim;
end)), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Boton1', 'prop', 'OnClick', 'value', 'nil']);
  Check('E9 nil quita la linea (removed)', not Fallo(R) and TJson.De(R)['removed'].Si and
    not Alguno(Bloque(DFM, 'Boton1'), function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('OnClick');
end), Copy(R, 1, 400));
  // a mano, como lo dejaria un agente con delphi_edit: el boton a un manejador de otra forma
  var ElTexto := TalCual(DFM);
  var Nuevo := TRegEx.Create('(\r?\n(\s+)object Boton1: TButton\r?\n)').Replace(ElTexto, '$1$2  OnClick = OtraForma'#13#10, 1);
  EscribeCrudo(DFM, IfThen(Crudo(DFM).StartsWith(#$EF#$BB#$BF), #$EF#$BB#$BF, '') + AUtf8(Nuevo));
  Check('fixture: la linea a mano', Nuevo <> ElTexto);
  R := Dsg(['command', 'check-binding', 'path', DFM]);
  var J := TJson.De(R);
  var Otras := J['eventsWithOtherSignature'];
  Check('E10 check-binding: eventsWithOtherSignature con el de otra forma, clean false. ROJO contra c166',
    J['clean'].No and (Length(Otras.Lista) = 1) and Otras.Debe('[0]').Trae('OtraForma') and
    Dijo(Otras.Debe('[0]').Txt, SF_DSGN_OTRA_FIRMA_FMT), Copy(R, 1, 800));
  R := Dsg(['command', 'lint', 'path', DFM]);
  Check('E11 ...y el lint lo dice', R.Contains('OtraForma') and Dijo(R, SF_MANEJADOR_OTRA_FIRMA_FMT), Copy(R, 1, 800));
  // la clase del form desciende de una base de OTRA unidad (que el .pas no declara)
  var O := Proyecto('VclHeredado', 'project-vcl');
  var Odfm := O + '\UMain.dfm';
  var Opas := O + '\UMain.pas';
  R := Dsg(['command', 'insert', 'path', Odfm, 'classname', 'TButton', 'component', 'Boton1']);
  Check('fixture: insert en el heredado', not Fallo(R), Copy(R, 1, 200));
  ElTexto := TalCual(Opas);
  Nuevo := TRegEx.Create('= class\(TForm\)').Replace(ElTexto, '= class(TBaseDeOtraUnidad)', 1);
  EscribeCrudo(Opas, IfThen(Crudo(Opas).StartsWith(#$EF#$BB#$BF), #$EF#$BB#$BF, '') + AUtf8(Nuevo));
  Check('fixture: la base de otra unidad', Nuevo <> ElTexto);
  R := Dsg(['command', 'set', 'path', Odfm, 'component', 'Boton1', 'prop', 'OnClick', 'value', 'EnLaBase']);
  Check('E12 la cadena sale a una base de otra unidad: DSGN-088 (no se ve alli)', Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and
    Dijo(R, SF_MANEJADOR_FUERA_FMT) and R.Contains('TBaseDeOtraUnidad'), Copy(R, 1, 400));
  // FMX
  var F := Proyecto('Fmx', 'project-fmx');
  var FMX := F + '\UMain.fmx';
  var Fpas := F + '\UMain.pas';
  R := Dsg(['command', 'insert', 'path', FMX, 'classname', 'TEdit', 'component', 'Edicion1']);
  Check('fixture: insert FMX', not Fallo(R), Copy(R, 1, 200));
  Metodo(Fpas, 'procedure Edicion1KeyDown(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: ' +
      'TShiftState);'#10'begin'#10'end;');
  Metodo(Fpas, 'procedure Edicion1Click(Sender: TObject);'#10'begin'#10'end;');
  R := Dsg(['command', 'set', 'path', FMX, 'component', 'Edicion1', 'prop', 'OnKeyDown', 'value', 'Edicion1KeyDown']);
  Check('F1 FMX: OnKeyDown con var KeyChar: Char (TKeyEvent dice WideChar): enlazado. ROJO contra c166', not Fallo(R) and
    MatchStr('OnKeyDown = Edicion1KeyDown', Cada(Bloque(FMX, 'Edicion1'), function(L: string): string
begin
  Result := L.Trim;
end)), Copy(R, 1, 400));
  Antes := BytesDe(FMX);
  R := Dsg(['command', 'set', 'path', FMX, 'component', 'Edicion1', 'prop', 'OnKeyDown', 'value', 'Edicion1Click']);
  Check('F2 FMX: uno de OnClick en OnKeyDown: DSGN-088 con la firma del evento, nada escrito',
    Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and Dijo(R, SF_MANEJADOR_OTRA_FIRMA_FMT) and R.Contains('var WideChar') and
    (BytesDe(FMX) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'prop', 'classname', 'TEdit', 'framework', 'fmx', 'prop', 'OnKeyDown']);
  Check('F3 prop de un evento: la firma de su manejador',
    TJson.De(R)['signature'].Txt = 'procedure(TObject; var Word; var WideChar; TShiftState)', Copy(R, 1, 400));
end;

initialization
  Apunta('set_evento_129', 'set de un evento 1.29 (C7)', TSetEvento129);

end.
