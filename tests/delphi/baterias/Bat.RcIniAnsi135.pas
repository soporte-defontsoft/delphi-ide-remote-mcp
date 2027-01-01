unit Bat.RcIniAnsi135;

{ Z2#8 de las revisiones de la 1.35 (W3b): un .rc o un .ini en ASCII que recibe su PRIMER acento
  (o que nace con el) se escribia en UTF-8 sin BOM, y sus lectores no leen UTF-8. MEDIDO el 17-dic con
  los jueces (sonda_rc): msbuild compila un .rc del proyecto (RcCompile) con brcc32 sin pagina de
  codigos, y en UTF-8 sin BOM el acento sale roto en el .res; con BOM brcc32 no compila; en ANSI, bien.
  GetPrivateProfileString (TIniFile) igual: sin BOM roto, con BOM pierde la primera seccion, ANSI bien.
  Ahora nacen y pasan a ANSI (Lsp.Extensiones.EsDeLectorAnsi, Lsp.Deteccion.EncDeFicheroNuevo); lo
  que no cabe en ANSI sigue en UTF-8, como antes (EncAlEscribir).

    A1 un .rc ASCII y su primer acento (delphi_textedit): queda en la ANSI de la maquina.
       ROJA contra el build sin el arreglo: UTF-8 sin BOM.
    A2 ...y el juez: brcc32 compila ese .rc y el .res lleva el texto bien.
    A3 un .ini ASCII y su primer acento: ANSI, y GetPrivateProfileString lo lee bien.
    A4 un .rc que NACE con un acento (create): ANSI.
    A5 control (lo que ya funcionaba): un .txt y su primer acento siguen en UTF-8 sin BOM.
    A6 control: un .rc con un caracter que no cabe en ANSI (una Omega) sale en UTF-8, como antes.

  De tests\python\test_rc_ini_ansi_135.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba;

const
  TITULO = '1.35: W3b, un .rc y un .ini se escriben en la ANSI de sus lectores';
  ACCION = 'acción';

type
  TRcIniAnsi135 = class(TPrueba)
  strict private
    function Crea(const Nombre: string; const Contenido: string): string;
    function PrimerAcento(const Nombre: string; const Antes: string; const Despues: string): string;
  public
    procedure Mide; override;
  end;

function TRcIniAnsi135.Crea(const Nombre: string; const Contenido: string): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  var R := Llama('delphi_textedit', ['path', Ruta, 'create', True, 'content', Contenido]);
  Exige(not Fallo(R), Copy(R, 1, 300));
  Result := Ruta;
end;

function TRcIniAnsi135.PrimerAcento(const Nombre: string; const Antes: string; const Despues: string): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  var R := Llama('delphi_textedit', ['path', Ruta, 'old', Antes, 'new', Despues]);
  Exige(not Fallo(R), Copy(R, 1, 300));
  Result := Crudo(Ruta);
end;

{ Lo que lee Windows de un .ini. }
function LeeIni(const AFichero, ASeccion, AClave: string): string;
var
  Sale: array [0 .. 99] of Char;
begin
  GetPrivateProfileString(PChar(ASeccion), PChar(AClave), '?', Sale, Length(Sale), PChar(AFichero));
  Result := Sale;
end;

procedure TRcIniAnsi135.Mide;
begin
  // la pagina ANSI de la maquina, por la del arnes
  var Ansi_ := Format('cp%d', [Integer(GetACP)]);
  Arranca([], 300);
  var Rc := Crea('Textos.rc', 'STRINGTABLE'#13#10'BEGIN'#13#10'  1, "accion"'#13#10'END'#13#10);
  var B := PrimerAcento('Textos.rc', '  1, "accion"', Format('  1, "%s"', [ACCION]));
  Check(Format('A1 un .rc ASCII y su primer acento: queda en la ANSI de la maquina (%s), sin BOM', [Ansi_]),
    B.Contains(Codifica(ACCION, Ansi_)) and not B.StartsWith('ï»¿'), B);
  var Brcc := RaizInstalada + '\bin\brcc32.exe';
  if TFile.Exists(Brcc) then
  begin
    var Res := Base + '\Textos.res';
    Ejecuta([Brcc, '-fo' + Res, Rc]);
    var D: string;
    if TFile.Exists(Res) then
      D := Crudo(Res)
    else
      D := '';
    Check(Format('A2 el juez: brcc32 compila ese .rc y el .res lleva "%s" bien', [ACCION]), D.Contains(AUtf16(ACCION)),
      Cola(D, 60));
  end
  else
    Writeln('NOTA A2: sin brcc32 en la instalacion del IDE, el juez del .rc no se pregunta');
  var Ini := Crea('app.ini', '[s]'#13#10'k=accion'#13#10);
  B := PrimerAcento('app.ini', 'k=accion', 'k=' + ACCION);
  var Leido := LeeIni(Ini, 's', 'k');
  Check('A3 un .ini ASCII y su primer acento: ANSI, y GetPrivateProfileString lo lee bien',
    B.Contains(Codifica(ACCION, Ansi_)) and (Leido = ACCION), Dice([Copy(B, 1, 400), Leido]));
  var Nuevo := Crea('Nuevo.rc', Format('STRINGTABLE'#13#10'BEGIN'#13#10'  1, "%s"'#13#10'END'#13#10, [ACCION]));
  B := Crudo(Nuevo);
  Check('A4 un .rc que NACE con un acento: ANSI', B.Contains(Codifica(ACCION, Ansi_)), B);
  Crea('nota.txt', 'accion'#13#10);
  B := PrimerAcento('nota.txt', 'accion', ACCION);
  Check('A5 control: un .txt y su primer acento siguen en UTF-8 sin BOM', B.Contains(AUtf8(ACCION)) and
    not B.StartsWith('ï»¿'), B);
  var Omega := Crea('Omega.rc', 'STRINGTABLE'#13#10'BEGIN'#13#10'  1, "x"'#13#10'END'#13#10);
  B := PrimerAcento('Omega.rc', '  1, "x"', '  1, "Ω"');
  Check('A6 control: un .rc con una Omega (no cabe en ANSI) sale en UTF-8, como antes', B.Contains(AUtf8('Ω')), B);
end;

initialization
  Apunta('rc_ini_ansi_135', '1.35: W3b, un .rc y un .ini se escriben en la ANSI de sus lectores', TRcIniAnsi135);

end.
