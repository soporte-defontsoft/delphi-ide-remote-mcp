unit Bat.AddUnitRc135;

{ W20 de la 1.35 (el MURO .rc, Z2#8 de vigilar, medido el 17-dic-2026): un agente no podia meter un .rc en el
  build de un proyecto. add-unit solo tomaba .pas, el .dproj no se edita a mano, y ($R 'x.res' 'x.rc') solo en el
  .dpr da E1026 (msbuild compila el <RcCompile> que pone el IDE, no la directiva).

  EL JUEZ, medido el 18-dic-2026 con el IDE de David (Proyecto > Anadir al proyecto > Recursos.rc > Guardar todo;
  test-mcp-server\vivo135rc contra vivo135rc-antes): en el .dpr, tras `program X;` y su linea en blanco,
  ($R 'Recursos.res' 'Recursos.rc') y una linea en blanco, antes del uses; en el .dproj,
  <RcCompile Include="Recursos.rc"><Form>Recursos.res</Form></RcCompile> detras del <DelphiCompile> y antes de los
  <DCCReference>, con el sangrado de sus hermanos; el .rc y el .pas, intactos. (El IDE escribio ademas su bloque
  <Deployment> entero: es lo que hace al guardar un proyecto la primera vez, no lo del .rc.)

    R1 add-unit de Recursos.rc: el .dpr como lo deja el IDE (ROJO contra b3855afd: lo negaba)
    R2 ...y el .dproj: el RcCompile detras del DelphiCompile, antes de los DCCReference
    R3 el build lo compila: Recursos.res sale del .rc y el exe lleva su cadena
    R4 otra vez: ya esta, y nada cambia
    R5 remove-unit del .rc: como el IDE (Project Manager > Remove from Project, medido el 18-dic con la gemela
       vivo135rc-quita): la linea de la directiva se queda VACIA (no se borra) y el .dproj vuelve byte a byte
    R6 control: add-unit de un .pas, como siempre
    R7 (revisor del paisaje de la 1.35) un .rc en una carpeta con una comilla (r'q): CFG-174 y ni el .dpr ni el
       .dproj cambian (ROJO: dos ADDED y una directiva ($R 'r''q\..') que ni dcc ni el lector leen: E1026)
    R8 (revisor de correccion de la 1.35) un .rc en una SUBCARPETA (sub dir\Mis Recursos.rc): la .res en la carpeta
       del proyecto, como el IDE (MEDIDO el 19-dic con David, gemela vivo135rc-sub: ($R 'Mis Recursos.res'
       'sub dir\Mis Recursos.rc') y <Form>Mis Recursos.res</Form>), y el build la compila (ROJO: la .res con la
       carpeta del .rc, donde msbuild no la deja: E1026)
    R9 (revisores de la ronda 3 de la 1.35) un .rc que se llama como el PROYECTO en una subcarpeta: su .res seria la
       de version (icono, manifiesto, version): CFG-175 y nada cambia (ROJO: ADDED y el exe sin MAINICON ni VERSIONINFO)
    R10 ...y uno con el nombre de otro .rc del proyecto en otra carpeta: CFG-175 y nada cambia (ROJO: ADDED y los
       recursos de uno de los dos perdidos, con el build en success)

  De tests\python\test_add_unit_rc_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, System.Math, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROY = 'Rc135';

type
  TAddUnitRc135 = class(TPrueba)
  strict private
    function LeeUno(const P: string): string;
    function LasLineas(const P: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TAddUnitRc135.LeeUno(const P: string): string;
begin
  Exit(Crudo(P));
end;

function TAddUnitRc135.LasLineas(const P: string): TArray<string>;
begin
  Result := Lineas(SinMarca(DeUtf8(LeeUno(P))));
end;

procedure TAddUnitRc135.Mide;
begin
  var DIR := Jaula + '\' + PROY;
  var DPR := DIR + '\' + PROY + '.dpr';
  var Dproj := DIR + '\' + PROY + '.dproj';
  var RC := DIR + '\Recursos.rc';
  var IDCadena := 4242;
  var Cadena := 'HolaDesdeW20';
  Arranca([], 600);
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', PROY, 'dir', DIR]);
  Check('(preparacion) el proyecto VCL nace', TFile.Exists(DPR) and TFile.Exists(Dproj), Copy(R, 1, 200));
  EscribeDos(RC, Format('STRINGTABLE'#10'{'#10'  %d, "%s"'#10'}'#10, [IDCadena, Cadena]));
  var DPRAntes := LeeUno(DPR);
  var DprojAntes := LeeUno(Dproj);
  var RCAntes := LeeUno(RC);
  R := Llama('delphi_config', ['command', 'add-unit', 'path', RC, 'project', Dproj]);
  var L := LasLineas(DPR);
  var I := IndiceDe(L, function(const LLeido: string): Boolean
begin
  Result := TRegEx.Match(LLeido, '\A' + Format('(?i)\s*program\s+%s\s*;', [PROY])).Success;
end);
  Check('R1 add-unit de Recursos.rc: tras "program X;" y su linea en blanco, la directiva y otra en blanco, antes del ' +
      'uses, como el IDE (ROJO contra b3855afd: lo negaba)', (I >= 0) and (L[I + 1] = '') and
    (L[I + 2] = '{$R ''Recursos.res'' ''Recursos.rc''}') and (L[I + 3] = '') and (L[I + 4].Trim.ToLower = 'uses'),
    Dice([Copy(R, 1, 300), Junta(Copy(L, 0, 8))]));
  var P_2 := LasLineas(Dproj);
  var D := IndiceDe(P_2, function(const LLeido: string): Boolean
begin
  Result := LLeido.Contains('<DelphiCompile ');
end);
  var FinD: Integer;
  if D >= 0 then
    FinD := D + IndiceDe(Copy(P_2, D, MaxInt), function(const LLeido: string): Boolean
begin
  Result := LLeido.Contains('</DelphiCompile>');
end)
  else
    FinD := -1;
  var Sangria_: string;
  if D >= 0 then
    Sangria_ := Copy(P_2[D], 1, Length(P_2[D]) - Length(P_2[D].TrimLeft))
  else
    Sangria_ := '';
  Check('R2 ...y el .dproj: el RcCompile detras del DelphiCompile, antes de los DCCReference, con el sangrado de sus hermanos',
    (FinD > 0) and (P_2[FinD + 1] = Sangria_ + '<RcCompile Include="Recursos.rc">') and
    (P_2[FinD + 2] = Sangria_ + '    <Form>Recursos.res</Form>') and (P_2[FinD + 3] = Sangria_ + '</RcCompile>') and
    P_2[FinD + 4].Contains('<DCCReference '), Junta(Tajada(P_2, Max(D, 0), Max(D, 0) + 8)));
  Check('R2 ...el .rc, intacto', LeeUno(RC) = RCAntes, RC);
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 600);
  Exe := DIR + '\Win64\Debug\' + PROY + '.exe';
  Check('R3 el build lo compila: Recursos.res sale del .rc y el exe lleva su cadena', TJson.De(R)['success'].Si and
    TFile.Exists(DIR + '\Recursos.res') and (CadenaDelExe(Exe, IDCadena) = Cadena), Copy(R, 1, 400));
  var Dpr1 := LeeUno(DPR);
  var Dproj1 := LeeUno(Dproj);
  R := Llama('delphi_config', ['command', 'add-unit', 'path', RC, 'project', Dproj]);
  Check('R4 otra vez: ya esta, y nada cambia', (LeeUno(DPR) = Dpr1) and (LeeUno(Dproj) = Dproj1) and not Fallo(R),
    Copy(R, 1, 300));
  R := Llama('delphi_config', ['command', 'remove-unit', 'path', RC, 'project', Dproj]);
  // el IDE deja la linea VACIA: 'program X;', su blanca, la linea vacia y la blanca de detras (bytes medidos)
  var Esperado := StringReplace(DPRAntes, AUtf8(Format('program %s;'#13#10#13#10, [PROY])),
    AUtf8(Format('program %s;'#13#10#13#10#13#10#13#10, [PROY])), []);
  Check('R5 remove-unit del .rc: la linea de la directiva queda VACIA, como la deja el IDE, y el resto byte a byte',
    (Esperado <> DPRAntes) and (LeeUno(DPR) = Esperado), Dice([Copy(R, 1, 300), Junta(Copy(LasLineas(DPR), 0, 6))]));
  Check('R5 ...y el .dproj', LeeUno(Dproj) = DprojAntes, Copy(R, 1, 300));
  var PAS := DIR + '\UOtra.pas';
  Escribe(PAS, Crlf('''
    unit UOtra;

    interface

    implementation

    end.

    '''));
  R := Llama('delphi_config', ['command', 'add-unit', 'path', PAS, 'project', Dproj]);
  Check('R6 control: add-unit de un .pas, como siempre (al uses y al .dproj)',
    SinMarca(DeUtf8(LeeUno(DPR))).Contains('UOtra in ''UOtra.pas''') and SinMarca(DeUtf8(LeeUno(Dproj))).Contains('UOtra.pas'),
    Copy(R, 1, 300));
  var Comilla := DIR + '\r''q';
  CreaCarpeta(Comilla);
  var RCQ := Comilla + '\a.rc';
  Escribe(RCQ, 'STRINGTABLE'#13#10'BEGIN'#13#10'  4343, "Comilla"'#13#10'END'#13#10);
  var Dpr7 := LeeUno(DPR);
  var Dproj7 := LeeUno(Dproj);
  R := Llama('delphi_config', ['command', 'add-unit', 'path', RCQ, 'project', Dproj]);
  Check('R7 un .rc en una carpeta con una comilla: CFG-174 y nada cambia (ROJO: ADDED y una directiva que nadie lee)',
    Abre(R, SR_UNIT_RC_COMILLA_FMT) and (LeeUno(DPR) = Dpr7) and (LeeUno(Dproj) = Dproj7), Copy(R, 1, 300));
  var SUB := DIR + '\sub dir';
  CreaCarpeta(SUB);
  var RCS := SUB + '\Mis Recursos.rc';
  var IDSUB := 4344;
  var CadenaSUB := 'HolaDesdeLaSubcarpeta';
  EscribeDos(RCS, Format('STRINGTABLE'#10'{'#10'  %d, "%s"'#10'}'#10, [IDSUB, CadenaSUB]));
  R := Llama('delphi_config', ['command', 'add-unit', 'path', RCS, 'project', Dproj]);
  var TextoDpr := SinMarca(DeUtf8(LeeUno(DPR)));
  var TextoDproj := SinMarca(DeUtf8(LeeUno(Dproj)));
  var Rb := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 600);
  Check('R8 un .rc en una subcarpeta: la .res en la carpeta del proyecto, como el IDE, y el build la compila (ROJO: la ' +
      '.res con la carpeta del .rc, E1026)', TextoDpr.Contains('{$R ''Mis Recursos.res'' ''sub dir\Mis Recursos.rc''}') and
    TextoDproj.Contains('<RcCompile Include="sub dir\Mis Recursos.rc">') and
    TextoDproj.Contains('<Form>Mis Recursos.res</Form>') and TJson.De(Rb)['success'].Si and
    (CadenaDelExe(Exe, IDSUB) = CadenaSUB), Dice([Copy(R, 1, 300), Copy(Rb, 1, 400)]));
  var Filas1: TArray<TArray<string>> := [
    ['R9', 'otra', PROY + '.rc'],
    ['R10', 'tercera', 'Mis Recursos.rc']];
  for var Fila in Filas1 do
  begin
    var Etiqueta_ := Fila[0];
    var DirLeido := Fila[1];
    var Nombre := Fila[2];
    CreaCarpeta(DIR + '\' + DirLeido);
    var Rcx := DIR + '\' + DirLeido + '\' + Nombre;
    Escribe(Rcx, 'STRINGTABLE'#13#10'BEGIN'#13#10'  4999, "Choca"'#13#10'END'#13#10);
    var Dprx := LeeUno(DPR);
    var Dprojx := LeeUno(Dproj);
    R := Llama('delphi_config', ['command', 'add-unit', 'path', Rcx, 'project', Dproj]);
    Check(Format('%s %s en %s: su .res chocaria (%s): CFG-175 y nada cambia',
      [Etiqueta_, Nombre, DirLeido, IfThen((Etiqueta_ = 'R9'), 'la de version', 'la de sub dir\Mis Recursos.rc')]),
      Abre(R, SR_UNIT_RC_RES_CHOCA_FMT) and (LeeUno(DPR) = Dprx) and (LeeUno(Dproj) = Dprojx), Copy(R, 1, 300));
  end;
end;

initialization
  Apunta('add_unit_rc_135', 'add-unit de un .rc, como el IDE (W20 de la 1.35)', TAddUnitRc135);

end.
