unit Bat.RevisorPaisaje129;

{ Los fallos LEIDOS que encontro el revisor del paisaje sobre TODO src antes del ritual de la 1.28 (J12-J20 de
  la lista de cierre, seccion J), que David paso a la 1.29: cada uno con la entrada que lo dispara, rojo contra el
  build de antes del arreglo y verde despues.

    R12 (J12) un ancla con un CR suelto dentro de una tanda: es un BLOQUE, como fuera de ella (la tanda miraba
        solo el LF, la tomaba por una linea y la regla de una linea la negaba con EDIT-001 diciendo que se mandara
        en edits: el agente daba vueltas)
    R13 (J13) un fichero llamado lote-123456789 (sin extension) borrado y restaurado con un comodin desde la
        papelera vuelve con SU nombre (el lector quitaba TODO sufijo de 9 cifras y volvia como "lote")
    R14 (J14) mover un fichero desde un __delphi-temp viejo: llega, y no deja una papelera DENTRO de la temporal
        (de un temporal no se restaura nada: la regla de GuardaContenidoActual, que el move rehacia sin ella)
    R15 (J15) una unidad junto a un unico .dproj que la sesion no puede leer (un enlace duro cuyo otro nombre
        esta fuera de las raices): diagnostics sigue sin configuracion, no GUARD-041 por un fichero que el agente
        ni nombro (BuscaDproj adoptaba el candidato unico sin la puerta de lectura)
    R17 (J17) adduses Graphics en el .dpr de un proyecto VCL con un Graphics.pas en una subcarpeta que dcc no
        mira: entra como unidad de biblioteca (dcc toma Vcl.Graphics), como lo juzga removeuses; adduses miraba el
        nombre crudo y lo mandaba a add-unit (USES-021)
    R20 (J20) un proyecto FMX con su icono de macOS (Icns_MainIcns, que escribe nuestro scaffold) en una carpeta
        suya: al mover la carpeta, MOVE-023 nombra el .dproj (no estaba en la lista de rutas del .dproj y el move
        callaba)

  De tests\python\test_revisor_paisaje_129.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRevisorPaisaje129 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
  public
    procedure Mide; override;
  end;

procedure TRevisorPaisaje129.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, 'ï»¿' + AUtf8(ElTexto.Replace(#10, #13#10)));
end;

procedure TRevisorPaisaje129.Mide;
begin
  Arranca([], 300);
  // R12 (J12)
  var U12 := Jaula + '\UJ12.pas';
  Guarda(U12, '''
    unit UJ12;

    interface

    implementation

    procedure P;
    var
      X, Y: Integer;
    begin
      X := 1;
      Y := 2;
    end;

    end.

    ''');
  var R := Llama('delphi_edit', ['path', U12, 'edits',
    Lista([Obj(['old', '  X := 1;'#13'  Y := 2;', 'new', '  X := 10;'#10'  Y := 20;'])])]);
  Check('R12 un ancla con un CR suelto en una tanda: es un bloque y se aplica', Es(R, SN_PATCH_EDITS_OK_FMT) and
    TalCual(U12).Contains('  X := 10;'#13#10'  Y := 20;'), Dice([Copy(R, 1, 300), Cola(TalCual(U12), 80)]));
  // R13 (J13)
  var L13 := Jaula + '\lote-123456789';
  EscribeCrudo(L13, 'datos del lote'#13#10);
  R := Llama('delphi_delete', ['path', L13]);
  var Papelera_ := LosQue(Debajo(Jaula), function(const Ruta: string): Boolean
begin
  Result := ExtractFileName(Ruta).StartsWith('lote-123456789-');
end);
  var R2: string;
  if Papelera_ <> nil then
    R2 := Llama('delphi_move', ['path', ExtractFileDir(Papelera_[0]) + '\lote-123456789-*', 'dest', Jaula])
  else
    R2 := '';
  Check('R13 lote-123456789 vuelve de la papelera con su nombre, no como "lote"', (Papelera_ <> nil) and
    Abre(R2, SK_MOVE_MOVIDO_FMT) and not Fallo(R2) and TFile.Exists(L13) and not Existe(Jaula + '\lote'),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 300)]));
  // R14 (J14)
  var T14 := Jaula + '\' + TEMPORALES + '\viejo';
  CreaCarpeta(T14);
  EscribeCrudo(T14 + '\x.txt', 'x'#13#10);
  R := Llama('delphi_move', ['path', T14 + '\x.txt', 'dest', Jaula + '\x14.txt']);
  var Dentro := LosQue(Debajo(Jaula + '\' + TEMPORALES, True), function(const Ruta2: string): Boolean
begin
  Result := (ExtractFileName(Ruta2) = PAPELERA);
end);
  Check('R14 mover desde un __delphi-temp viejo: llega y no deja una papelera dentro de la temporal',
    TFile.Exists(Jaula + '\x14.txt') and (Dentro = nil), Dice([Copy(R, 1, 300), Junta(Dentro)]));
  // R15 (J15)
  var D15 := Jaula + '\J15';
  CreaCarpeta(D15);
  // fuera de la raiz (la raiz es JAIL)
  var Fuera15 := Base + '\P15.dproj';
  EscribeCrudo(Fuera15, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"></Project>'#13#10);
  EnlaceDuro(D15 + '\P15.dproj', Fuera15);
  var U15 := D15 + '\U15.pas';
  Guarda(U15, '''
    unit U15;

    interface

    procedure Hola;

    implementation

    procedure Hola;
    begin
    end;

    end.

    ''');
  R := Llama('delphi_diagnostics', ['path', U15], 240);
  // sin un proyecto que la sirva, la respuesta de siempre (LSP-035), no la de un fichero que nadie nombro
  Check('R15 diagnostics junto a un .dproj ilegible: como sin proyecto (LSP-035), no GUARD-041/042',
    Abre(R, SR_LSP_LINT_SIN_AJUSTES_FMT) and not R.Contains('GUARD-04'), Copy(R, 1, 300));
  // R17 (J17)
  var D17 := Jaula + '\P17';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'P17', 'dir', D17]);
  CreaCarpeta(D17 + '\Otros');
  Guarda(D17 + '\Otros\Graphics.pas', '''
    unit Graphics;

    interface

    implementation

    end.

    ''');
  var Dpr17 := D17 + '\P17.dpr';
  R := Llama('delphi_edit', ['path', Dpr17, 'adduses', 'Graphics']);
  Check('R17 adduses Graphics con un Graphics.pas que dcc no mira: entra como de biblioteca',
    not Es(R, SR_ADDUSES_UNIDAD_DEL_PROYECTO_FMT) and (TalCual(Dpr17).Split(['begin'])[0]).Contains('Graphics'),
    Copy(R, 1, 300));
  // R20 (J20)
  var D20 := Jaula + '\P20';
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'P20', 'dir', D20]);
  CreaCarpeta(D20 + '\iconos');
  EscribeCrudo(D20 + '\iconos\app.icns', 'icns');
  var Dproj20 := D20 + '\P20.dproj';
  var R0 := Llama('delphi_config', ['command', 'set-property', 'project', Dproj20, 'name', 'Icns_MainIcns', 'value',
    'iconos' + #92 + 'app.icns']);
  R := Llama('delphi_move', ['path', D20 + '\iconos', 'dest', D20 + '\arte']);
  // un move no re-apunta (un operador no lo hace): NOMBRA lo que apunta dentro de lo movido (MOVE-023)
  Check('R20 mover la carpeta del icono de macOS: MOVE-023 nombra el .dproj que apunta a ella',
    Es(R, SN_REFERENCIAS_CRUZAN_FMT) and R.Contains('P20.dproj'), Dice([Copy(R0, 1, 150), Copy(R, 1, 500)]));
end;

initialization
  Apunta('revisor_paisaje_129', 'revisor del paisaje 1.29 (J12-J20)', TRevisorPaisaje129);

end.
