unit Bat.UnidadesQueVeDcc1231;

{ Que unidad es un nombre en un uses: la que dcc ENCUENTRA, tambien sin que
  nadie la liste (V107, 1.23.1). El juez de V79 (TResolutorDeUnidades) solo
  contaba como del proyecto las que su .dpr lista con in, y dcc encuentra
  ademas por su nombre lo que hay en la carpeta del proyecto y en su search
  path. Medido con dcc el 27-oct (MideV107): un Graphics.pas sin listar al lado
  del .dpr es Graphics, no Vcl.Graphics - "uses Vcl.Graphics ... uses Graphics"
  compila -, y lo mismo en una carpeta del search path o con un Graphics.dcu en
  la carpeta del proyecto; en una subcarpeta que no esta en el search path dcc
  no lo ve (E2004: es Vcl.Graphics). Contra el build anterior: adduses decia
  USES-009, removeuses=Graphics quitaba Vcl.Graphics, remove-unit de un
  Graphics.pas que no listaba nadie quitaba Vcl.Graphics del .dpr, y removeuses
  en el .dpr mandaba a remove-unit una unidad de la biblioteca (USES-025).

    A1 al lado del .dpr: adduses Graphics con Vcl.Graphics en el interface entra
    A2 dcc compila "uses Vcl.Graphics ... uses Graphics" (dos unidades)
    A3 removeuses Graphics del interface: no esta, y Vcl.Graphics se queda
    A4 removeuses Graphics del implementation: quita esa, Vcl.Graphics se queda
    B1 en una subcarpeta fuera del search path: adduses Graphics = Vcl.Graphics, nada escrito
    B2 dcc lo confirma: a mano, E2004 Identifier redeclared
    B3 removeuses Graphics en el .dpr con Vcl.Graphics: la quita (no USES-025)
    B4 remove-unit de Sub\Graphics.pas, que nadie lista: no esta, Vcl.Graphics se queda
    D1 un Graphics.dcu en la carpeta del proyecto: adduses Graphics entra
    C1 con la subcarpeta en el search path: adduses Graphics entra
    C2 dcc compila

  De tests\python\test_unidades_que_ve_dcc_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  GRAPHICS = 'unit Graphics;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  MarcaV107 = ' +
      '107;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;

type
  TUnidadesQueVeDcc1231 = class(TPrueba)
  strict private
    Main: string;
    Original_2: string;
    function BytesDe(const P: string): string;
    function Compila(const R: string): Boolean;
    procedure Original;
    procedure AMano;
  public
    procedure Mide; override;
  end;

function TUnidadesQueVeDcc1231.BytesDe(const P: string): string;
begin
  Result := Crudo(P);
end;

function TUnidadesQueVeDcc1231.Compila(const R: string): Boolean;
begin
  Result := R.Replace(' ', '').Contains('"success":true');
end;

procedure TUnidadesQueVeDcc1231.Original;
begin
  EscribeCrudo(Main, Original_2);
end;

procedure TUnidadesQueVeDcc1231.AMano;
begin
  // el uses del implementation escrito a mano: lo que se le pregunta a dcc
  EscribeCrudo(Main, StringReplace(Original_2, 'implementation'#13#10,
    'implementation'#13#10#13#10'uses'#13#10'  Graphics;'#13#10, []));
end;

procedure TUnidadesQueVeDcc1231.Mide;
var
  N: string;
begin
  Arranca([], 300);
  var Proy := Jaula + '\Ven';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ven', 'dir', Proy], 120);
  Check('preparacion: un proyecto VCL nuevo', not Fallo(R), Copy(R, 1, 300));
  var DPR := Proy + '\Ven.dpr';
  var Dproj := Proy + '\Ven.dproj';
  // la unidad del form principal: la que lleva Vcl.Graphics en su interface
  Main := '';
  for N in Nombres(Proy) do
  begin
    if N.ToLower.EndsWith('.pas') and BytesDe(Proy + '\' + N).Contains('Vcl.Graphics') then
      Main := Proy + '\' + N;
  end;
  Check('preparacion: la unidad principal usa Vcl.Graphics', Main <> '', Junta(Nombres(Proy)));
  // cada caso parte del fuente original: lo que un caso rojo deja escrito no hace pasar ni caer al siguiente (con un mutante,
  // A3 quitaba Vcl.Graphics y C1 entraba igual)
  Original_2 := BytesDe(Main);
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'Graphics', 'dir', Proy, 'content', GRAPHICS]);
  Check('preparacion: un Graphics.pas suelto al lado del .dpr, que no lista nadie', not Fallo(R) and
    not BytesDe(DPR).Contains('Graphics'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', Main, 'adduses', 'Graphics', 'section', 'implementation']);
  var M := BytesDe(Main);
  Check('A1 al lado del .dpr: adduses Graphics con Vcl.Graphics en el interface ENTRA (era USES-009)',
    Abre(R, SN_ADDUSES_ADDED_FMT) and TRegEx.Match(M, 'implementation\s+uses\s+Graphics;').Success, Copy(R, 1, 300));
  AMano;
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32', 'config', 'Debug'], 240);
  Check('A2 dcc compila "uses Vcl.Graphics ... uses Graphics": son dos unidades', Compila(R), Copy(R, 1, 600));
  // su Graphics.dcu, guardado para D1: el Build de B2 empieza con un Clean
  var DCU := Base + '\Graphics.dcu';
  for var F in Debajo(Proy) do
    if SameText(ExtractFileName(F), 'graphics.dcu') then
      TFile.Copy(F, DCU, True);
  Check('preparacion: el Graphics.dcu del build de A2', TFile.Exists(DCU), Proy);
  var Antes := BytesDe(Main);
  R := Llama('delphi_edit', ['path', Main, 'removeuses', 'Graphics', 'section', 'interface']);
  Check('A3 removeuses Graphics del interface: no esta, y Vcl.Graphics se queda (quitaba Vcl.Graphics)',
    Abre(R, SN_REMOVEUSES_ABSENT_FMT) and (BytesDe(Main) = Antes), Copy(R, 1, 300));
  AMano;
  R := Llama('delphi_edit', ['path', Main, 'removeuses', 'Graphics', 'section', 'implementation']);
  M := BytesDe(Main);
  Check('A4 removeuses Graphics del implementation: quita esa, Vcl.Graphics se queda', Abre(R, SN_REMOVEUSES_REMOVED_FMT) and
    M.Contains('Vcl.Graphics') and not TRegEx.Match(M, 'implementation\s+uses').Success, Copy(R, 1, 300));
  // el contraejemplo: en una subcarpeta que no esta en el search path dcc no lo ve
  var SUB := Proy + '\Sub';
  R := Llama('delphi_move', ['path', Proy + '\Graphics.pas', 'dest', SUB + '\Graphics.pas']);
  Check('preparacion: Graphics.pas a Sub, fuera del search path', not Fallo(R), Copy(R, 1, 300));
  Original;
  R := Llama('delphi_edit', ['path', Main, 'adduses', 'Graphics', 'section', 'implementation']);
  Check('B1 en una subcarpeta fuera del search path: adduses Graphics es Vcl.Graphics, nada escrito',
    Abre(R, SN_ADDUSES_PRESENT_OTHER_FMT) and (BytesDe(Main) = Original_2), Copy(R, 1, 300));
  // el juez: escrito a mano, dcc dice que es la misma
  AMano;
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32', 'config', 'Debug'], 240);
  Check('B2 dcc lo confirma: a mano, E2004 Identifier redeclared', not Compila(R) and R.Contains('E2004'), Copy(R, 1, 600));
  Original;
  R := Llama('delphi_edit', ['path', DPR, 'adduses', 'Vcl.Graphics']);
  Check('preparacion: Vcl.Graphics en el uses del .dpr', Abre(R, SN_ADDUSES_ADDED_FMT), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', DPR, 'removeuses', 'Graphics']);
  Check('B3 removeuses Graphics en el .dpr con Vcl.Graphics: la quita (mandaba a remove-unit, USES-025)',
    Abre(R, SN_REMOVEUSES_REMOVED_FMT) and not BytesDe(DPR).Contains('Graphics'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', DPR, 'adduses', 'Vcl.Graphics']);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', SUB + '\Graphics.pas']);
  Check('B4 remove-unit de Sub\Graphics.pas, que nadie lista: no esta, y Vcl.Graphics se queda (la quitaba)',
    Abre(R, SN_UNIT_ABSENT_FMT) and BytesDe(DPR).Contains('Vcl.Graphics'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', DPR, 'removeuses', 'Vcl.Graphics']);
  Check('preparacion: el .dpr sin Vcl.Graphics otra vez', not BytesDe(DPR).Contains('Graphics'), Copy(R, 1, 300));
  // un .dcu en la carpeta del proyecto tambien es una unidad que dcc encuentra
  if TFile.Exists(DCU) then
    CopiaFichero(DCU, Proy + '\Graphics.dcu');
  R := Llama('delphi_edit', ['path', Main, 'adduses', 'Graphics', 'section', 'implementation']);
  Check('D1 un Graphics.dcu en la carpeta del proyecto: adduses Graphics entra', Abre(R, SN_ADDUSES_ADDED_FMT) and
    BytesDe(Main).Contains('Vcl.Graphics'), Copy(R, 1, 300));
  if TFile.Exists(Proy + '\Graphics.dcu') then
    Borra(Proy + '\Graphics.dcu');
  Original;
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', 'Sub']);
  Check('preparacion: Sub en el search path', not Fallo(R), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', Main, 'adduses', 'Graphics', 'section', 'implementation']);
  Check('C1 con Sub en el search path: adduses Graphics entra (era USES-009)', Abre(R, SN_ADDUSES_ADDED_FMT) and
    BytesDe(Main).Contains('Vcl.Graphics'), Copy(R, 1, 300));
  AMano;
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32', 'config', 'Debug'], 240);
  Check('C2 dcc compila: el Graphics del search path es otra unidad', Compila(R), Copy(R, 1, 600));
end;

initialization
  Apunta('unidades_que_ve_dcc_1231', 'las unidades que ve dcc 1.23.1 (V107)', TUnidadesQueVeDcc1231);

end.
