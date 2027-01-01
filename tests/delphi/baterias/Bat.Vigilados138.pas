unit Bat.Vigilados138;

{ 1.38, la lista de cierre (LC5): respuestas falsas que estaban apuntadas "para cuando se vieran" (David, 23-dic-2026:
  "tenemos que dejar la 1.38 ya libres de agujeros conocidos y de cosas conocidas"). Las que no necesitan el disenador:

    U1 adduses de una unidad que esta en TODAS las ramas de un condicional: ya estaba, y el fichero sin tocar (ROJO: USES-027
       "en unas compilaciones y en otras no"); con ($ELSEIF) y anidado, lo mismo
    U2 la que falta en una rama, o en un condicional sin ($ELSE): USES-027, como siempre
    U3 una dentro de un condicional, con su nombre antes en un comentario: USES-027 (ROJO: "ya estaba", el nombre se buscaba
       en el texto y el primero era el del comentario); y con el simbolo del condicional llamado como ella
    U4 los textos: con dos unidades concuerdan, y USES-028 no manda a una rama que no hay
    U5 (LC7) una entrada con una unidad por rama, sin coma (($IFDEF X) A ($ELSE) B ($ENDIF); la llevan EurekaLog, FMX.Maps y
       DUnitX): un .dpr con ella se compila (ROJO: USES-026, "arregla esa linea"), view units ensena las dos, la de otra rama
       que esta FUERA de lo que se puede leer se niega igual, y lo que no son dos unidades sigue siendo USES-026
    U6 ...y anadir una unidad a esa clausula: USES-030, que dice que la linea esta bien, y nada escrito
    M1 una minuscula acentuada pegada a un cierre de comillas, unos puntos suspensivos o un signo de abrir: sin aviso de
       acentos rotos (ROJO: EDIT-083 en espanol correcto)
    M2 lo roto de verdad, con dos, tres y cuatro bytes, y la comilla de cerrar que perdio su tercer byte: el aviso
    S1 delphi_config view de un proyecto que declara un SDK que no hay: dicho, tambien en Win64 (ROJO: sdkSource=project)
    S2 ...y uno que si, en otra caja: el nombre que manda el build (con un SDK de Linux64 en la maquina)

  De tests\python\test_vigilados_138.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TVigilados138 = class(TPrueba)
  strict private
    F_2: string;
    DeAntes: string;
    Dpr: string;
    Dproj: string;
    Limpio: string;
    function Unidad(const Nombre: string; const Usa: string): string;
    procedure Pide(out ASale1: string; out ASale2: Boolean; const F: string; const Unidades: string);
    procedure Compila(out ASale1: string; out ASale2: Boolean; const Usa: string);
    function Avisa(const ElTexto: string): Boolean;
    procedure Plataforma(out ASale1: TJson; out ASale2: string; const Nombre: string; const Sdk: string = '');
  public
    procedure Mide; override;
  end;

{ Como lo escribe el ascii() de Python, que va en el titulo de esa comprobacion. }
function Ascii(const ATexto: string): string;
begin
  Result := '''';
  var I := 1;
  while I <= Length(ATexto) do
  begin
    var C := ATexto[I];
    if (Ord(C) >= $D800) and (Ord(C) < $DC00) then
    begin
      Result := Result + '\U' + IntToHex($10000 + (Ord(C) - $D800) * $400 + Ord(ATexto[I + 1]) - $DC00, 8).ToLower;
      Inc(I);
    end
    else if Ord(C) > 255 then
      Result := Result + '\u' + IntToHex(Ord(C), 4).ToLower
    else if Ord(C) > 126 then
      Result := Result + '\x' + IntToHex(Ord(C), 2).ToLower
    else
      Result := Result + C;
    Inc(I);
  end;
  Result := Result + '''';
end;

function TVigilados138.Unidad(const Nombre: string; const Usa: string): string;
begin
  var F := Jaula + '\' + Nombre + '.pas';
  EscribeCrudo(F, AUtf8(Format('unit ' +
      '%s;'#13#10#13#10'interface'#13#10#13#10'%s'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, [Nombre, Usa])));
  Result := F;
end;

procedure TVigilados138.Pide(out ASale1: string; out ASale2: Boolean; const F: string; const Unidades: string);
begin
  var Antes := Crudo(F);
  var R := Llama('delphi_edit', ['path', F, 'adduses', Unidades, 'section', 'interface']);
  ASale1 := R;
  ASale2 := (Crudo(F) = Antes);
end;

procedure TVigilados138.Compila(out ASale1: string; out ASale2: Boolean; const Usa: string);
begin
  var Nuevo := StringReplace(DeAntes, 'System.SysUtils', Usa, []);
  Check(Format('fixture: el .dpr con %s', [Copy(Usa, 1, 40)]), Nuevo <> DeAntes);
  EscribeCrudo(Dpr, AUtf8(Nuevo));
  var R := Llama('delphi_build', ['project', Dproj, 'config', 'Debug'], 300);
  ASale1 := R;
  ASale2 := TJson.De(R)['success'].Si;
end;

function TVigilados138.Avisa(const ElTexto: string): Boolean;
begin
  EscribeCrudo(F_2, #$EF#$BB#$BF + AUtf8('unit UTexto;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ' +
      '''Caña'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  var R := Llama('delphi_edit', ['path', F_2, 'old', '  A = ''Caña'';', 'new', Format('  A = ''%s'';', [ElTexto])]);
  Check(Format('fixture: escrito %s', [Ascii(ElTexto)]), not Fallo(R) and TextoUtf8(F_2).Contains(ElTexto),
    Copy(R, 1, 300));
  Result := Es(R, SN_EDIT_FIRMA_MOJIBAKE_NUEVO);
end;

procedure TVigilados138.Plataforma(out ASale1: TJson; out ASale2: string; const Nombre: string; const Sdk: string = '');
begin
  var Xml := Limpio;
  if Sdk <> '' then
  begin
    // en un grupo de su plataforma, delante del primer ItemGroup
    Xml := StringReplace(Xml, '<ItemGroup>', Format('<PropertyGroup ' +
        'Condition="''$(Platform)''==''%s''"><PlatformSDK>%s</PlatformSDK></PropertyGroup>'#10'    <ItemGroup>',
      [Nombre, Sdk]), []);
  end;
  EscribeCrudo(Dproj, 'ï»¿' + AUtf8(Xml));
  var R := Llama('delphi_config', ['project', Dproj, 'command', 'view', 'section', 'platforms']);
  ASale1 := PorClave(TJson.De(R)['platforms'].Lista, 'name')[Nombre];
  ASale2 := R;
end;

procedure TVigilados138.Mide;
var
  Que: string;
begin
  Arranca([], 300);
  // USES
  var DOS := Unidad('UDos', 'uses'#13#10'  System.SysUtils{$IFDEF DEBUG}, System.Math{$ELSE}, System.StrUtils, ' +
      'System.Math{$ENDIF};');
  var R: string;
  var Igual: Boolean;
  Pide(R, Igual, DOS, 'System.Math');
  Check('U1 una unidad en las DOS ramas: ya estaba, y sin tocar (ROJO: USES-027)', Abre(R, SN_ADDUSES_PRESENT_FMT) and Igual,
    Copy(R, 1, 400));
  var Tres := Unidad('UTres', 'uses'#13#10'  System.SysUtils{$IF defined(A)}{$IFDEF B}, System.Math{$ELSE}, ' +
      'System.Math{$ENDIF}{$ELSEIF defined(C)}, System.Math{$ELSE}, System.Math, System.Types{$IFEND};');
  Pide(R, Igual, Tres, 'System.Math');
  Check('U1 ...con {$ELSEIF} y otro condicional dentro de una rama', Abre(R, SN_ADDUSES_PRESENT_FMT) and Igual,
    Copy(R, 1, 400));
  Pide(R, Igual, DOS, 'System.StrUtils');
  Check('U2 la que falta en una rama: USES-027 y sin tocar', Rechazado(R) and Igual and Es(R, SR_USES_EN_CONDICIONAL_FMT),
    Copy(R, 1, 400));
  var SIN := Unidad('USin', 'uses'#13#10'  System.SysUtils{$IFDEF A}, System.Math{$ELSEIF defined(B)}, System.Math{$ENDIF};');
  Pide(R, Igual, SIN, 'System.Math');
  Check('U2 ...en todas las ramas de uno sin {$ELSE}: USES-027', Rechazado(R) and Igual and Es(R, SR_USES_EN_CONDICIONAL_FMT),
    Copy(R, 1, 400));
  var Fast := Unidad('UFast', 'uses'#13#10'  {$IFDEF FastMM4} FastMM4, {$ENDIF} {$IFDEF Otra} System.Types, {$ENDIF} ' +
      'System.SysUtils;');
  Pide(R, Igual, Fast, 'FastMM4');
  Check('U3 el simbolo del condicional se llama como la unidad: USES-027', Rechazado(R) and Igual and
    Es(R, SR_USES_EN_CONDICIONAL_FMT), Copy(R, 1, 400));
  var COM := Unidad('UCom', 'uses'#13#10'  { FastMM4 va la primera } {$IFDEF Memoria} FastMM4, {$ENDIF} System.SysUtils;');
  Pide(R, Igual, COM, 'FastMM4');
  Check('U3 ...y con su nombre antes, en un comentario (ROJO: "ya estaba")', Rechazado(R) and Igual and
    Es(R, SR_USES_EN_CONDICIONAL_FMT), Copy(R, 1, 400));
  Pide(R, Igual, Fast, 'FastMM4;System.Types');
  Check('U4 con dos unidades el texto concuerda, y nombra las dos', Rechazado(R) and Igual and
    R.Contains('FastMM4, System.Types') and not R.Contains(' is in the ') and R.Contains('Each is'), Copy(R, 1, 500));
  var Toda := Unidad('UToda', '{$IFDEF MSWINDOWS}'#13#10'uses'#13#10'  System.SysUtils;'#13#10'{$ENDIF}');
  Pide(R, Igual, Toda, 'System.Math');
  Check('U4 USES-028: a la otra rama, solo si la hay', Rechazado(R) and Igual and
    Es(R, SR_USES_CLAUSULA_EN_CONDICIONAL_FMT) and R.Contains('if that has an {$ELSE}'), Copy(R, 1, 500));
  var D := Jaula + '\Consola';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', D]);
  Check('fixture: un proyecto de consola', not Fallo(R), Copy(R, 1, 300));
  Dpr := D + '\App.dpr';
  Dproj := D + '\App.dproj';
  DeAntes := TextoUtf8(Dpr);
  for var U in ['UNueva', 'UVieja'] do
    EscribeCrudo(D + '\' + U + '.pas', AUtf8(Format('unit ' +
        '%s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, [U])));
  var Bien: Boolean;
  Compila(R, Bien, '{$IFDEF VIEJO} SysUtils {$ELSE} System.SysUtils {$ENDIF}');
  Check('U5 un .dpr con una unidad por rama en la misma entrada: compila (ROJO: USES-026)', Bien, Copy(R, 1, 400));
  Compila(R, Bien, '{$IFDEF VIEJO} UVieja in ''UVieja.pas'' {$ELSE} UNueva in ''UNueva.pas'' {$ENDIF}, System.SysUtils');
  var V := Llama('delphi_config', ['project', Dproj, 'command', 'view', 'section', 'units']);
  Check('U5 ...con su in cada una: compila, y view units ensena las dos (ROJO: la primera)', Bien and
    Iguales(TJson.De(V).TextosDe(['units', 'unit']), ['UVieja', 'UNueva']), Dice([Copy(R, 1, 300), Copy(V, 1, 400)]));
  Compila(R, Bien, '{$IFDEF VIEJO} UNueva in ''UNueva.pas'' {$ELSE} UVieja in ''..\..\..\fuera\UVieja.pas'' {$ENDIF}, ' +
      'System.SysUtils');
  Check('U5 ...la de la segunda rama, FUERA: no se compila (BUILD-061)', not Bien and Es(R, SR_BUILD_IN_FUERA_FMT),
    Copy(R, 1, 400));
  Compila(R, Bien, 'UNueva {$IFDEF VIEJO} in ''..\..\..\fuera\UVieja.pas'' {$ENDIF}, System.SysUtils');
  Check('U5 control: un in partido por el condicional no son dos unidades: USES-026', not Bien and
    Es(R, SR_USES_ENTRADA_ILEGIBLE_FMT), Copy(R, 1, 400));
  var Rama := Unidad('URama', 'uses'#13#10'  {$IFDEF NS} Vcl.Graphics {$ELSE} Graphics {$ENDIF}, System.SysUtils;');
  Pide(R, Igual, Rama, 'System.Math');
  Check('U6 anadir a esa clausula: USES-030, que la linea esta bien, y sin tocar (ROJO: USES-026)', Rechazado(R) and Igual and
    Es(R, SR_USES_ENTRADA_EN_RAMAS_FMT) and R.Contains('Vcl.Graphics {$ELSE} Graphics'), Copy(R, 1, 500));
  // EDIT-083
  F_2 := Jaula + '\UTexto.pas';
  var Filas1: TArray<TArray<string>> := [
    ['comillas latinas', '«así»'],
    ['comillas tipograficas', '“está”'],
    ['puntos suspensivos', '¿qué…'],
    ['un signo de abrir', 'está¡ya!'],
    ['una raya', 'sí—dijo'],
    ['una comilla simple', '‘así’']];
  for var Fila in Filas1 do
  begin
    Que := Fila[0];
    var ElTexto := Fila[1];
    Check(Format('M1 minuscula acentuada junto a %s: sin aviso (ROJO: EDIT-083)', [Que]), not Avisa(ElTexto),
      Dice([Copy(ElTexto, 1, 400)]));
  end;
  var Filas2: TArray<TArray<string>> := [
    ['dos bytes', 'gestión', ''],
    ['tres', '“hola', ''],
    ['cuatro', #$D83D#$DE00, ''],
    ['la comilla de cerrar, sin su tercer byte', 'fin”', #$009D]];
  for var Fila in Filas2 do
  begin
    Que := Fila[0];
    var Bueno := Fila[1];
    var Perdido := Fila[2];
    // leido como lo lee quien lo rompe: en 1252, y el byte que esa pagina no tiene, perdido
    var Roto := Descodifica(AUtf8(Bueno), 'cp1252');
    if Perdido <> '' then
      Roto := Roto.Replace(Perdido, '');
    Check(Format('M2 roto de verdad (%s): el aviso', [Que]), Avisa(Roto), Dice([Copy(Roto, 1, 400)]));
  end;
  // SDK
  D := Jaula + '\App';
  R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', D]);
  Check('fixture: un proyecto FMX', not Fallo(R), Copy(R, 1, 300));
  Dproj := D + '\App.dproj';
  Limpio := TextoUtf8(Dproj);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-platform', 'platform', 'Linux64']);
  Limpio := TextoUtf8(Dproj);
  var P: TJson;
  Plataforma(P, R, 'Linux64');
  Check('fixture: Linux64 en el proyecto, sin SDK declarado', P.Algo and (P['sdkSource'].Txt <> 'project'), Copy(R, 1, 600));
  var Suyo := IfThen(P['sdk'].Algo, P['sdk'].Txt, '');
  Plataforma(P, R, 'Linux64', 'NoExiste.sdk');
  Check('S1 Linux64 con un SDK que no hay: dicho (ROJO: project)', (P['sdk'].Txt = 'NoExiste.sdk') and
    (P['sdkSource'].Txt = 'project-not-installed') and R.Contains('project-not-installed ('), P.Txt);
  Plataforma(P, R, 'Win64', 'NoExiste.sdk');
  Check('S1 ...y Win64, que el build tambien niega (ROJO: no salia)', (P['sdk'].Txt = 'NoExiste.sdk') and
    (P['sdkSource'].Txt = 'project-not-installed'), P.Txt);
  Plataforma(P, R, 'Win64');
  Check('S1 control: Win64 sin declarar ninguno, sin campo', P.Algo and not P.Trae('sdk') and not P.Trae('sdkSource'), P.Txt);
  if Suyo <> '' then
  begin
    Plataforma(P, R, 'Linux64', IfThen(Suyo = Suyo.ToLower, Suyo.ToUpper, Suyo.ToLower));
    Check('S2 uno que si hay, en otra caja: el nombre que manda el build (ROJO: el texto del .dproj)',
      (P['sdk'].Txt = Suyo) and (P['sdkSource'].Txt = 'project'), Dice([Suyo, P.Txt]));
  end
  else
    Writeln('  NOTA S2: esta maquina no tiene un SDK de Linux64 que elegir');
end;

initialization
  Apunta('vigilados_138', '1.38: respuestas falsas en vigilancia', TVigilados138);

end.
