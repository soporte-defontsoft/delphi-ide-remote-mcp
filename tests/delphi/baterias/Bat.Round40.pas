unit Bat.Round40;

{ E2E battery: la letra de unidad real se escapaba por el CREADO.

  El enmascarador de salida (MaskDriveText, montado como ResultFilter UNICO en
  Lsp.Host) exime a seis tools enteras -delphi_read, delphi_search, delphi_edit,
  delphi_textedit, vault_read, vault_search- y con razon: su respuesta es
  contenido LITERAL del disco, y un ancla enmascarada no casa con el fichero.

  Pero la exencion es por TOOL, no por TROZO. delphi_textedit componia su propia
  ruta en el "CREADO %s" -la unica linea de su respuesta que NO es eco- y salia
  con la letra real del servidor. Su gemelo delphi_edit no lo hacia: imprime el
  nombre del fichero. Asi derivan dos gemelos, y el comentario de la exencion
  afirmaba de los dos que "sus ecos de exito no llevan rutas absolutas".

  Mide las DOS direcciones, que es lo que la hace util:

    L1..L3  nada de lo que COMPONE el servidor lleva la letra real
    L4..L6  ...y nada de lo que COPIA del disco viene enmascarado

  De tests\python\test_round40.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOK = 'r40';

type
  TRound40 = class(TPrueba)
  strict private
    Drive: string;
    function SinLetraReal(const ElTexto: string): Boolean;
  public
    procedure Mide; override;
  end;

{ La letra real del servidor no puede salir. Se mira la forma completa (letra + dos puntos + separador), que es lo que el enmascarador reconoce: buscar 'C:' a secas daria falso positivo con cualquier otra cosa. Por EL lector de la casa (revisor de baterias, 18-oct-2026: el de aqui solo veia la letra en MAYUSCULA). }
function TRound40.SinLetraReal(const ElTexto: string): Boolean;
begin
  Result := (FugaDeLetra(ElTexto, [Drive]) = nil);
end;

procedure TRound40.Mide;
var
  Hits: TArray<TJson>;
begin
  // mc.carpeta ya vacia aunque haya ficheros de solo lectura
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  // La letra REAL donde vive la jaula (la temp de la maquina), y su forma virtual. No se dan por supuestas: la temp puede no
  // estar en C:. 'C:'
  Drive := (ExtractFileDrive(Jaula)).ToUpper;
  // 'srvc:'
  var Virt := Virtual(Drive);
  // Una ruta ABSOLUTA dentro del CONTENIDO de un fichero. No es de este servidor: es texto del fichero, y tiene que viajar
  // intacto para que sirva de ancla. El enmascarador tapa CUALQUIER letra, no solo las servidas, asi que si alguien enmascara
  // de mas esto se ve aqui. La ruta del contenido usa OTRA letra: L7 vigila la de la jaula.
  var Ruta := IfThen((Drive <> 'D:'), 'D:', 'C:') + '\Proyectos\Cliente\datos.ini';
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R40]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  // espera a que ESCUCHE (antes un sleep fijo de 3 s)
  ArrancaHttp(Port, nil);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  Cliente(Port, TOK, 180, 'r40');
  var Nuevo := Jaula + '\nuevo.txt';
  // L1
  var A := Llama('delphi_textedit', ['path', Nuevo, 'create', True, 'content', 'alfa'#10'beta'#10]);
  Check('L1 el CREADO de delphi_textedit no saca la letra real', SinLetraReal(A), Copy(A, 1, 200));
  Check('L1b ...y dice la ruta como unidad virtual, que es la usable', A.Contains(Virt), Copy(A, 1, 200));
  // L2 El gemelo. Nunca fallo -imprime el nombre del fichero-, y por eso mismo se mide: es el que demuestra que la pareja iba
  // descuadrada. (era delphi_edit createunit, que salio en la 1.28: hoy la unit suelta de delphi_create, que tambien dice la
  // ruta del fichero creado)
  var B := Llama('delphi_create', ['kind', 'unit', 'name', 'UNueva', 'dir', Jaula]);
  // que la creacion OCURRIO: un create que fallaba tampoco traia la letra real (revisor de baterias, 18-oct-2026)
  Check('L2 el CREATED de una unit tampoco', Abre(B, SN_CREATE_UNIT_SUELTA_FMT) and TFile.Exists(Jaula + '\UNueva.pas') and
    SinLetraReal(B), Copy(B, 1, 200));
  // L3 La negativa ya se enmascaraba (empieza por RECHAZADO, que la exencion excluye). Se fija aqui para que el arreglo no la
  // rompa.
  var C := Llama('delphi_textedit', ['path', Nuevo, 'create', True, 'content', 'choque']);
  Check('L3 y la negativa de "ya existe" sigue enmascarada', SinLetraReal(C) and Rechazado(C) and
    Es(C, SR_TEXT_YA_EXISTE_NUNCA_SOBREESCRIBE_FMT), Copy(C, 1, 200));
  // L4
  var Pas := Jaula + '\UPath.pas';
  EscribeDos(Pas, Format('unit UPath;'#10#10'interface'#10#10'const'#10'  RUTA = ''%s'';'#10#10'implementation'#10#10'end.'#10,
    [Ruta]));
  var R := Llama('delphi_read', ['path', Pas]);
  Check('L4 delphi_read devuelve una ruta del CONTENIDO intacta', R.Contains(Ruta), Copy(R, 1, 240));
  // L5
  var E := Llama('delphi_edit', ['path', Pas, 'old', Format('  RUTA = ''%s'';', [Ruta]), 'new',
    Format('  RUTA_INI = ''%s'';', [Ruta])]);
  Check('L5 el eco de delphi_edit es literal: no enmascara el contenido', E.Contains(Ruta), Copy(E, 1, 240));
  var T := Llama('delphi_textedit', ['path', Nuevo, 'old', 'beta', 'new', Format('beta %s', [Ruta])]);
  Check('L5b ...y el de delphi_textedit igual', T.Contains(Ruta), Copy(T, 1, 240));
  // L7 El OTRO emisor de la misma tool: el "copia=" dice donde quedo la copia de seguridad, y esa ruta la compone el servidor.
  // Se escapo del primer barrido -se busco el identificador y no el FORMATO- y lo canto la propia tool cortando un release. La
  // ruta de la copia vive en la jaula, asi que lleva la letra REAL: es exactamente lo que se mira aqui.
  Check('L7 el "copia=" del eco de delphi_edit tampoco saca la letra real', SinLetraReal(E), Copy(E, 1, 300));
  // sin el 'or already existed' (SF_EDIT_COPIA_YA_EXISTIA, la copia del dia que ya estaba): esa rama no lleva ruta, y
  // UPath.pas se edita aqui por primera vez, asi que su copia es nueva y la ruta TIENE que salir; con el or, L7 y L7b pasaban
  // sin ruta (revisor de baterias de la 1.27)
  Check('L7b ...y sigue diciendo DONDE quedo la copia', E.Contains('backup=') and E.Contains(Virt), Copy(E, 1, 300));
  // L8 El nombrador, por los dos lados. La lista de unidades validas de una negativa la compone PathAnomaly; las rutas de las
  // respuestas las compone MaskDriveText. Eran CUATRO escrituras a mano de la misma forma y tienen que decir lo mismo: si un
  // dia una baja la letra de otra manera, aqui se ve.
  var Z := Llama('delphi_list', ['root', 'srvz:\loquesea']);
  Check('L8 una unidad que no se sirve se rechaza POR NOMBRE', Z.Contains('srvz') and Rechazado(Z) and
    Es(Z, SR_UNIT_UNKNOWN_FMT), Copy(Z, 1, 240));
  Check('L8b ...y las validas se nombran con la misma forma que las rutas', Z.Contains(Virt), Copy(Z, 1, 240));
  // L6
  var S := Llama('delphi_search', ['root', Jaula, 'query', Ruta]);
  try
    Hits := Aciertos(TJson.Cargado(S));
  except
    Hits := nil;
  end;
  Check('L6 delphi_search enmascara su campo "path"', (Hits <> nil) and Hits[0].Debe('path').Txt.ToLower.StartsWith(Virt),
    Copy(S, 1, 240));
  Check('L6b ...y NO el campo "text", que es el ancla', (Hits <> nil) and Hits[0].Debe('text').Trae(Ruta), Copy(S, 1, 240));
end;

initialization
  Apunta('round40', 'test_round40', TRound40);

end.
