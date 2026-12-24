# -*- coding: utf-8 -*-
"""Las formas de declarar y usar un nombre en Pascal, cada una sola en su unidad: (forma, interface, implementation).

Cada aparicion de un nombre va marcada: «=N» donde se declara, «@N» en la cabecera de su cuerpo, «N» en un uso. Con
'N:x' se separan los simbolos que se llaman igual. La verdad la comprobo el compilador el 24-dic-2026: renombrar todas
las apariciones de un simbolo compila siempre, y dejar una sin renombrar no (salvo donde un homonimo la recoge).
Es la vara de test_matriz_del_motor_138.py: una forma nueva se anade AL FINAL (el nombre lleva el numero de la suya)."""
import re

F = [
 ('tipo_array', 'type\n  «=TV1» = array [0 .. 3] of Integer;\nvar\n  «=G1»: «TV1»;', ''),
 ('tipo_array_dinamico', 'type\n  «=TV2» = array of Integer;\nvar\n  «=G1»: «TV2»;', ''),
 ('tipo_conjunto', 'type\n  «=TE1» = («=e1», «=e2»);\n  «=TS1» = set of «TE1»;\nvar\n  «=G1»: «TS1»;', ''),
 ('tipo_funcion', 'type\n  «=TF1» = function(const «=APar1»: Integer): Integer;\nvar\n  «=G1»: «TF1»;', ''),
 ('tipo_metodo', 'type\n  «=TM1» = procedure(«=APar1»: TObject) of object;\nvar\n  «=G1»: «TM1»;', ''),
 ('tipo_referencia', 'type\n  «=TR1» = reference to function(«=APar1»: Integer): Integer;\nvar\n  «=G1»: «TR1»;', ''),
 ('tipo_alias', 'type\n  «=TA1» = Integer;\n  «=TA2» = type Integer;\nvar\n  «=G1»: «TA1»;\n  «=G2»: «TA2»;', ''),
 ('tipo_subrango', 'type\n  «=TB1» = 1 .. 9;\nvar\n  «=G1»: «TB1»;', ''),
 ('tipo_puntero', 'type\n  «=PC1» = ^«TC1»;\n  «=TC1» = record\n    «=Campo1»: Integer;\n  end;\nvar\n  «=G1»: «PC1»;', ''),
 ('tipo_metaclase', 'type\n  «=TC1» = class\n  end;\n  «=TCC1» = class of «TC1»;\nvar\n  «=G1»: «TCC1»;', ''),
 ('record_campos', 'type\n  «=TRe1» = record\n    «=CX», «=CY»: Integer;\n  end;\nprocedure «=Usa1»(var «=APar1»: «TRe1»);',
  'procedure «@Usa1»(var «APar1»: «TRe1»);\nbegin\n  «APar1».«CX» := «APar1».«CY»;\nend;'),
 ('record_variante', 'type\n  «=TRe1» = record\n    case «=Cual1»: Integer of\n      0: («=CoInt»: Integer);\n      1: («=CoChar»: Char);\n  end;\nprocedure «=Usa1»(var «=APar1»: «TRe1»);',
  'procedure «@Usa1»(var «APar1»: «TRe1»);\nbegin\n  «APar1».«Cual1» := 0;\n  «APar1».«CoInt» := 1;\n  if «APar1».«CoChar» = #1 then\n    Exit;\nend;'),
 ('interfaz', 'type\n  «=IC1» = interface\n    function «=Lee1»: Integer;\n    procedure «=Pon1»(«=APar1»: Integer);\n    property «=Pro1»: Integer read «Lee1» write «Pon1»;\n  end;\nprocedure «=Usa1»(const «=APar2»: «IC1»);',
  'procedure «@Usa1»(const «APar2»: «IC1»);\nbegin\n  «APar2».«Pon1»(«APar2».«Lee1»);\n  «APar2».«Pro1» := 2;\nend;'),
 ('interfaz_guid', "type\n  «=IC1» = interface\n    ['{6B0F4E2C-5C1B-4F0A-9A57-0C8E5B8D1A21}']\n    function «=Lee1»: Integer;\n    procedure «=Pon1»(«=APar1»: Integer);\n  end;\nprocedure «=Usa1»(const «=APar2»: «IC1»);",
  'procedure «@Usa1»(const «APar2»: «IC1»);\nbegin\n  «APar2».«Pon1»(«APar2».«Lee1»);\nend;'),
 ('interfaz_implementada', 'type\n  «=IC1» = interface\n    function «=Lee1:i»: Integer;\n  end;\n  «=TC1» = class(TInterfacedObject, «IC1»)\n    function «=Lee1:c»: Integer;\n  end;\nprocedure «=Usa1»;',
  'function «TC1».«@Lee1:c»: Integer;\nbegin\n  Result := 1;\nend;\n\nprocedure «@Usa1»;\nvar\n  «=L1»: «IC1»;\nbegin\n  «L1» := «TC1».Create;\n  «L1».«Lee1:i»;\nend;'),
 ('resolucion_de_metodo', 'type\n  «=IC1» = interface\n    function «=Lee1»: Integer;\n  end;\n  «=TC1» = class(TInterfacedObject, «IC1»)\n    function «IC1».«Lee1» = «Otro1»;\n    function «=Otro1»: Integer;\n  end;\nprocedure «=Usa1»;',
  'function «TC1».«@Otro1»: Integer;\nbegin\n  Result := 1;\nend;\n\nprocedure «@Usa1»;\nvar\n  «=L1»: «IC1»;\nbegin\n  «L1» := «TC1».Create;\n  «L1».«Lee1»;\nend;'),
 ('clase_campos', 'type\n  «=TC1» = class\n  strict private\n    «=FUno»: Integer;\n  private\n    «=FDos», «=FTres»: Integer;\n  public\n    procedure «=Haz1»;\n  end;',
  'procedure «TC1».«@Haz1»;\nbegin\n  «FUno» := «FDos» + «FTres»;\nend;'),
 ('class_var', 'type\n  «=TC1» = class\n    class var «=FCu1»: Integer;\n    class function «=Cu1»: Integer; static;\n  end;',
  'class function «TC1».«@Cu1»: Integer;\nbegin\n  Result := «FCu1»;\nend;'),
 ('class_var_bloque', 'type\n  «=TC1» = class\n    class var\n      «=FCu1»: Integer;\n      «=FCu2»: Integer;\n    class function «=Cu1»: Integer; static;\n  end;',
  'class function «TC1».«@Cu1»: Integer;\nbegin\n  Result := «FCu1» + «FCu2»;\nend;'),
 ('const_de_clase', 'type\n  «=TC1» = class\n    const «=CM1» = 5;\n    procedure «=Haz1»;\n  end;',
  'procedure «TC1».«@Haz1»;\nbegin\n  Writeln(«CM1», «TC1».«CM1»);\nend;'),
 ('const_de_clase_bloque', 'type\n  «=TC1» = class\n  public\n    const\n      «=CM1» = 5;\n      «=CM2» = 6;\n    procedure «=Haz1»;\n  end;',
  'procedure «TC1».«@Haz1»;\nbegin\n  Writeln(«CM1», «CM2»);\nend;'),
 ('tipo_anidado', 'type\n  «=TC1» = class\n  type\n    «=TI1» = class\n      «=FI1»: Integer;\n      procedure «=Haz1»;\n    end;\n  end;',
  'procedure «TC1».«TI1».«@Haz1»;\nbegin\n  «FI1» := 1;\nend;'),
 ('propiedad', 'type\n  «=TC1» = class\n  private\n    «=FV1»: Integer;\n    procedure «=SetV1»(const «=APar1»: Integer);\n  public\n    property «=V1»: Integer read «FV1» write «SetV1»;\n    procedure «=Haz1»;\n  end;',
  'procedure «TC1».«@SetV1»(const «APar1»: Integer);\nbegin\n  «FV1» := «APar1»;\nend;\n\nprocedure «TC1».«@Haz1»;\nbegin\n  «V1» := «V1» + 1;\nend;'),
 ('propiedad_indexada', 'type\n  «=TC1» = class\n  private\n    function «=GetI1»(«=APar1»: Integer): Integer;\n  public\n    property «=It1»[«=APar2»: Integer]: Integer read «GetI1»; default;\n    procedure «=Haz1»;\n  end;',
  'function «TC1».«@GetI1»(«APar1»: Integer): Integer;\nbegin\n  Result := «APar1»;\nend;\n\nprocedure «TC1».«@Haz1»;\nbegin\n  Writeln(«It1»[1]);\nend;'),
 ('cabecera_varias_lineas', 'type\n  «=TC1» = class\n    procedure «=Largo1»(«=APa»: Integer;\n      const «=APb»: string; var «=APc»: Integer;\n      out «=APd»: Integer);\n  end;',
  'procedure «TC1».«@Largo1»(«APa»: Integer;\n  const «APb»: string; var «APc»: Integer;\n  out «APd»: Integer);\nbegin\n  «APc» := «APa» + Length(«APb»);\n  «APd» := «APc»;\nend;'),
 ('parametros_en_linea', 'procedure «=Usa1»(«=APa», «=APb»: Integer; const «=APc»: string);',
  'procedure «@Usa1»(«APa», «APb»: Integer; const «APc»: string);\nbegin\n  Writeln(«APa», «APb», «APc»);\nend;'),
 ('parametro_por_defecto', 'procedure «=Usa1»(«=APa»: Integer = 3);', 'procedure «@Usa1»(«APa»: Integer);\nbegin\n  Writeln(«APa»);\nend;'),
 ('sobrecargas', 'procedure «=Usa1:i»(«=APa:i»: Integer); overload;\nprocedure «=Usa1:s»(const «=APa:s»: string); overload;',
  "procedure «@Usa1:i»(«APa:i»: Integer);\nbegin\n  «Usa1:s»(IntToStr(«APa:i»));\nend;\n\nprocedure «@Usa1:s»(const «APa:s»: string);\nbegin\n  if «APa:s» = '' then\n    «Usa1:i»(1);\nend;"),
 ('virtual_override', 'type\n  «=TC1» = class\n    procedure «=Pi1:b»; virtual;\n  end;\n  «=TC2» = class(«TC1»)\n    procedure «=Pi1:h»; override;\n  end;',
  'procedure «TC1».«@Pi1:b»;\nbegin\nend;\n\nprocedure «TC2».«@Pi1:h»;\nbegin\n  inherited «Pi1:b»;\nend;'),
 ('ayudante_de_record', 'type\n  «=TA1» = type Integer;\n  «=TH1» = record helper for «TA1»\n    function «=Cua1»: Integer;\n  end;\nprocedure «=Usa1»;',
  'function «TH1».«@Cua1»: Integer;\nbegin\n  Result := Self * 2;\nend;\n\nprocedure «@Usa1»;\nvar\n  «=L1»: «TA1»;\nbegin\n  «L1» := 2;\n  Writeln(«L1».«Cua1»);\nend;'),
 ('ayudante_de_clase', 'type\n  «=TC1» = class\n  end;\n  «=TH1» = class helper for «TC1»\n    procedure «=Tri1»;\n  end;\nprocedure «=Usa1»(«=APa»: «TC1»);',
  'procedure «TH1».«@Tri1»;\nbegin\nend;\n\nprocedure «@Usa1»(«APa»: «TC1»);\nbegin\n  «APa».«Tri1»;\nend;'),
 ('clase_generica', 'type\n  «=TG1»<«=T»> = class\n  private\n    «=FIt1»: «T»;\n  public\n    procedure «=Mete1»(const «=APa»: «T»);\n    function «=Saca1»: «T»;\n  end;',
  'procedure «TG1»<«T»>.«@Mete1»(const «APa»: «T»);\nbegin\n  «FIt1» := «APa»;\nend;\n\nfunction «TG1»<«T»>.«@Saca1»: «T»;\nbegin\n  Result := «FIt1»;\nend;'),
 ('metodo_generico', 'type\n  «=TC1» = class\n    function «=Ge1»<«=TT»>(const «=APa»: «TT»): «TT»;\n  end;',
  'function «TC1».«@Ge1»<«TT»>(const «APa»: «TT»): «TT»;\nbegin\n  Result := «APa»;\nend;'),
 ('generica_usada', 'type\n  «=TG1»<«=T»> = class\n    «=FIt1»: «T»;\n  end;\nprocedure «=Usa1»;',
  'procedure «@Usa1»;\nvar\n  «=L1»: «TG1»<Integer>;\nbegin\n  «L1» := «TG1»<Integer>.Create;\n  «L1».«FIt1» := 1;\n  «L1».Free;\nend;'),
 ('adelanto_de_clase', 'type\n  «~TC1» = class;\n  «=TC2» = class\n    «=F1»: «TC1»;\n  end;\n  «=TC1» = class\n  end;', ''),
 ('adelanto_de_rutina', '', 'function «=Ade1»(«=APa»: Integer): Integer; forward;\n\nfunction «=Otra1»: Integer;\nbegin\n  Result := «Ade1»(1);\nend;\n\nfunction «@Ade1»(«APa»: Integer): Integer;\nbegin\n  Result := «APa»;\n  if «APa» > 9 then\n    Result := «Otra1»;\nend;'),
 ('rutina_anidada', 'procedure «=Usa1»;',
  'procedure «@Usa1»;\nvar\n  «=L1»: Integer;\n\n  procedure «=Ani1»(«=APa»: Integer);\n  const\n    «=CL1» = 2;\n  var\n    «=L2»: Integer;\n  begin\n    «L2» := «APa» * «CL1» + «L1»;\n    Writeln(«L2»);\n  end;\n\nbegin\n  «L1» := 1;\n  «Ani1»(«L1»);\nend;'),
 ('locales', 'procedure «=Usa1»;',
  "procedure «@Usa1»;\nconst\n  «=CL1» = 1;\ntype\n  «=TL1» = record\n    «=XL1»: Integer;\n  end;\nvar\n  «=L1», «=L2»: Integer;\n  «=L3»: «TL1»;\nbegin\n  «L1» := «CL1»;\n  «L2» := «L1»;\n  «L3».«XL1» := «L2»;\n  Writeln(«L3».«XL1»);\nend;"),
 ('var_en_linea', 'procedure «=Usa1»;',
  "procedure «@Usa1»;\nbegin\n  var «=L1» := 1;\n  var «=L2»: Integer := «L1»;\n  const «=CL1» = 4;\n  Writeln(«L1» + «L2» + «CL1»);\nend;"),
 ('for_var', 'procedure «=Usa1»;',
  "procedure «@Usa1»;\nbegin\n  for var «=IF1» := 0 to 2 do\n    Writeln(«IF1»);\n  for var «=CH1» in 'abc' do\n    Writeln(«CH1»);\nend;"),
 ('for_var_con_tipo', 'procedure «=Usa1»;',
  "procedure «@Usa1»;\nbegin\n  for var «=IF1»: Integer := 0 to 2 do\n  begin\n    Writeln(«IF1»);\n    Writeln(«IF1» + 1);\n  end;\nend;"),
 ('anonima', 'type\n  «=TR1» = reference to function(«=AN1»: Integer): Integer;\nprocedure «=Usa1»;',
  "procedure «@Usa1»;\nvar\n  «=L1»: «TR1»;\n  «=L2»: Integer;\nbegin\n  «L2» := 1;\n  «L1» := function(«=APa»: Integer): Integer\n    var\n      «=LA1»: Integer;\n    begin\n      «LA1» := «APa» + «L2»;\n      Result := «LA1»;\n    end;\n  Writeln(«L1»(1));\nend;"),
 ('excepcion', 'procedure «=Usa1»;',
  "procedure «@Usa1»;\nbegin\n  try\n    Writeln('x');\n  except\n    on «=E1»: Exception do\n      Writeln(«E1».Message);\n  end;\nend;"),
 ('etiqueta', 'procedure «=Usa1»;', "procedure «@Usa1»;\nlabel\n  «=Et1»;\nbegin\n  goto «Et1»;\n«Et1»:\n  Writeln('x');\nend;"),
 ('with', 'type\n  «=TRe1» = record\n    «=CX»: Integer;\n  end;\nprocedure «=Usa1»;',
  'procedure «@Usa1»;\nvar\n  «=L1»: «TRe1»;\nbegin\n  with «L1» do\n    «CX» := 1;\n  Writeln(«L1».«CX»);\nend;'),
 ('constantes', "const\n  «=CO1» = 1;\n  «=CO2»: Integer = 2;\n  «=CO3» = «CO1» + 1;\nresourcestring\n  «=RS1» = 'x';\nprocedure «=Usa1»;",
  'procedure «@Usa1»;\nbegin\n  Writeln(«CO1», «CO2», «CO3», «RS1»);\nend;'),
 ('variables', 'var\n  «=G1»: Integer;\n  «=G2», «=G3»: Integer;\nthreadvar\n  «=G4»: Integer;\nprocedure «=Usa1»;',
  'procedure «@Usa1»;\nbegin\n  «G1» := «G2» + «G3» + «G4»;\nend;'),
 ('enumerado', "{$SCOPEDENUMS ON}\ntype\n  «=TE1» = («=Uno1», «=Dos1»);\n{$SCOPEDENUMS OFF}\ntype\n  «=TE2» = («=zUno», «=zDos», «=zTres»);\nprocedure «=Usa1»;",
  "procedure «@Usa1»;\nvar\n  «=L1»: «TE2»;\nbegin\n  «L1» := «zDos»;\n  case «L1» of\n    «zUno», «zTres»: Writeln(1);\n    «TE2».«zDos»: Writeln(Ord(«TE1».«Dos1»));\n  end;\nend;"),
 ('operador', 'type\n  «=TRe1» = record\n    «=CX»: Integer;\n    class operator Add(const «=APa», «=APb»: «TRe1»): «TRe1»;\n  end;',
  'class operator «TRe1».Add(const «APa», «APb»: «TRe1»): «TRe1»;\nbegin\n  Result.«CX» := «APa».«CX» + «APb».«CX»;\nend;'),
 ('constructor_destructor', 'type\n  «=TC1» = class\n    constructor «=Crea1»(«=APa»: Integer);\n    destructor Destroy; override;\n  end;\nprocedure «=Usa1»;',
  'constructor «TC1».«@Crea1»(«APa»: Integer);\nbegin\n  Writeln(«APa»);\nend;\n\ndestructor «TC1».Destroy;\nbegin\n  inherited;\nend;\n\nprocedure «@Usa1»;\nbegin\n  «TC1».«Crea1»(1).Free;\nend;'),
 ('externa', "procedure «=Due1»(«=APa»: Cardinal); stdcall; external 'kernel32.dll' name 'Sleep';\nprocedure «=Usa1»;", 'procedure «@Usa1»;\nbegin\n  «Due1»(0);\nend;'),
 ('absolute', 'var\n  «=G1»: Integer;\n  «=G2»: Integer absolute «G1»;\nprocedure «=Usa1»;', 'procedure «@Usa1»;\nbegin\n  «G2» := «G1»;\nend;'),
 ('solo_implementation', '', 'type\n  «=TP1» = class\n    «=FP1»: Integer;\n  end;\n\nvar\n  «=GP1»: «TP1»;\n\nprocedure «=Pri1»;\nbegin\n  «GP1» := «TP1».Create;\n  «GP1».«FP1» := 1;\nend;\n\ninitialization\n  «Pri1»;'),
 ('campo_y_variable', 'type\n  «=TC1» = class\n  private\n    «=Niv:f»: Integer;\n  public\n    procedure «=Haz1»;\n  end;\nvar\n  «=Niv:g»: Integer;\nprocedure «=Usa1»;',
  'procedure «TC1».«@Haz1»;\nbegin\n  «Niv:f» := 1;\nend;\n\nprocedure «@Usa1»;\nbegin\n  «Niv:g» := 2;\nend;'),
 ('campo_y_constante', 'const\n  «=Niv:k» = 7;\ntype\n  «=TC1» = class\n    «=Niv:f»: Integer;\n    procedure «=Haz1»;\n  end;\nprocedure «=Usa1»;',
  'procedure «TC1».«@Haz1»;\nbegin\n  «Niv:f» := 1;\nend;\n\nprocedure «@Usa1»;\nbegin\n  Writeln(«Niv:k»);\nend;'),
 ('campo_y_parametro', 'type\n  «=TC1» = class\n  private\n    «=Niv:f»: Integer;\n  public\n    procedure «=Pon1»(«=Niv:p»: Integer);\n  end;',
  'procedure «TC1».«@Pon1»(«Niv:p»: Integer);\nbegin\n  Self.«Niv:f» := «Niv:p»;\nend;'),
 ('local_y_global', 'var\n  «=Niv:g»: Integer;\nprocedure «=Usa1»;\nprocedure «=Usa2»;',
  'procedure «@Usa1»;\nvar\n  «=Niv:l»: Integer;\nbegin\n  «Niv:l» := 1;\n  Writeln(«Niv:l»);\nend;\n\nprocedure «@Usa2»;\nbegin\n  «Niv:g» := 2;\nend;'),
 ('records_en_una_linea', 'type\n  «=TRa» = record «=CX:a»: Integer; end; «=TRb» = record «=CX:b»: Integer; end;\nprocedure «=Usa1»;',
  'procedure «@Usa1»;\nvar\n  «=L1»: «TRa»;\n  «=L2»: «TRb»;\nbegin\n  «L1».«CX:a» := 1;\n  «L2».«CX:b» := «L1».«CX:a»;\n  Writeln(«L2».«CX:b»);\nend;'),
 ('parametro_como_rutina', 'procedure «=Eco:r»(«=Eco:p»: Integer);\nprocedure «=Usa1»;',
  'procedure «@Eco:r»(«Eco:p»: Integer);\nbegin\n  Writeln(«Eco:p»);\nend;\n\nprocedure «@Usa1»;\nbegin\n  «Eco:r»(1);\nend;'),
 ('for_var_dos_bucles', 'procedure «=Usa1»;\nprocedure «=Usa2»;',
  'procedure «@Usa1»;\nbegin\n  for var «=I:a» := 0 to 2 do\n    Writeln(«I:a»);\n  for var «=I:b» := 0 to 2 do\n    Writeln(«I:b»);\nend;\n\nprocedure «@Usa2»;\nbegin\n  for var «=I:c» := 0 to 2 do\n    Writeln(«I:c»);\nend;'),
 ('for_var_sin_uso', 'procedure «=Usa1»;', "procedure «@Usa1»;\nbegin\n  for var «=I1» := 0 to 2 do\n    Writeln('x');\nend;"),
 ('var_y_uso_en_la_linea', 'procedure «=Usa1»;', 'procedure «@Usa1»;\nbegin\n  var «=L1» := 1; Writeln(«L1»);\n  var «=L2» := «L1» + 1; Inc(«L2», «L1»); Writeln(«L2»);\nend;'),
 ('tipos_anidados', 'type\n  «=TC1» = class\n  type\n    «=TI:a» = array of Integer;\n  var\n    «=F1»: «TI:a»;\n  end;\n  «=TC2» = class\n  type\n    «=TI:b» = array of string;\n  var\n    «=F2»: «TI:b»;\n  end;\nprocedure «=Usa1»;',
  'procedure «@Usa1»;\nvar\n  «=L1»: «TC1».«TI:a»;\n  «=L2»: «TC2».«TI:b»;\nbegin\n  SetLength(«L1», 1);\n  SetLength(«L2», Length(«L1»));\n  Writeln(Length(«L2»));\nend;'),
 ('etiquetas', 'procedure «=Usa1»;\nprocedure «=Usa2»;',
  "procedure «@Usa1»;\nlabel\n  «=Et:a»;\nbegin\n  goto «Et:a»;\n«Et:a»:\n  Writeln('x');\nend;\n\nprocedure «@Usa2»;\nlabel\n  «=Et:b»;\nbegin\n  goto «Et:b»;\n«Et:b»:\n  Writeln('y');\nend;"),
 ('constantes_de_clase', 'type\n  «=TC1» = class\n    const «=CM:a» = 5;\n    procedure «=Haz1»;\n  end;\n  «=TC2» = class\n    const «=CM:b» = 6;\n    procedure «=Haz2»;\n  end;',
  'procedure «TC1».«@Haz1»;\nbegin\n  Writeln(«CM:a», «TC2».«CM:b»);\nend;\n\nprocedure «TC2».«@Haz2»;\nbegin\n  Writeln(«CM:b», «TC1».«CM:a»);\nend;'),
 ('excepciones', 'procedure «=Usa1»;\nprocedure «=Usa2»;',
  "procedure «@Usa1»;\nbegin\n  try\n    Writeln('x');\n  except\n    on «=E:a»: EConvertError do\n      Writeln(«E:a».Message);\n    on «=E:b»: Exception do\n      Writeln(«E:b».Message);\n  end;\nend;\n\nprocedure «@Usa2»;\nbegin\n  try\n    Writeln('x');\n  except\n    on «=E:c»: Exception do\n      Writeln(«E:c».Message);\n  end;\nend;"),
 ('parametros_iguales', 'procedure «=Usa1»(«=AX:a»: Integer);\nprocedure «=Usa2»(«=AX:b»: Integer);',
  'procedure «@Usa1»(«AX:a»: Integer);\nbegin\n  Writeln(«AX:a»);\nend;\n\nprocedure «@Usa2»(«AX:b»: Integer);\nbegin\n  «Usa1»(«AX:b»);\nend;'),
 ('parametro_sin_uso', 'procedure «=Usa1»(«=AX»: Integer);', "procedure «@Usa1»(«AX»: Integer);\nbegin\n  Writeln('x');\nend;"),
 ('metodos_iguales', 'type\n  «=TC1» = class\n    procedure «=Haz:a»;\n  end;\n  «=TC2» = class\n    procedure «=Haz:b»;\n  end;\nprocedure «=Usa1»(«=A1»: «TC1»; «=A2»: «TC2»);',
  "procedure «TC1».«@Haz:a»;\nbegin\n  Writeln('a');\nend;\n\nprocedure «TC2».«@Haz:b»;\nbegin\n  Writeln('b');\nend;\n\nprocedure «@Usa1»(«A1»: «TC1»; «A2»: «TC2»);\nbegin\n  «A1».«Haz:a»;\n  «A2».«Haz:b»;\nend;"),
 ('interfaces_iguales', 'type\n  «=IC1» = interface\n    function «=Lee:a»: Integer;\n    property «=Pro:a»: Integer read «Lee:a»;\n  end;\n  «=IC2» = interface\n    function «=Lee:b»: Integer;\n    property «=Pro:b»: Integer read «Lee:b»;\n  end;\nprocedure «=Usa1»(const «=A1»: «IC1»; const «=A2»: «IC2»);',
  'procedure «@Usa1»(const «A1»: «IC1»; const «A2»: «IC2»);\nbegin\n  Writeln(«A1».«Pro:a», «A2».«Pro:b»);\n  Writeln(«A1».«Lee:a», «A2».«Lee:b»);\nend;'),
 ('anidadas_iguales', 'procedure «=Usa1»;\nprocedure «=Usa2»;',
  "procedure «@Usa1»;\n\n  procedure «=Ani:a»;\n  begin\n    Writeln('a');\n  end;\n\nbegin\n  «Ani:a»;\nend;\n\nprocedure «@Usa2»;\n\n  procedure «=Ani:b»;\n  begin\n    Writeln('b');\n  end;\n\nbegin\n  «Ani:b»;\nend;"),
 ('anidada_como_global', 'procedure «=Ani:g»;\nprocedure «=Usa1»;',
  "procedure «@Ani:g»;\nbegin\n  Writeln('g');\nend;\n\nprocedure «@Usa1»;\n\n  procedure «=Ani:n»;\n  begin\n    Writeln('n');\n  end;\n\nbegin\n  «Ani:n»;\nend;"),
 ('clase_como_unidad', 'type\n  «=TC1» = class\n    «=Tam»: Integer;\n  end;\nprocedure «=Usa1»(«=A1»: «TC1»);',
  "procedure «@Usa1»(«A1»: «TC1»);\nbegin\n  // Tam aqui es un comentario\n  «A1».«Tam» := Length('Tam');\n  if «A1».«Tam» > 0 then\n    Writeln('Tam ', «A1».«Tam»);\nend;"),
 ('nombre_en_comentario', "type\n  { Tx, el tipo Tx de aqui }\n  «=Tx» = array of Integer; // Tx\nprocedure «=Usa1»;",
  "procedure «@Usa1»;\nvar\n  «=L1»: «Tx»; { «Tx} \nbegin\n  SetLength(«L1», 1); // Tx\nend;".replace('{ «Tx}', '{ Tx }')),
 ('largas_sobrecargadas', 'type\n  «=TC1» = class\n    procedure «=Pon:i»(«=AV:i»: Integer;\n      «=AW:i»: Integer); overload;\n    procedure «=Pon:s»(«=AV:s»: string;\n      «=AW:s»: Integer); overload;\n    procedure «=Usa1»;\n  end;',
  "procedure «TC1».«@Pon:i»(«AV:i»: Integer;\n  «AW:i»: Integer);\nbegin\n  Writeln(«AV:i» + «AW:i»);\nend;\n\nprocedure «TC1».«@Pon:s»(«AV:s»: string;\n  «AW:s»: Integer);\nbegin\n  Writeln(«AV:s», «AW:s»);\nend;\n\nprocedure «TC1».«@Usa1»;\nbegin\n  «Pon:i»(1, 2);\n  «Pon:s»('a', 2);\nend;"),
 ('llamada_partida', 'type\n  «=TC1» = class\n    procedure «=Pon1»(«=AV:a»: Integer;\n      const «=AW:a»: string);\n    procedure «=Usa1»(«=AV:b»: Integer;\n      const «=AW:b»: string);\n  end;',
  "procedure «TC1».«@Pon1»(«AV:a»: Integer;\n  const «AW:a»: string);\nbegin\n  Writeln(«AV:a», «AW:a»);\nend;\n\nprocedure «TC1».«@Usa1»(«AV:b»: Integer;\n  const «AW:b»: string);\nbegin\n  «Pon1»(\n    «AV:b»,\n    «AW:b»);\n  if («AV:b» > 1) or\n    («AW:b» = '') then\n    «Pon1»(«AV:b»,\n      «AW:b»);\nend;"),
 ('excepciones_anidadas', 'procedure «=Usa1»;',
  "procedure «@Usa1»;\nbegin\n  try\n    Writeln('x');\n  except\n    on «=E:a»: EConvertError do\n      Writeln(«E:a».Message);\n    on «=E:b»: Exception do\n    begin\n      try\n        Writeln(«E:b».Message);\n      except\n        on «=E:c»: EAbort do\n          Writeln(«E:c».Message);\n        on «=E:d»: Exception do begin Writeln(«E:d».Message); end;\n      end;\n      if «E:b».Message = '' then\n        Writeln(«E:b».ClassName);\n    end;\n  end;\nend;"),
 # el 'on EClase do' SIN variable nombra la clase: no declara nada (revisor de la 1.38: se tomaba por una declaracion)
 ('on_sin_variable', 'type\n  «=EMio1» = class(Exception);\nprocedure «=Usa1»;',
  "procedure «@Usa1»;\nbegin\n  try\n    raise «EMio1».Create('x');\n  except\n    on «EMio1» do\n      Writeln('mio');\n    on EConvertError do\n      Writeln('rtl');\n  end;\nend;"),
]
MARCA = re.compile('«([=@~]?)([A-Za-z_]\\w*)(?::(\\w+))?»')


def lee():
    """Las unidades (nombre -> texto) y las apariciones: (unidad, linea0, columna0, nombre, simbolo, papel)."""
    fuentes, verdad = {}, []
    for k, (forma, inter, impl) in enumerate(F):
        u = 'UF_' + forma
        t = 'unit %s;\n\ninterface\n\nuses\n  System.SysUtils;\n\n%s\n\nimplementation\n\n%s\n\nend.\n' % (u, inter, impl)
        sale = []
        for i, linea in enumerate(t.split('\n')):
            nueva, ult = '', 0
            for m in MARCA.finditer(linea):
                nueva += linea[ult:m.start()]
                nom = m.group(2) + '_%02d' % k  # unico por forma: ninguna mira a otra
                verdad.append((u + '.pas', i, len(nueva), nom, forma + '/' + m.group(2) + (':' + m.group(3) if m.group(3) else ''), m.group(1)))
                nueva += nom
                ult = m.end()
            sale.append(nueva + linea[ult:])
        fuentes[u + '.pas'] = '\n'.join(sale)
    fuentes['Matriz.dpr'] = 'program Matriz;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils,\n%s;\n\nbegin\nend.\n' % ',\n'.join(
        "  UF_%s in 'UF_%s.pas'" % (f[0], f[0]) for f in F)
    return fuentes, verdad


def familia(s):
    """Los simbolos que se renombran juntos: el metodo y su override."""
    dos = {'virtual_override/Pi1:b', 'virtual_override/Pi1:h'}
    return dos if s in dos else {s}
