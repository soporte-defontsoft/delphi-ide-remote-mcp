unit Bat.Textos1231;

{ Textos que llevaban al sitio equivocado o callaban el camino (1.23.1: V146 y la seccion K).

  Cada uno se compara con SU texto del catalogo (Lsp.Texts), que contra el build anterior no esta.

    X1 V146 EDIT-019 (un rango que toma el fichero entero) dice tambien como REEMPLAZAR, no solo como
       borrar
    X1b (Hermes, completo de la 1.29) un ancla de BLOQUE con todas las lineas del fichero se niega como el
       rango (EDIT-019) en delphi_edit (edits y old) y delphi_textedit, y nada se escribe
    X2 V133 GIT-038 de command=branch con create/name dice como se crea una rama (switch create=true)
    X3 V138 la descripcion de delphi_completion dice que reubica la columna tras el punto (LSP-027)
    X4 V139 delphi_move copy=true de un fichero con extension a un dest sin ella: MOVE-025 (dest es la
       ruta final; si querias una carpeta, ...)
    X5 V140 una unidad virtual que no se sirve (srvq:) con la misma cola bajo una que si: CFG-006 y
       READ-011 con la buena
    X6 V182 el parametro character de delphi_signature dice lo que su descripcion: DENTRO de los
       parentesis de la llamada (ROJA contra b48699c: el generico de posicion, "inside the identifier",
       y ahi el motor no contesta)
  (V132a, el alcance de RENAME-021, en test_rename.)

  De tests\python\test_textos_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TTextos1231 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TTextos1231.Mide;
begin
  Arranca;
  var Pas := Jaula + '\UTres.pas';
  Escribe(Pas, 'unit UTres;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  var R := Llama('delphi_edit', ['path', Pas, 'old', 'unit UTres;', 'toline', 4, 'new', 'unit UOtra;']);
  Check('X1 EDIT-019 dice tambien como reemplazar (V146)', Es(R, SR_RANGE_WHOLE_FMT) and
    R.Contains(Format(SR_RANGE_WHOLE_FMT, [SF_RANGO_TODO, 4])), Copy(R, 1, 500));
  // X1b (Hermes, completo de la 1.29): un ancla de BLOQUE con TODAS las lineas era la puerta de al lado del rango: reescribia
  // el fichero entero. Se niega como el rango (EDIT-019), en las dos tools que la toman, y nada se escribe. ROJO contra
  // 0b408580
  var Original := Crudo(Pas);
  var Txt := Jaula + '\Tres.txt';
  Escribe(Txt, 'uno'#13#10'dos'#13#10'tres'#13#10);
  var OriginalTxt := Crudo(Txt);
  var TodoPAS := '''
    unit UTres;
    interface
    implementation
    end.
    ''';
  // (delphi_changeset no toma anclas de bloque: su old es UNA linea)
  var LosNombre1: TArray<string> := ['delphi_edit edits', 'delphi_edit old', 'delphi_textedit edits'];
  var LosTool1: TArray<string> := ['delphi_edit', 'delphi_edit', 'delphi_textedit'];
  var LosArgs1: TArray<TJson> := [Dic(['path', Pas, 'edits', Lista([Obj(['old', TodoPAS, 'new', 'unit UOtra;'#10'end.'])])]),
    Dic(['path', Pas, 'old', TodoPAS, 'new', 'unit UOtra;'#10'end.']),
    Dic(['path', Txt, 'edits', Lista([Obj(['old', 'uno'#10'dos'#10'tres', 'new', 'x'])])])];
  var LosFichero1: TArray<string> := [Pas, Pas, Txt];
  var LosAntes1: TArray<string> := [Original, Original, OriginalTxt];
  for var N1 := 0 to 2 do
  begin
    var Nombre := LosNombre1[N1];
    var Tool := LosTool1[N1];
    var Args := LosArgs1[N1];
    var Fichero := LosFichero1[N1];
    var Antes := LosAntes1[N1];
    R := Llama(Tool, Con(Args, []));
    Check(Format('X1b %s con un bloque de todas las lineas: EDIT-019 y nada escrito', [Nombre]), Es(R, SR_RANGE_WHOLE_FMT) and
      R.Contains(Format(SR_RANGE_WHOLE_FMT, [SF_BLOQUE_TODO, (if (Fichero = Pas) then 4 else 3)])) and
      (Crudo(Fichero) = Antes), Copy(R, 1, 500));
  end;
  var ElRepo := Jaula + '\repo';
  CreaCarpeta(ElRepo);
  Haz(['git', 'init', '-q', ElRepo]);
  R := Llama('delphi_git', ['command', 'branch', 'repo', ElRepo, 'create', True, 'name', 'prueba1']);
  Check('X2 GIT-038 de branch con create/name dice como se crea una rama (V133)', Es(R, SR_GIT_NO_VA_CON_COMANDO_FMT) and
    R.Contains(SF_GIT_RAMA_NUEVA.Trim), Copy(R, 1, 500));
  R := Llama('delphi_git', ['command', 'log', 'repo', ElRepo, 'name', 'x']);
  Check('X2 ...y no en otro comando', Es(R, SR_GIT_NO_VA_CON_COMANDO_FMT) and not R.Contains(SF_GIT_RAMA_NUEVA.Trim),
    Copy(R, 1, 300));
  var M := TJson.De(Srv.Entera('tools/list', Obj([])));
  var Desc := Primero(M.Debe('result').Debe('tools').Lista, function(const T: TJson): Boolean
begin
  Result := (T.Debe('name').Txt = 'delphi_completion');
end)['description'];
  Check('X3 la descripcion de delphi_completion es la del catalogo, con la columna reubicada (V138)',
    Desc.Trae(SD_LSP_COMPLETION) and Desc.Trae(Etiqueta(SN_COMPLETION_SNAPPED_FMT)), Desc.Txt);
  var Sig := Primero(M.Debe('result').Debe('tools').Lista, function(const T: TJson): Boolean
begin
  Result := (T.Debe('name').Txt = 'delphi_signature');
end);
  var Car := Sig['inputSchema']['properties']['character']['description'];
  Check('X6 el character de delphi_signature es el suyo: DENTRO de los parentesis, como su descripcion (V182)',
    (Car.Txt = SP_LSP_SIGNATURE_CHARACTER) and Sig['description'].Trae('parentheses'), Car.Txt);
  var Fmx := Jaula + '\UMain.fmx';
  Escribe(Fmx, 'object F: TForm'#13#10'end'#13#10);
  R := Llama('delphi_move', ['path', Fmx, 'dest', Jaula + '\copias', 'copy', True]);
  Check('X4 un fichero con extension a un dest sin ella: MOVE-025 (V139)', Es(R, SN_MOVE_DESTINO_SIN_EXTENSION_FMT) and
    R.Contains('UMain.fmx'), Copy(R, 1, 400));
  R := Llama('delphi_move', ['path', Fmx, 'dest', Jaula + '\otra.fmx', 'copy', True]);
  // sobre la copia que OCURRIO: una negativa tampoco traia MOVE-025 (revisor de baterias de la 1.27)
  Check('X4 ...y no con un dest con extension', not Fallo(R) and TFile.Exists(Jaula + '\otra.fmx') and
    not Es(R, SN_MOVE_DESTINO_SIN_EXTENSION_FMT), Copy(R, 1, 300));
  // la misma cola bajo una unidad que no se sirve (q no es la del sandbox de las baterias)
  var Letra := Copy(ExtractFileDrive(Jaula), 1, 1).ToLower;
  Exige(Letra <> 'q', Letra);
  var Falsa := 'srvq:' + Pas.Substring(2);
  R := Llama('delphi_read', ['path', Falsa]);
  Check('X5 una unidad que no se sirve: CFG-006 y READ-011 con la misma ruta bajo la buena (V140)',
    Es(R, SR_UNIT_UNKNOWN_FMT) and Es(R, SN_READ_OTRA_UNIDAD_FMT) and R.Contains(Format('srv%s:', [Letra])), Copy(R, 1, 500));
end;

initialization
  Apunta('textos_1231', 'textos 1.23.1 (V146, V133, V138, V139, V140, V182)', TTextos1231);

end.
