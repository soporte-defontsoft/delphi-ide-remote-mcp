unit Bat.ArtefactoEncima1182;

{ M1 del revisor de cierre de la 1.18.2 (medido): el filtro de artefactos del
  IDE (SkipIdeArtifacts: Debug, Release, Win32, Win64, dcu, __history...) se
  juzgaba sobre la ruta ABSOLUTA, asi que una carpeta de ENCIMA con uno de esos
  nombres hacia artefacto a todo lo de debajo. Ahora cada recorrido juzga lo que
  hay debajo de su raiz (SkipBajoLaRaiz) y upload lo de debajo de la raiz del
  workspace (RaizQueContiene).

  La raiz del workspace cuelga aqui de una carpeta llamada Release:

    A1 adduses de una unidad que esta junto al .dpr: es del proyecto, USES-021
       (ROJO en produccion: USES-013, entraba como de biblioteca)
    A2 delphi_symbols de una carpeta: lista sus unidades (ROJO: ninguna)
    A3 delphi_upload de un fichero nuevo: se sube (ROJO: negado como artefacto)
    A4 ...y al sobrescribir uno que existe, con su copia antes (backup)
    A5 control: lo que esta en un Win32 DEBAJO de la raiz sigue siendo artefacto
       (upload negado)
    A6 delphi_references de una funcion de la unidad: encuentra su uso en el .dpr

  De tests\python\test_artefacto_encima_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  UNIDAD = '''
    unit UA;

    interface

    function Doble(N: Integer): Integer;

    implementation

    function Doble(N: Integer): Integer;
    begin
      Result := N * 2;
    end;

    end.

    ''';

type
  TArtefactoEncima1182 = class(TPrueba)
  strict private
    function Sube(const Srv: TCliente; const Ruta: string; const Datos: string): string;
  public
    procedure Mide; override;
  end;

function TArtefactoEncima1182.Sube(const Srv: TCliente; const Ruta: string; const Datos: string): string;
begin
  Result := Srv.Call('delphi_upload', ['path', Ruta, 'chunkbase64', DeUtf8(EnBase64(Datos))], 120);
end;

procedure TArtefactoEncima1182.Mide;
begin
  var LA_JAIL := Base + '\Release\jail';
  Arranca(['DELPHI_MCP_ROOTS=' + LA_JAIL], 300);
  var Pa := LA_JAIL + '\PA';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PA', 'dir', Pa], 120);
  EscribeDos(Pa + '\UFoo.pas', '''
    unit UFoo;

    interface

    implementation

    end.

    ''');
  var R := Llama('delphi_edit', ['path', Pa + '\PA.dpr', 'adduses', 'UFoo'], 120);
  Check('A1 adduses de la unidad de al lado del .dpr, bajo una carpeta Release de encima: USES-021',
    Es(R, SR_ADDUSES_UNIDAD_DEL_PROYECTO_FMT), Copy(R, 1, 300));
  // (M8 del revisor de cierre: el escritor de delphi_edit bajo ese antepasado)
  R := Llama('delphi_edit', ['path', Pa + '\UFoo.pas', 'old', 'interface', 'new', '''
    interface

    const
      Uno = 1;
    '''], 120);
  Check('A1b delphi_edit de esa unidad bajo la carpeta Release de encima: escribe (EDIT-087)',
    Es(R, SK_EDIT_ESCRITO_EN_FMT) and Texto(Pa + '\UFoo.pas').Contains('Uno = 1'), Copy(R, 1, 300));
  var Ps := LA_JAIL + '\PS';
  CreaCarpeta(Ps);
  EscribeDos(Ps + '\UOne.pas', '''
    unit UOne;

    interface

    procedure Uno;

    implementation

    procedure Uno;
    begin
    end;

    end.

    ''');
  R := Llama('delphi_symbols', ['path', Ps], 120);
  Check('A2 delphi_symbols de la carpeta lista su unidad', R.Contains('UOne'), Copy(R, 1, 300));
  var Nuevo := Ps + '\up.txt';
  R := Sube(Srv, Nuevo, 'uno'#10);
  Check('A3 upload de un fichero nuevo: se sube', not Fallo(R) and Existe(Nuevo), Copy(R, 1, 300));
  R := Sube(Srv, Nuevo, 'dos'#10);
  Check('A4 ...y al sobrescribirlo, con su copia antes', not Fallo(R) and R.ToLower.Contains('backup') and
    (Texto(Nuevo) = 'dos'#10), Copy(R, 1, 400));
  var Dentro := Ps + '\Win32\x.txt';
  R := Sube(Srv, Dentro, 'x'#10);
  // por SU negativa (WS-007): cualquier rechazo, la jaula o un parametro, la daba por artefacto (revisor de baterias de la
  // 1.27)
  Check('A5 control: un Win32 DEBAJO de la raiz sigue siendo artefacto (upload negado)',
    Abre(R, SR_WS_RUTA_ARTEFACTOS_IDE_HISTORY) and not Existe(Dentro), Copy(R, 1, 300));
  var Pr := LA_JAIL + '\PR';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PR', 'dir', Pr], 120);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UA', 'project', Pr + '\PR.dpr', 'content', UNIDAD], 120);
  var Dpr := Pr + '\PR.dpr';
  Llama('delphi_edit', ['path', Dpr, 'old', '    Writeln(''PR running'');', 'new', '    Writeln(''PR running'', Doble(21));'],
    120);
  R := Llama('delphi_references', ['path', Pr + '\UA.pas', 'line', 4, 'character', 10], 300);
  var Usos := TJson.De(R).Hondo(['confirmed', 'files']);
  Check('A6 references de Doble encuentra su uso en el .dpr', Alguno(Usos, function(const F: TJson): Boolean
begin
  Result := (F['name'].Txt.ToLower = 'pr.dpr');
end), Copy(R, 1, 500));
end;

initialization
  Apunta('artefacto_encima_1182', 'artefacto por encima de la raiz 1182 (M1)', TArtefactoEncima1182);

end.
