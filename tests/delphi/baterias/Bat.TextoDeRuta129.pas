unit Bat.TextoDeRuta129;

{ EL juez del texto de una ruta de delphi_config, por sus tres llamadores (B21 de la 1.29).

  TextoDeRutaVetado junta lo que eran tres copias del par "largo + caracteres" en
  Mcp.Tools.Config, cada una con su tope escrito a mano: el search path (400, admite
  &), el fichero desplegado (400, sin &) y su carpeta remota (200, sin & ni ':').
  Es un cambio de forma: esta bateria es la GUARDA de cada camino que ya existia
  (regla 7), y pasa igual contra el build anterior. Ninguna bateria media los topes.

    S1 add-searchpath de 401 caracteres: CFG-016, nada escrito
    S2 ...de 400: no es CFG-016 (pasa al juez siguiente)
    S3 ...una carpeta R&D que existe: se anade (el & se admite en un search path)
    D1 add-deployfile de 401 caracteres: CFG-016, nada escrito
    D2 ...de 400: no es CFG-016
    D3 ...un fichero R&D.txt que existe: CFG-016 (lo que viaja al destino no lleva &)
    R1 remotedir de 201 caracteres: su negativa, nada escrito
    R2 ...de 200: se anade
    R3 ...con ':': su negativa

  K8 del cierre de la 1.31 (medido en produccion): add-unit y add-project llegaban al resolutor (RutaEnLaCarpeta)
  sin este juez; add-searchpath de ..\x;y daba CFG-016 y add-unit de ..\x;y\U8.pas entraba y escribia
  <DCCReference Include="..\x;y\U8.pas"/>, que msbuild lee como DOS items. Lo que ENTRA pasa el juez (RutaQueEntra);
  lo que se QUITA, no: tiene que poder quitar una entrada tal como esta listada.
    K1 add-unit ..\x;y\U8.pas (que existe): CFG-016, .dpr y .dproj intactos (ROJO contra 1.31.0: entraba)
    K2 (guarda) add-unit R&D\URd.pas sigue entrando, con &amp; en el .dproj
    K3 (guarda) remove-unit de una entrada con ; ya listada la quita del .dpr y del .dproj
    K4 add-project a un .groupproj con x;y\Tr.dproj (que existe): CFG-016, el grupo intacto (ROJO contra 1.31.0)

  De tests\python\test_texto_de_ruta_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TTextoDeRuta129 = class(TPrueba)
  strict private
    Dproj: string;
    function Igual(const P: string; const Antes: string): Boolean;
    function Config(const Kw: array of const): string;
  public
    procedure Mide; override;
  end;

function TTextoDeRuta129.Igual(const P: string; const Antes: string): Boolean;
begin
  Result := (Crudo(P) = Antes);
end;

function TTextoDeRuta129.Config(const Kw: array of const): string;
begin
  var A := Obj(['project', Dproj]);
  Anade(A, Kw);
  Result := Llama('delphi_config', A);
end;

procedure TTextoDeRuta129.Mide;
begin
  Arranca([], 120);
  var Pdir := Jaula + '\proy';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Tr', 'dir', Pdir]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 300));
  Dproj := Pdir + '\Tr.dproj';
  CreaCarpeta(Pdir + '\R&D');
  var DEP := Pdir + '\datos.txt';
  EscribeCrudo(DEP, 'x'#13#10);
  EscribeCrudo(Pdir + '\R&D.txt', 'x'#13#10);
  var A := Crudo(Dproj);
  R := Config(['command', 'add-searchpath', 'path', DupeString('a\', 200) + 'b']);
  Check('S1 add-searchpath de 401 caracteres: CFG-016, nada escrito', Abre(R, SR_CONFIG_PATH_CHARS) and Igual(Dproj, A),
    Copy(R, 1, 300));
  R := Config(['command', 'add-searchpath', 'path', DupeString('a\', 200)]);
  Check('S2 ...de 400: no es CFG-016 (pasa al juez siguiente)', Rechazado(R) and not Es(R, SR_CONFIG_PATH_CHARS) and
    Igual(Dproj, A), Copy(R, 1, 300));
  R := Config(['command', 'add-searchpath', 'path', 'R&D']);
  Check('S3 ...una carpeta R&D que existe: se anade', Abre(R, SN_CONFIG_PATH_ADDED_FMT) and TalCual(Dproj).Contains('R&amp;D'),
    Copy(R, 1, 300));
  A := Crudo(Dproj);
  R := Config(['command', 'add-deployfile', 'platform', 'Win64', 'path', DupeString('a\', 200) + 'b']);
  Check('D1 add-deployfile de 401 caracteres: CFG-016, nada escrito', Abre(R, SR_CONFIG_PATH_CHARS) and Igual(Dproj, A),
    Copy(R, 1, 300));
  R := Config(['command', 'add-deployfile', 'platform', 'Win64', 'path', DupeString('a\', 200)]);
  Check('D2 ...de 400: no es CFG-016', Rechazado(R) and not Es(R, SR_CONFIG_PATH_CHARS) and Igual(Dproj, A), Copy(R, 1, 300));
  R := Config(['command', 'add-deployfile', 'platform', 'Win64', 'path', 'R&D.txt']);
  Check('D3 ...un fichero R&D.txt que existe: CFG-016 (lo que viaja al destino no lleva &)', Abre(R, SR_CONFIG_PATH_CHARS) and
    Igual(Dproj, A), Copy(R, 1, 300));
  R := Config(['command', 'add-deployfile', 'platform', 'Win64', 'path', DEP, 'remotedir', DupeString('r\', 100) + 'x']);
  Check('R1 remotedir de 201 caracteres: su negativa, nada escrito', Rechazado(R) and Es(R, SR_CONFIG_REMOTEDIR_CHARS) and
    Igual(Dproj, A), Copy(R, 1, 300));
  R := Config(['command', 'add-deployfile', 'platform', 'Win64', 'path', DEP, 'remotedir', 'a:b']);
  Check('R3 ...con '':'': su negativa', Rechazado(R) and Es(R, SR_CONFIG_REMOTEDIR_CHARS) and Igual(Dproj, A), Copy(R, 1, 300));
  R := Config(['command', 'add-deployfile', 'platform', 'Win64', 'path', DEP, 'remotedir', DupeString('r\', 100)]);
  Check('R2 ...de 200: se anade', not Fallo(R) and not Es(R, SR_CONFIG_REMOTEDIR_CHARS) and not Igual(Dproj, A),
    Copy(R, 1, 300));
  // K8: lo que ENTRA (add-unit, add-project) pasa este juez; lo que se QUITA, no
  var DPR := Pdir + '\Tr.dpr';
  var XY := Jaula + '\x;y';
  CreaCarpeta(XY);
  Escribe(XY + '\U8.pas', 'unit U8;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Escribe(Pdir + '\R&D\URd.pas', 'unit URd;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  // un proyecto que existe en x;y, para add-project
  CopiaFichero(Dproj, XY);
  CopiaFichero(DPR, XY);
  A := Crudo(Dproj);
  var ADpr := Crudo(DPR);
  R := Config(['command', 'add-unit', 'path', '..\x;y\U8.pas']);
  Check('K1 add-unit ..\x;y\U8.pas: CFG-016, .dpr y .dproj intactos (1.31.0: entraba, y msbuild lee su DCCReference ' +
      'como dos items)', Abre(R, SR_CONFIG_PATH_CHARS) and Igual(Dproj, A) and Igual(DPR, ADpr), Copy(R, 1, 300));
  R := Config(['command', 'add-unit', 'path', 'R&D\URd.pas']);
  Check('K2 (guarda) add-unit R&D\URd.pas sigue entrando: el & se admite y el .dproj lo escapa (&amp;)',
    Abre(R, SN_UNIT_ADDED_FMT) and TalCual(Dproj).Contains('R&amp;D\URd.pas') and
    TalCual(DPR).Contains('URd in ''R&D\URd.pas'''), Copy(R, 1, 300));
  // una entrada con ; ya listada (escrita a mano, como la dejaba add-unit hasta la 1.31.0; contra la 1.31.0 ya la dejo K1, y
  // no se lista dos veces: K3 mide el remove por SU motivo)
  var Src := TalCual(DPR);
  if not Src.Contains('U8 in ''..\x;y\U8.pas''') then
  begin
    Src := TRegEx.Create('(\buses\s*\r?\n)').Replace(Src, '$1  U8 in ''..\\x;y\\U8.pas'','#13#10,
      1);
    EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(Src));
  end;
  var Xml := TalCual(Dproj);
  if not Xml.Contains('Include="..\x;y\U8.pas"') then
  begin
    Xml := StringReplace(Xml, '<ItemGroup>', '<ItemGroup>'#13#10'        <DCCReference Include="..\x;y\U8.pas"/>', []);
    EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(Xml));
  end;
  Check('fixture: el .dpr y el .dproj listan U8 por ..\x;y\U8.pas, una vez',
    (Veces('U8 in ''..\x;y\U8.pas''', TalCual(DPR)) = 1) and (Veces('Include="..\x;y\U8.pas"', TalCual(Dproj)) = 1),
    Copy(TalCual(DPR), 1, 300));
  R := Config(['command', 'remove-unit', 'path', '..\x;y\U8.pas']);
  Check('K3 (guarda) remove-unit de una entrada con ; ya listada la quita del .dpr y del .dproj (lo que se quita no ' +
      'pasa el juez del texto)', Abre(R, SN_UNIT_REMOVED_FMT) and not TalCual(DPR).Contains('U8 in ''') and
    not TalCual(Dproj).Contains('x;y'), Copy(R, 1, 300));
  var Grupo := Jaula + '\Todo.groupproj';
  EscribeGrupoVacio(Grupo);
  var G := Crudo(Grupo);
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', 'x;y\Tr.dproj']);
  Check('K4 add-project con x;y\Tr.dproj: CFG-016, el grupo intacto (1.31.0: entraba)', Abre(R, SR_CONFIG_PATH_CHARS) and
    Igual(Grupo, G), Copy(R, 1, 300));
end;

initialization
  Apunta('texto_de_ruta_129', 'el juez del texto de una ruta de delphi_config, B21 de la 1.29', TTextoDeRuta129);

end.
