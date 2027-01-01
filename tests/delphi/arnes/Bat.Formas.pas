unit Bat.Formas;

{ Las formas de declarar y usar un nombre en Pascal, cada una sola en su unidad. Cada aparicion de un nombre va marcada: «=N»
  donde se declara, «@N» en la cabecera de su cuerpo, «N» en un uso; con N:x se separan los simbolos que se llaman igual. La
  verdad la comprobo el compilador el 24-dic-2026: renombrar todas las apariciones de un simbolo compila siempre, y dejar una
  sin renombrar no (salvo donde un homonimo la recoge). Es la vara de Bat.MatrizDelMotor: una forma nueva se anade AL FINAL (el
  nombre lleva el numero de la suya). De tests\python\formas_pascal.py. }

interface

type
  TFuentePascal = record
    Nombre, Texto: string;
  end;

  { Una aparicion: linea y columna desde 0. Simbolo es forma/nombre[:x]; Papel, la marca que lleva, o un blanco. }
  TAparicion = record
    Unidad: string;
    Linea, Columna: Integer;
    Nombre, Simbolo: string;
    Papel: Char;
  end;

{ Las unidades y el .dpr, sin las marcas, y todas las apariciones. }
procedure LeeFormas(out AFuentes: TArray<TFuentePascal>; out AVerdad: TArray<TAparicion>);

implementation

uses
  System.SysUtils, System.RegularExpressions;

{$TEXTBLOCK LF}

type
  TForma = record
    Nombre, Interfaz, Implementacion: string;
  end;

var
  Todas: TArray<TForma>;

procedure F(const ANombre, AInterfaz, AImplementacion: string);
begin
  var X: TForma;
  X.Nombre := ANombre;
  X.Interfaz := AInterfaz;
  X.Implementacion := AImplementacion;
  Todas := Todas + [X];
end;

procedure Declara;
begin
  F('tipo_array',
    '''
      type
        «=TV1» = array [0 .. 3] of Integer;
      var
        «=G1»: «TV1»;
      ''',
    '');
  F('tipo_array_dinamico',
    '''
      type
        «=TV2» = array of Integer;
      var
        «=G1»: «TV2»;
      ''',
    '');
  F('tipo_conjunto',
    '''
      type
        «=TE1» = («=e1», «=e2»);
        «=TS1» = set of «TE1»;
      var
        «=G1»: «TS1»;
      ''',
    '');
  F('tipo_funcion',
    '''
      type
        «=TF1» = function(const «=APar1»: Integer): Integer;
      var
        «=G1»: «TF1»;
      ''',
    '');
  F('tipo_metodo',
    '''
      type
        «=TM1» = procedure(«=APar1»: TObject) of object;
      var
        «=G1»: «TM1»;
      ''',
    '');
  F('tipo_referencia',
    '''
      type
        «=TR1» = reference to function(«=APar1»: Integer): Integer;
      var
        «=G1»: «TR1»;
      ''',
    '');
  F('tipo_alias',
    '''
      type
        «=TA1» = Integer;
        «=TA2» = type Integer;
      var
        «=G1»: «TA1»;
        «=G2»: «TA2»;
      ''',
    '');
  F('tipo_subrango',
    '''
      type
        «=TB1» = 1 .. 9;
      var
        «=G1»: «TB1»;
      ''',
    '');
  F('tipo_puntero',
    '''
      type
        «=PC1» = ^«TC1»;
        «=TC1» = record
          «=Campo1»: Integer;
        end;
      var
        «=G1»: «PC1»;
      ''',
    '');
  F('tipo_metaclase',
    '''
      type
        «=TC1» = class
        end;
        «=TCC1» = class of «TC1»;
      var
        «=G1»: «TCC1»;
      ''',
    '');
  F('record_campos',
    '''
      type
        «=TRe1» = record
          «=CX», «=CY»: Integer;
        end;
      procedure «=Usa1»(var «=APar1»: «TRe1»);
      ''',
    '''
      procedure «@Usa1»(var «APar1»: «TRe1»);
      begin
        «APar1».«CX» := «APar1».«CY»;
      end;
      ''');
  F('record_variante',
    '''
      type
        «=TRe1» = record
          case «=Cual1»: Integer of
            0: («=CoInt»: Integer);
            1: («=CoChar»: Char);
        end;
      procedure «=Usa1»(var «=APar1»: «TRe1»);
      ''',
    '''
      procedure «@Usa1»(var «APar1»: «TRe1»);
      begin
        «APar1».«Cual1» := 0;
        «APar1».«CoInt» := 1;
        if «APar1».«CoChar» = #1 then
          Exit;
      end;
      ''');
  F('interfaz',
    '''
      type
        «=IC1» = interface
          function «=Lee1»: Integer;
          procedure «=Pon1»(«=APar1»: Integer);
          property «=Pro1»: Integer read «Lee1» write «Pon1»;
        end;
      procedure «=Usa1»(const «=APar2»: «IC1»);
      ''',
    '''
      procedure «@Usa1»(const «APar2»: «IC1»);
      begin
        «APar2».«Pon1»(«APar2».«Lee1»);
        «APar2».«Pro1» := 2;
      end;
      ''');
  F('interfaz_guid',
    '''
      type
        «=IC1» = interface
          ['{6B0F4E2C-5C1B-4F0A-9A57-0C8E5B8D1A21}']
          function «=Lee1»: Integer;
          procedure «=Pon1»(«=APar1»: Integer);
        end;
      procedure «=Usa1»(const «=APar2»: «IC1»);
      ''',
    '''
      procedure «@Usa1»(const «APar2»: «IC1»);
      begin
        «APar2».«Pon1»(«APar2».«Lee1»);
      end;
      ''');
  F('interfaz_implementada',
    '''
      type
        «=IC1» = interface
          function «=Lee1:i»: Integer;
        end;
        «=TC1» = class(TInterfacedObject, «IC1»)
          function «=Lee1:c»: Integer;
        end;
      procedure «=Usa1»;
      ''',
    '''
      function «TC1».«@Lee1:c»: Integer;
      begin
        Result := 1;
      end;

      procedure «@Usa1»;
      var
        «=L1»: «IC1»;
      begin
        «L1» := «TC1».Create;
        «L1».«Lee1:i»;
      end;
      ''');
  F('resolucion_de_metodo',
    '''
      type
        «=IC1» = interface
          function «=Lee1»: Integer;
        end;
        «=TC1» = class(TInterfacedObject, «IC1»)
          function «IC1».«Lee1» = «Otro1»;
          function «=Otro1»: Integer;
        end;
      procedure «=Usa1»;
      ''',
    '''
      function «TC1».«@Otro1»: Integer;
      begin
        Result := 1;
      end;

      procedure «@Usa1»;
      var
        «=L1»: «IC1»;
      begin
        «L1» := «TC1».Create;
        «L1».«Lee1»;
      end;
      ''');
  F('clase_campos',
    '''
      type
        «=TC1» = class
        strict private
          «=FUno»: Integer;
        private
          «=FDos», «=FTres»: Integer;
        public
          procedure «=Haz1»;
        end;
      ''',
    '''
      procedure «TC1».«@Haz1»;
      begin
        «FUno» := «FDos» + «FTres»;
      end;
      ''');
  F('class_var',
    '''
      type
        «=TC1» = class
          class var «=FCu1»: Integer;
          class function «=Cu1»: Integer; static;
        end;
      ''',
    '''
      class function «TC1».«@Cu1»: Integer;
      begin
        Result := «FCu1»;
      end;
      ''');
  F('class_var_bloque',
    '''
      type
        «=TC1» = class
          class var
            «=FCu1»: Integer;
            «=FCu2»: Integer;
          class function «=Cu1»: Integer; static;
        end;
      ''',
    '''
      class function «TC1».«@Cu1»: Integer;
      begin
        Result := «FCu1» + «FCu2»;
      end;
      ''');
  F('const_de_clase',
    '''
      type
        «=TC1» = class
          const «=CM1» = 5;
          procedure «=Haz1»;
        end;
      ''',
    '''
      procedure «TC1».«@Haz1»;
      begin
        Writeln(«CM1», «TC1».«CM1»);
      end;
      ''');
  F('const_de_clase_bloque',
    '''
      type
        «=TC1» = class
        public
          const
            «=CM1» = 5;
            «=CM2» = 6;
          procedure «=Haz1»;
        end;
      ''',
    '''
      procedure «TC1».«@Haz1»;
      begin
        Writeln(«CM1», «CM2»);
      end;
      ''');
  F('tipo_anidado',
    '''
      type
        «=TC1» = class
        type
          «=TI1» = class
            «=FI1»: Integer;
            procedure «=Haz1»;
          end;
        end;
      ''',
    '''
      procedure «TC1».«TI1».«@Haz1»;
      begin
        «FI1» := 1;
      end;
      ''');
  F('propiedad',
    '''
      type
        «=TC1» = class
        private
          «=FV1»: Integer;
          procedure «=SetV1»(const «=APar1»: Integer);
        public
          property «=V1»: Integer read «FV1» write «SetV1»;
          procedure «=Haz1»;
        end;
      ''',
    '''
      procedure «TC1».«@SetV1»(const «APar1»: Integer);
      begin
        «FV1» := «APar1»;
      end;

      procedure «TC1».«@Haz1»;
      begin
        «V1» := «V1» + 1;
      end;
      ''');
  F('propiedad_indexada',
    '''
      type
        «=TC1» = class
        private
          function «=GetI1»(«=APar1»: Integer): Integer;
        public
          property «=It1»[«=APar2»: Integer]: Integer read «GetI1»; default;
          procedure «=Haz1»;
        end;
      ''',
    '''
      function «TC1».«@GetI1»(«APar1»: Integer): Integer;
      begin
        Result := «APar1»;
      end;

      procedure «TC1».«@Haz1»;
      begin
        Writeln(«It1»[1]);
      end;
      ''');
  F('cabecera_varias_lineas',
    '''
      type
        «=TC1» = class
          procedure «=Largo1»(«=APa»: Integer;
            const «=APb»: string; var «=APc»: Integer;
            out «=APd»: Integer);
        end;
      ''',
    '''
      procedure «TC1».«@Largo1»(«APa»: Integer;
        const «APb»: string; var «APc»: Integer;
        out «APd»: Integer);
      begin
        «APc» := «APa» + Length(«APb»);
        «APd» := «APc»;
      end;
      ''');
  F('parametros_en_linea',
    'procedure «=Usa1»(«=APa», «=APb»: Integer; const «=APc»: string);',
    '''
      procedure «@Usa1»(«APa», «APb»: Integer; const «APc»: string);
      begin
        Writeln(«APa», «APb», «APc»);
      end;
      ''');
  F('parametro_por_defecto',
    'procedure «=Usa1»(«=APa»: Integer = 3);',
    '''
      procedure «@Usa1»(«APa»: Integer);
      begin
        Writeln(«APa»);
      end;
      ''');
  F('sobrecargas',
    '''
      procedure «=Usa1:i»(«=APa:i»: Integer); overload;
      procedure «=Usa1:s»(const «=APa:s»: string); overload;
      ''',
    '''
      procedure «@Usa1:i»(«APa:i»: Integer);
      begin
        «Usa1:s»(IntToStr(«APa:i»));
      end;

      procedure «@Usa1:s»(const «APa:s»: string);
      begin
        if «APa:s» = '' then
          «Usa1:i»(1);
      end;
      ''');
  F('virtual_override',
    '''
      type
        «=TC1» = class
          procedure «=Pi1:b»; virtual;
        end;
        «=TC2» = class(«TC1»)
          procedure «=Pi1:h»; override;
        end;
      ''',
    '''
      procedure «TC1».«@Pi1:b»;
      begin
      end;

      procedure «TC2».«@Pi1:h»;
      begin
        inherited «Pi1:b»;
      end;
      ''');
  F('ayudante_de_record',
    '''
      type
        «=TA1» = type Integer;
        «=TH1» = record helper for «TA1»
          function «=Cua1»: Integer;
        end;
      procedure «=Usa1»;
      ''',
    '''
      function «TH1».«@Cua1»: Integer;
      begin
        Result := Self * 2;
      end;

      procedure «@Usa1»;
      var
        «=L1»: «TA1»;
      begin
        «L1» := 2;
        Writeln(«L1».«Cua1»);
      end;
      ''');
  F('ayudante_de_clase',
    '''
      type
        «=TC1» = class
        end;
        «=TH1» = class helper for «TC1»
          procedure «=Tri1»;
        end;
      procedure «=Usa1»(«=APa»: «TC1»);
      ''',
    '''
      procedure «TH1».«@Tri1»;
      begin
      end;

      procedure «@Usa1»(«APa»: «TC1»);
      begin
        «APa».«Tri1»;
      end;
      ''');
  F('clase_generica',
    '''
      type
        «=TG1»<«=T»> = class
        private
          «=FIt1»: «T»;
        public
          procedure «=Mete1»(const «=APa»: «T»);
          function «=Saca1»: «T»;
        end;
      ''',
    '''
      procedure «TG1»<«T»>.«@Mete1»(const «APa»: «T»);
      begin
        «FIt1» := «APa»;
      end;

      function «TG1»<«T»>.«@Saca1»: «T»;
      begin
        Result := «FIt1»;
      end;
      ''');
  F('metodo_generico',
    '''
      type
        «=TC1» = class
          function «=Ge1»<«=TT»>(const «=APa»: «TT»): «TT»;
        end;
      ''',
    '''
      function «TC1».«@Ge1»<«TT»>(const «APa»: «TT»): «TT»;
      begin
        Result := «APa»;
      end;
      ''');
  F('generica_usada',
    '''
      type
        «=TG1»<«=T»> = class
          «=FIt1»: «T»;
        end;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=L1»: «TG1»<Integer>;
      begin
        «L1» := «TG1»<Integer>.Create;
        «L1».«FIt1» := 1;
        «L1».Free;
      end;
      ''');
  F('adelanto_de_clase',
    '''
      type
        «~TC1» = class;
        «=TC2» = class
          «=F1»: «TC1»;
        end;
        «=TC1» = class
        end;
      ''',
    '');
  F('adelanto_de_rutina',
    '',
    '''
      function «=Ade1»(«=APa»: Integer): Integer; forward;

      function «=Otra1»: Integer;
      begin
        Result := «Ade1»(1);
      end;

      function «@Ade1»(«APa»: Integer): Integer;
      begin
        Result := «APa»;
        if «APa» > 9 then
          Result := «Otra1»;
      end;
      ''');
  F('rutina_anidada',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      var
        «=L1»: Integer;

        procedure «=Ani1»(«=APa»: Integer);
        const
          «=CL1» = 2;
        var
          «=L2»: Integer;
        begin
          «L2» := «APa» * «CL1» + «L1»;
          Writeln(«L2»);
        end;

      begin
        «L1» := 1;
        «Ani1»(«L1»);
      end;
      ''');
  F('locales',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      const
        «=CL1» = 1;
      type
        «=TL1» = record
          «=XL1»: Integer;
        end;
      var
        «=L1», «=L2»: Integer;
        «=L3»: «TL1»;
      begin
        «L1» := «CL1»;
        «L2» := «L1»;
        «L3».«XL1» := «L2»;
        Writeln(«L3».«XL1»);
      end;
      ''');
  F('var_en_linea',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      begin
        var «=L1» := 1;
        var «=L2»: Integer := «L1»;
        const «=CL1» = 4;
        Writeln(«L1» + «L2» + «CL1»);
      end;
      ''');
  F('for_var',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      begin
        for var «=IF1» := 0 to 2 do
          Writeln(«IF1»);
        for var «=CH1» in 'abc' do
          Writeln(«CH1»);
      end;
      ''');
  F('for_var_con_tipo',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      begin
        for var «=IF1»: Integer := 0 to 2 do
        begin
          Writeln(«IF1»);
          Writeln(«IF1» + 1);
        end;
      end;
      ''');
  F('anonima',
    '''
      type
        «=TR1» = reference to function(«=AN1»: Integer): Integer;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=L1»: «TR1»;
        «=L2»: Integer;
      begin
        «L2» := 1;
        «L1» := function(«=APa»: Integer): Integer
          var
            «=LA1»: Integer;
          begin
            «LA1» := «APa» + «L2»;
            Result := «LA1»;
          end;
        Writeln(«L1»(1));
      end;
      ''');
  F('excepcion',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      begin
        try
          Writeln('x');
        except
          on «=E1»: Exception do
            Writeln(«E1».Message);
        end;
      end;
      ''');
  F('etiqueta',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      label
        «=Et1»;
      begin
        goto «Et1»;
      «Et1»:
        Writeln('x');
      end;
      ''');
  F('with',
    '''
      type
        «=TRe1» = record
          «=CX»: Integer;
        end;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=L1»: «TRe1»;
      begin
        with «L1» do
          «CX» := 1;
        Writeln(«L1».«CX»);
      end;
      ''');
  F('constantes',
    '''
      const
        «=CO1» = 1;
        «=CO2»: Integer = 2;
        «=CO3» = «CO1» + 1;
      resourcestring
        «=RS1» = 'x';
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      begin
        Writeln(«CO1», «CO2», «CO3», «RS1»);
      end;
      ''');
  F('variables',
    '''
      var
        «=G1»: Integer;
        «=G2», «=G3»: Integer;
      threadvar
        «=G4»: Integer;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      begin
        «G1» := «G2» + «G3» + «G4»;
      end;
      ''');
  F('enumerado',
    '''
      {$SCOPEDENUMS ON}
      type
        «=TE1» = («=Uno1», «=Dos1»);
      {$SCOPEDENUMS OFF}
      type
        «=TE2» = («=zUno», «=zDos», «=zTres»);
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=L1»: «TE2»;
      begin
        «L1» := «zDos»;
        case «L1» of
          «zUno», «zTres»: Writeln(1);
          «TE2».«zDos»: Writeln(Ord(«TE1».«Dos1»));
        end;
      end;
      ''');
  F('operador',
    '''
      type
        «=TRe1» = record
          «=CX»: Integer;
          class operator Add(const «=APa», «=APb»: «TRe1»): «TRe1»;
        end;
      ''',
    '''
      class operator «TRe1».Add(const «APa», «APb»: «TRe1»): «TRe1»;
      begin
        Result.«CX» := «APa».«CX» + «APb».«CX»;
      end;
      ''');
  F('constructor_destructor',
    '''
      type
        «=TC1» = class
          constructor «=Crea1»(«=APa»: Integer);
          destructor Destroy; override;
        end;
      procedure «=Usa1»;
      ''',
    '''
      constructor «TC1».«@Crea1»(«APa»: Integer);
      begin
        Writeln(«APa»);
      end;

      destructor «TC1».Destroy;
      begin
        inherited;
      end;

      procedure «@Usa1»;
      begin
        «TC1».«Crea1»(1).Free;
      end;
      ''');
  F('externa',
    '''
      procedure «=Due1»(«=APa»: Cardinal); stdcall; external 'kernel32.dll' name 'Sleep';
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      begin
        «Due1»(0);
      end;
      ''');
  F('absolute',
    '''
      var
        «=G1»: Integer;
        «=G2»: Integer absolute «G1»;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      begin
        «G2» := «G1»;
      end;
      ''');
  F('solo_implementation',
    '',
    '''
      type
        «=TP1» = class
          «=FP1»: Integer;
        end;

      var
        «=GP1»: «TP1»;

      procedure «=Pri1»;
      begin
        «GP1» := «TP1».Create;
        «GP1».«FP1» := 1;
      end;

      initialization
        «Pri1»;
      ''');
  F('campo_y_variable',
    '''
      type
        «=TC1» = class
        private
          «=Niv:f»: Integer;
        public
          procedure «=Haz1»;
        end;
      var
        «=Niv:g»: Integer;
      procedure «=Usa1»;
      ''',
    '''
      procedure «TC1».«@Haz1»;
      begin
        «Niv:f» := 1;
      end;

      procedure «@Usa1»;
      begin
        «Niv:g» := 2;
      end;
      ''');
  F('campo_y_constante',
    '''
      const
        «=Niv:k» = 7;
      type
        «=TC1» = class
          «=Niv:f»: Integer;
          procedure «=Haz1»;
        end;
      procedure «=Usa1»;
      ''',
    '''
      procedure «TC1».«@Haz1»;
      begin
        «Niv:f» := 1;
      end;

      procedure «@Usa1»;
      begin
        Writeln(«Niv:k»);
      end;
      ''');
  F('campo_y_parametro',
    '''
      type
        «=TC1» = class
        private
          «=Niv:f»: Integer;
        public
          procedure «=Pon1»(«=Niv:p»: Integer);
        end;
      ''',
    '''
      procedure «TC1».«@Pon1»(«Niv:p»: Integer);
      begin
        Self.«Niv:f» := «Niv:p»;
      end;
      ''');
  F('local_y_global',
    '''
      var
        «=Niv:g»: Integer;
      procedure «=Usa1»;
      procedure «=Usa2»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=Niv:l»: Integer;
      begin
        «Niv:l» := 1;
        Writeln(«Niv:l»);
      end;

      procedure «@Usa2»;
      begin
        «Niv:g» := 2;
      end;
      ''');
  F('records_en_una_linea',
    '''
      type
        «=TRa» = record «=CX:a»: Integer; end; «=TRb» = record «=CX:b»: Integer; end;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=L1»: «TRa»;
        «=L2»: «TRb»;
      begin
        «L1».«CX:a» := 1;
        «L2».«CX:b» := «L1».«CX:a»;
        Writeln(«L2».«CX:b»);
      end;
      ''');
  F('parametro_como_rutina',
    '''
      procedure «=Eco:r»(«=Eco:p»: Integer);
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Eco:r»(«Eco:p»: Integer);
      begin
        Writeln(«Eco:p»);
      end;

      procedure «@Usa1»;
      begin
        «Eco:r»(1);
      end;
      ''');
  F('for_var_dos_bucles',
    '''
      procedure «=Usa1»;
      procedure «=Usa2»;
      ''',
    '''
      procedure «@Usa1»;
      begin
        for var «=I:a» := 0 to 2 do
          Writeln(«I:a»);
        for var «=I:b» := 0 to 2 do
          Writeln(«I:b»);
      end;

      procedure «@Usa2»;
      begin
        for var «=I:c» := 0 to 2 do
          Writeln(«I:c»);
      end;
      ''');
  F('for_var_sin_uso',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      begin
        for var «=I1» := 0 to 2 do
          Writeln('x');
      end;
      ''');
  F('var_y_uso_en_la_linea',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      begin
        var «=L1» := 1; Writeln(«L1»);
        var «=L2» := «L1» + 1; Inc(«L2», «L1»); Writeln(«L2»);
      end;
      ''');
  F('tipos_anidados',
    '''
      type
        «=TC1» = class
        type
          «=TI:a» = array of Integer;
        var
          «=F1»: «TI:a»;
        end;
        «=TC2» = class
        type
          «=TI:b» = array of string;
        var
          «=F2»: «TI:b»;
        end;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=L1»: «TC1».«TI:a»;
        «=L2»: «TC2».«TI:b»;
      begin
        SetLength(«L1», 1);
        SetLength(«L2», Length(«L1»));
        Writeln(Length(«L2»));
      end;
      ''');
  F('etiquetas',
    '''
      procedure «=Usa1»;
      procedure «=Usa2»;
      ''',
    '''
      procedure «@Usa1»;
      label
        «=Et:a»;
      begin
        goto «Et:a»;
      «Et:a»:
        Writeln('x');
      end;

      procedure «@Usa2»;
      label
        «=Et:b»;
      begin
        goto «Et:b»;
      «Et:b»:
        Writeln('y');
      end;
      ''');
  F('constantes_de_clase',
    '''
      type
        «=TC1» = class
          const «=CM:a» = 5;
          procedure «=Haz1»;
        end;
        «=TC2» = class
          const «=CM:b» = 6;
          procedure «=Haz2»;
        end;
      ''',
    '''
      procedure «TC1».«@Haz1»;
      begin
        Writeln(«CM:a», «TC2».«CM:b»);
      end;

      procedure «TC2».«@Haz2»;
      begin
        Writeln(«CM:b», «TC1».«CM:a»);
      end;
      ''');
  F('excepciones',
    '''
      procedure «=Usa1»;
      procedure «=Usa2»;
      ''',
    '''
      procedure «@Usa1»;
      begin
        try
          Writeln('x');
        except
          on «=E:a»: EConvertError do
            Writeln(«E:a».Message);
          on «=E:b»: Exception do
            Writeln(«E:b».Message);
        end;
      end;

      procedure «@Usa2»;
      begin
        try
          Writeln('x');
        except
          on «=E:c»: Exception do
            Writeln(«E:c».Message);
        end;
      end;
      ''');
  F('parametros_iguales',
    '''
      procedure «=Usa1»(«=AX:a»: Integer);
      procedure «=Usa2»(«=AX:b»: Integer);
      ''',
    '''
      procedure «@Usa1»(«AX:a»: Integer);
      begin
        Writeln(«AX:a»);
      end;

      procedure «@Usa2»(«AX:b»: Integer);
      begin
        «Usa1»(«AX:b»);
      end;
      ''');
  F('parametro_sin_uso',
    'procedure «=Usa1»(«=AX»: Integer);',
    '''
      procedure «@Usa1»(«AX»: Integer);
      begin
        Writeln('x');
      end;
      ''');
  F('metodos_iguales',
    '''
      type
        «=TC1» = class
          procedure «=Haz:a»;
        end;
        «=TC2» = class
          procedure «=Haz:b»;
        end;
      procedure «=Usa1»(«=A1»: «TC1»; «=A2»: «TC2»);
      ''',
    '''
      procedure «TC1».«@Haz:a»;
      begin
        Writeln('a');
      end;

      procedure «TC2».«@Haz:b»;
      begin
        Writeln('b');
      end;

      procedure «@Usa1»(«A1»: «TC1»; «A2»: «TC2»);
      begin
        «A1».«Haz:a»;
        «A2».«Haz:b»;
      end;
      ''');
  F('interfaces_iguales',
    '''
      type
        «=IC1» = interface
          function «=Lee:a»: Integer;
          property «=Pro:a»: Integer read «Lee:a»;
        end;
        «=IC2» = interface
          function «=Lee:b»: Integer;
          property «=Pro:b»: Integer read «Lee:b»;
        end;
      procedure «=Usa1»(const «=A1»: «IC1»; const «=A2»: «IC2»);
      ''',
    '''
      procedure «@Usa1»(const «A1»: «IC1»; const «A2»: «IC2»);
      begin
        Writeln(«A1».«Pro:a», «A2».«Pro:b»);
        Writeln(«A1».«Lee:a», «A2».«Lee:b»);
      end;
      ''');
  F('anidadas_iguales',
    '''
      procedure «=Usa1»;
      procedure «=Usa2»;
      ''',
    '''
      procedure «@Usa1»;

        procedure «=Ani:a»;
        begin
          Writeln('a');
        end;

      begin
        «Ani:a»;
      end;

      procedure «@Usa2»;

        procedure «=Ani:b»;
        begin
          Writeln('b');
        end;

      begin
        «Ani:b»;
      end;
      ''');
  F('anidada_como_global',
    '''
      procedure «=Ani:g»;
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Ani:g»;
      begin
        Writeln('g');
      end;

      procedure «@Usa1»;

        procedure «=Ani:n»;
        begin
          Writeln('n');
        end;

      begin
        «Ani:n»;
      end;
      ''');
  F('clase_como_unidad',
    '''
      type
        «=TC1» = class
          «=Tam»: Integer;
        end;
      procedure «=Usa1»(«=A1»: «TC1»);
      ''',
    '''
      procedure «@Usa1»(«A1»: «TC1»);
      begin
        // Tam aqui es un comentario
        «A1».«Tam» := Length('Tam');
        if «A1».«Tam» > 0 then
          Writeln('Tam ', «A1».«Tam»);
      end;
      ''');
  F('nombre_en_comentario',
    '''
      type
        { Tx, el tipo Tx de aqui }
        «=Tx» = array of Integer; // Tx
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      var
        «=L1»: «Tx»; { Tx } 
      begin
        SetLength(«L1», 1); // Tx
      end;
      ''');
  F('largas_sobrecargadas',
    '''
      type
        «=TC1» = class
          procedure «=Pon:i»(«=AV:i»: Integer;
            «=AW:i»: Integer); overload;
          procedure «=Pon:s»(«=AV:s»: string;
            «=AW:s»: Integer); overload;
          procedure «=Usa1»;
        end;
      ''',
    '''
      procedure «TC1».«@Pon:i»(«AV:i»: Integer;
        «AW:i»: Integer);
      begin
        Writeln(«AV:i» + «AW:i»);
      end;

      procedure «TC1».«@Pon:s»(«AV:s»: string;
        «AW:s»: Integer);
      begin
        Writeln(«AV:s», «AW:s»);
      end;

      procedure «TC1».«@Usa1»;
      begin
        «Pon:i»(1, 2);
        «Pon:s»('a', 2);
      end;
      ''');
  F('llamada_partida',
    '''
      type
        «=TC1» = class
          procedure «=Pon1»(«=AV:a»: Integer;
            const «=AW:a»: string);
          procedure «=Usa1»(«=AV:b»: Integer;
            const «=AW:b»: string);
        end;
      ''',
    '''
      procedure «TC1».«@Pon1»(«AV:a»: Integer;
        const «AW:a»: string);
      begin
        Writeln(«AV:a», «AW:a»);
      end;

      procedure «TC1».«@Usa1»(«AV:b»: Integer;
        const «AW:b»: string);
      begin
        «Pon1»(
          «AV:b»,
          «AW:b»);
        if («AV:b» > 1) or
          («AW:b» = '') then
          «Pon1»(«AV:b»,
            «AW:b»);
      end;
      ''');
  F('excepciones_anidadas',
    'procedure «=Usa1»;',
    '''
      procedure «@Usa1»;
      begin
        try
          Writeln('x');
        except
          on «=E:a»: EConvertError do
            Writeln(«E:a».Message);
          on «=E:b»: Exception do
          begin
            try
              Writeln(«E:b».Message);
            except
              on «=E:c»: EAbort do
                Writeln(«E:c».Message);
              on «=E:d»: Exception do begin Writeln(«E:d».Message); end;
            end;
            if «E:b».Message = '' then
              Writeln(«E:b».ClassName);
          end;
        end;
      end;
      ''');
  // el 'on EClase do' SIN variable nombra la clase: no declara nada (revisor de la 1.38: se tomaba por una declaracion)
  F('on_sin_variable',
    '''
      type
        «=EMio1» = class(Exception);
      procedure «=Usa1»;
      ''',
    '''
      procedure «@Usa1»;
      begin
        try
          raise «EMio1».Create('x');
        except
          on «EMio1» do
            Writeln('mio');
          on EConvertError do
            Writeln('rtl');
        end;
      end;
      ''');
end;

procedure LeeFormas(out AFuentes: TArray<TFuentePascal>; out AVerdad: TArray<TAparicion>);
var
  Fuente: TFuentePascal;
begin
  if Todas = nil then
    Declara;
  AFuentes := nil;
  AVerdad := nil;
  var Marca := TRegEx.Create('«([=@~]?)([A-Za-z_]\w*)(?::(\w+))?»');
  var Usa := '';
  for var K := 0 to High(Todas) do
  begin
    var X := Todas[K];
    Fuente.Nombre := 'UF_' + X.Nombre + '.pas';
    var Lineas := Format('unit UF_%s;'#10#10'interface'#10#10'uses'#10'  System.SysUtils;'#10#10'%s'#10#10'implementation'#10#10'%s'#10#10'end.'#10,
      [X.Nombre, X.Interfaz, X.Implementacion]).Split([#10]);
    for var I := 0 to High(Lineas) do
    begin
      var Nueva := '';
      var Ultimo := 1;
      for var M in Marca.Matches(Lineas[I]) do
      begin
        Nueva := Nueva + Copy(Lineas[I], Ultimo, M.Index - Ultimo);
        Ultimo := M.Index + M.Length;
        var A: TAparicion;
        A.Unidad := Fuente.Nombre;
        A.Linea := I;
        A.Columna := Length(Nueva);
        A.Nombre := M.Groups[2].Value + Format('_%.2d', [K]); // unico por forma: ninguna mira a otra
        A.Simbolo := X.Nombre + '/' + M.Groups[2].Value;
        if M.Groups.Count > 3 then
          A.Simbolo := A.Simbolo + ':' + M.Groups[3].Value;
        A.Papel := (M.Groups[1].Value + ' ')[1];
        AVerdad := AVerdad + [A];
        Nueva := Nueva + A.Nombre;
      end;
      Lineas[I] := Nueva + Copy(Lineas[I], Ultimo);
    end;
    Fuente.Texto := string.Join(#10, Lineas);
    AFuentes := AFuentes + [Fuente];
    Usa := Usa + Format('  UF_%s in ''UF_%0:s.pas'','#10, [X.Nombre]);
  end;
  Fuente.Nombre := 'Matriz.dpr';
  Fuente.Texto := 'program Matriz;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  System.SysUtils,'#10 + Usa.TrimRight([',', #10]) +
    ';'#10#10'begin'#10'end.'#10;
  AFuentes := AFuentes + [Fuente];
end;

end.
