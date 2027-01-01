unit Bat.Round22;

{ E2E battery for v0.86.0-beta - the Linux64 outputTail over-masking.

  sweep10 reported Linux64 build tails collapsed into "srvhost" everywhere;
  reproduced 2026-08-26 with a real Linux64 link: 227 masks in one tail. Root
  cause: the Linux64 linker echoes its command line with backslashes ALREADY
  doubled; the JSON encoding doubles them again, and the masker's JSON-UNC rule
  (four backslashes + letter) fired on EVERY re-doubled separator because its
  look-behind only required "not a backslash". A genuine UNC never starts glued
  to a letter - the rule now requires a delimiter before it, same as the raw
  form.

    M1  linker-style re-doubled paths survive legibly (no srvhost cascade)
    M2  a genuine UNC host is still masked (after quote, raw and JSON forms)
    M3  drive letters still masked in the same text
    M6  inside a JSON answer a path hanging from the drive root (one leading backslash) is not a
        UNC, and a genuine UNC there is still masked (1.10.0)
    M4  (live, only if this machine holds the Linux64 SDK) a real Linux64 link
        asked with verbosity=verbose, the only mode that carries the whole line:
        outputTail carries ZERO srvhost and a legible "Linker command line"

  De tests\python\test_round22.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  M6 = 'M6 una ruta que cuelga de la raiz, en un JSON, no es una ruta de red';
  M4 = 'M4 link Linux64 real: outputTail sin srvhost y linker legible';

type
  TRound22 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound22.SitioDelExe: string;
begin
  Result := '';
end;

procedure TRound22.Mide;
var
  J: TJson;
begin
  // plazo de 300 s: hay un link Linux64
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  // The masker runs on every textual result, so delphi_read of a crafted file exercises it machine-independently. The file
  // reproduces the linker-echo shape: paths with backslashes ALREADY doubled in the raw text.
  var BS: string := #92;
  // doubled separator, as the linker echoes it
  var D2 := BS + BS;
  var Lines: TArray<string> := ['Linker command line: -o .' + D2 + 'Linux64' + D2 + 'Debug' + D2 + 'App' + ' --sysroot C:' +
    D2 + 'Users' + D2 + 'yo' + D2 + 'Documents' + D2 + 'SDKs' + ' -L "C:' + D2 + 'Program Files (x86)' + D2 + 'Embarcadero' +
    D2 + 'lib"', 'copia real en "' + BS + BS + 'nas01' + BS + 'backups' + BS + 'x.dcu"'];
  var Probe := Base + '\echo.txt';
  Escribe(Probe, Crlf(string.Join(#10, Lines) + #10));
  // El enmascarador corre sobre todo texto de salida MENOS el de las tools de fidelidad byte a byte: delphi_read, los aciertos
  // de delphi_search, los lectores del vault y el eco de verificacion de delphi_edit/delphi_textedit. En todas ellas el texto
  // es CONTENIDO DE FICHERO y un ancla copiada de ahi tiene que casar con el disco (v1.0.4-beta: el search enmascaraba dentro
  // de la linea encontrada, asi que ningun ancla copiada de un resultado casaba). Antes esta sonda usaba delphi_search como
  // canal enmascarado; ya no lo es, asi que va por una NEGATIVA, que se enmascara siempre y ademas prueba al enmascarador mas
  // directamente: la ruta entra tal cual y vuelve tapada.
  var R := Llama('delphi_read', ['path', 'C:' + D2 + 'Users' + D2 + 'yo' + D2 + 'Linux64' + D2 + 'Embarcadero' + D2 +
    'NoExiste.pas']);
  Check('M1 rutas re-dobladas legibles (cero cascada srvhost)', (Veces('srvhost', R) = 0) and R.Contains('Linux64') and
    R.Contains('Users') and R.Contains('Embarcadero'), Format('srvhost x%d | %s', [Veces('srvhost', R), Copy(R, 1, 220)]));
  var R2 := Llama('delphi_read', ['path', BS + BS + 'nas01' + BS + 'backups' + BS + 'x.pas']);
  Check('M2 el UNC de verdad SI se enmascara (nas01 desaparece)', not R2.Contains('nas01') and R2.Contains('srvhost'),
    Copy(R2, 1, 220));
  Check('M3 las unidades siguen enmascaradas (srvc:)', R.Contains('srvc:') and not R.Contains('C:' + D2), Copy(R, 1, 220));
  // ...y el contrato NUEVO, el que rompio a los de arriba: el texto de un acierto de delphi_search llega VERBATIM, con su
  // letra de unidad real, para que sirva de ancla. La ruta del acierto si sale virtual.
  var Rs := Llama('delphi_search', ['root', Probe, 'query', 'copia real']);
  Check('M3b el TEXTO de un acierto de search llega verbatim (ancla valida)', Rs.Contains('nas01'), Copy(Rs, 1, 220));
  Check('M3c ...pero la carpeta de sus ficheros si viaja como unidad virtual', Rs.Replace(' ', '').Contains('"dir":"srv'),
    Copy(Rs, 1, 220));
  // La unidad SIN separador detras. El enmascarador pedia <letra>:<separador>, asi que "D:" a secas y "D:relativo\x" salian
  // con la LETRA REAL en cada negativa que echoa el parametro de quien llama - en TODAS las tools, no solo en una (medido
  // 2026-09-20). Y como C:\Windows si salia como srvc:, el lector deducia el mapeo entero. El arreglo va en MaskDriveText, que
  // es el UNICO punto de salida: parchear los emisores uno a uno es como sobrevivio esto.
  for var Sonda in ['D:', 'C:', 'D:relativo' + BS + 'x'] do
  begin
    R := Llama('delphi_list', ['root', Sonda]);
    // (revisor de baterias, 18-oct-2026) EL lector de la fuga, con la letra sola tambien: aqui solo "D:" entre comillas y
    // "D:\" en mayuscula
    Check(Format('M5 la unidad sin separador no filtra la letra real (%s)', [Repr(Sonda)]),
      (FugaDeLetra(R, [Copy(Sonda, 1, 1)], False) = nil) and R.Contains('srv'), Copy(R, 1, 200));
  end;
  // ...y el reves, que es el riesgo del arreglo: NO enmascarar de mas. Un dos puntos seguido de espacio no es una unidad.
  R := Llama('delphi_workspace', []);
  Check('M5b no se enmascara de mas: la respuesta normal sigue siendo JSON valido y sin srvsrv', not R.Contains('srvsrv') and
    R.TrimLeft.StartsWith('{'), Copy(R, 1, 200));
  // M5b no lleva ningun "<letra>: " que la regla pudiera tapar, asi que pasaba sin ella. El control: una negativa que ECHOA
  // una letra con dos puntos y un espacio detras, que no es una unidad (Lsp.Mascara, forma B2: tras los dos puntos un espacio
  // o un digito se deja) (revisor de baterias de la 1.27)
  R := Llama('delphi_test', ['command', 'opcion C: haz esto']);
  Check('M5c una letra con dos puntos y un ESPACIO detras no es una unidad: el eco sale intacto', Abre(R, SR_TEST_CMD_FMT) and
    R.Contains('opcion C: haz esto') and not R.Contains('srvc:'), Copy(R, 1, 200));
  // M6 (1.10.0): dentro de un JSON cada barra va doble, asi que \\x es UNA barra (una ruta que cuelga de la raiz de la unidad)
  // y la ruta de red es \\\\host. La regla del texto plano tomaba la primera por una ruta de red: la ruta de busqueda
  // \Shared\Lib de un .dproj salia \srvhost\Lib en delphi_config view (medido el 2-oct-2026). El .dproj, escrito a mano como
  // el de cualquiera: add-searchpath no deja poner una ruta asi, y con razon.
  Llama('delphi_create', ['kind', 'project-console', 'name', 'RaizM', 'dir', Base]);
  var Raiz := Ficheros(Base, 'RaizM.dproj', True);
  if Raiz = nil then
    Check(M6, False, 'no se pudo crear el proyecto de la prueba')
  else
  begin
    var Marca := '<PropertyGroup Condition="''$(Base)''!=''''">';
    // en binario: su BOM y sus CRLF tal cual (en modo texto salia \r\r\n)
    var B := Crudo(Raiz[0]);
    var Bom := IfThen(B.StartsWith('ï»¿'), 'ï»¿', '');
    var T := DeUtf8(B.Substring(Length(Bom)));
    T := StringReplace(T, Marca, Marca + #13#10'        <DCC_UnitSearchPath>' + BS + 'Shared' + BS + 'Lib;' + BS + BS +
      'equipo' + BS + 'recurso' + BS + 'lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', []);
    EscribeCrudo(Raiz[0], Bom + AUtf8(T));
    var V := TJson.De(Llama('delphi_config', ['project', Raiz[0], 'command', 'view', 'section', 'searchpaths']));
    var Base_ := V['searchPaths']['base'];
    Check(M6, Base_.Trae(BS + 'Shared' + BS + 'Lib'), Base_.Txt);
    Check('M6b ...y la ruta de red de verdad, en el mismo JSON, se sigue tapando',
      Base_.Trae(BS + BS + 'srvhost' + BS + 'recurso' + BS + 'lib') and
      not Alguno(Base_.Textos, function(const X: string): Boolean
begin
  Result := X.Contains('equipo');
end), Base_.Txt);
  end;
  // M4 live: a real Linux64 link on machines that hold the SDK
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'TailM', 'dir', Base]);
  var Dpr := Ficheros(Base, 'TailM.dpr', True);
  if Dpr = nil then
    Check(M4, False, 'no se pudo crear el proyecto de la prueba: ' + Copy(R, 1, 200))
  else
  begin
    var Dproj := Dpr[0].Substring(0, Length(Dpr[0]) - 4) + '.dproj';
    Llama('delphi_config', ['project', Dproj, 'command', 'add-platform', 'platform', 'Linux64']);
    // verbosity=verbose a proposito: lo que se comprueba aqui es que el enmascarador NO mete srvhost en la linea del linker, y
    // esa linea solo viaja entera en verbose - en quiet (el defecto desde la v1.0.3) la cola del build ni la trae, y en normal
    // viene resumida a su --sysroot.
    var Sale := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'verbosity', 'verbose', 'config', 'Debug'],
      600);
    try
      J := TJson.Cargado(Sale);
    except
      J := TJson.De('{}');
    end;
    if J['success'].Si then
    begin
      var Tail := J['outputTail'];
      Check(M4, not Tail.Trae('srvhost') and Tail.Trae('Linker command line') and Tail.Trae('sysroot'),
        Format('srvhost x%d', [Veces('srvhost', Tail.Txt)]));
    end
    else if J.Trae('success') and not (J['sdk'].Algo) then
    begin
      // SOLO esto es "sin SDK": el build CORRIO y el servidor no encontro ningun SDK de Linux64 con el que enlazar (la
      // respuesta de un build con SDK lo nombra en "sdk")
      Writeln('SKIP M4: esta maquina no tiene SDK de Linux64 (el build corrio sin ninguno); M1-M3 cubren el masker');
    end
    else
    begin
      // un build con SDK que falla, un RECHAZADO, un timeout...: eso no es "esta maquina no linka", es un fallo
      Check(M4, False, Copy(Sale, 1, 300));
    end;
  end;
  Cierra(Srv);
end;

initialization
  Apunta('round22', 'round-22 battery', TRound22);

end.
