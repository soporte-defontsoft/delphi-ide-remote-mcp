unit Bat.RenameCadena120;

{ delphi_rename_symbol y una CADENA con el nombre en OTRA unidad (1.20, Hermes en la VM,
  validacion previa del 16-oct). La descripcion promete que un acierto dentro de un literal
  (FindComponent, RTTI o StyleLookup por nombre) deja applicable=false; pero el bloqueo solo
  miraba las cadenas de los ficheros que el rename TOCA. Hermes renombro ProbeValueRenamed120
  con 'ProbeValueRenamed120 Hola' en otra unidad: un aviso RENAME-007 y applicable=true - un
  rename que deja un FindComponent apuntando a un nombre que ya no existe, y el compilador
  calla. Ahora references cuenta aparte las menciones que caen en una CADENA, en todo el
  alcance (stringMentionsCount, por la vista del lexico), y rename lo dice con su sitio (hasta la
  1.41 lo negaba: RENAME-020).

    N1 una cadena con el nombre en otra unidad: RENAME-051 la pone para mirar, con su linea
       (ROJO en 3cc31fc: applicable=true y solo el aviso)
    N2 references lo cuenta: stringMentionsCount=1 de mentionsCount=2 (cadena y comentario)
    N3 control: el nombre solo en un COMENTARIO de otra unidad no bloquea
    N4 control: una cadena en la unidad tocada, lo mismo

  De tests\python\test_rename_cadena_120.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRenameCadena120 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
  public
    procedure Mide; override;
  end;

procedure TRenameCadena120.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeDos(Ruta, ElTexto);
end;

procedure TRenameCadena120.Mide;
begin
  Arranca([], 300);
  var D := Jaula + '\p';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D]);
  var Dproj := D + '\P.dproj';
  var Comun := D + '\UComun.pas';
  var Uso := D + '\UsoZ.pas';
  var Otra := D + '\UOtra.pas';
  // UComun: 2 procedure Saluda; (interface)
  Guarda(Comun, '''
    unit UComun;
    interface
    procedure Saluda;
    procedure Despide;
    implementation
    procedure Saluda;
    begin
    end;
    procedure Despide;
    begin
    end;
    end.

    ''');
  Guarda(Uso, '''
    unit UsoZ;
    interface
    procedure Llama;
    implementation
    uses UComun;
    procedure Llama;
    begin
      Saluda;
      Despide;
    end;
    end.

    ''');
  // otra unidad: Saluda en una CADENA y en un comentario; Despide solo en un comentario
  Guarda(Otra, '''
    unit UOtra;
    interface
    const
      NOMBRE = 'Saluda';
    // Saluda y Despide se llaman por su nombre
    implementation
    end.

    ''');
  for var U in [Uso, Comun, Otra] do
    Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', U]);
  Llama('delphi_hover', ['path', Uso, 'line', 7, 'character', 4], 300);
  var J := TJson.De(Llama('delphi_rename_symbol', ['path', Comun, 'line', 2, 'character', 12, 'newname', 'Saludar'], 300));
  var Dicho := string.Join(' ', J['warnings'].Textos);
  Check('N1 una cadena con el nombre en OTRA unidad: aplicable, y RENAME-051 la pone para mirar, con su linea',
    J['applicable'].Si and Es(Dicho, SN_RENAME_STRINGS_FMT) and Dicho.Contains('UOtra.pas:4 NOMBRE = ''Saluda'';'), Copy(J.Txt, 1, 600));
  var R := TJson.De(Llama('delphi_references', ['path', Comun, 'line', 2, 'character', 12], 300));
  Check('N2 references: stringMentionsCount=1 de mentionsCount=2 (la cadena y el comentario)',
    (R['stringMentionsCount'].Num = 1) and (R['mentionsCount'].Num = 2), Copy(R.Txt, 1, 600));
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Comun, 'line', 3, 'character', 12, 'newname', 'Despedir'], 300));
  Check('N3 control: solo en un COMENTARIO de otra unidad: applicable=true con el aviso', J['applicable'].Si and
    MatchStr('RENAME-007', Ids(string.Join(' ', J['warnings'].Textos))), Copy(J.Txt, 1, 600));
  Guarda(Otra, '''
    unit UOtra;
    interface
    implementation
    end.

    ''');
  Guarda(Uso, '''
    unit UsoZ;
    interface
    procedure Llama;
    implementation
    uses UComun;
    procedure Llama;
    begin
      Saluda;
      Despide;
      Writeln('Saluda');
    end;
    end.

    ''');
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Comun, 'line', 2, 'character', 12, 'newname', 'Saludar'], 300));
  Check('N4 control: una cadena en la unidad tocada, lo mismo', J['applicable'].Si and
    Es(string.Join(' ', J['warnings'].Textos), SN_RENAME_STRINGS_FMT), Copy(J.Txt, 1, 600));
end;

initialization
  Apunta('rename_cadena_120', 'rename y una cadena con el nombre en otra unidad 120', TRenameCadena120);

end.
