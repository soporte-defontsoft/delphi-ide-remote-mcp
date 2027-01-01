unit Bat.BancoRename;

{ El banco del renombrado, con el COMPILADOR de juez. Cada caso es un proyecto pequeno hecho para romper un rename. Se compila y
  se ejecuta ANTES, se renombra (mode=apply) y se compila y se ejecuta DESPUES. El veredicto no sale de un texto de la respuesta:

  aplicado       el programa sigue compilando y escribe lo MISMO
  dicho          se aplico, ya no compila o escribe otra cosa, y la respuesta LO DICE: el compilador, que compila el proyecto
                 antes y despues, dio el sitio y el motivo (compilerFindings, RENAME-043)
  sin comprobar  ...y la respuesta dice que el compilador NO pudo comprobarlo (compilerChecked=false, RENAME-045) y manda
                 compilar, o que la unidad es suelta y solo se miro su carpeta (RENAME-040)
  por mirar      ...y lo que ya no va es un nombre escrito en una cadena que el programa busca al ejecutar: la respuesta la pone
                 para mirar, con su linea (RENAME-051, desde la 1.41; antes, negado: RENAME-020)
  roto           ...y nadie lo dijo
  negado         no se aplico (y entonces no puede haber escrito nada)

  David, 24-dic-2026: "compilas el proyecto y si te falta algo por renombrar, pues te van a salir toda la lista de lo que te
  falta". Un rename no se deshace: lo que rompe se DICE, como en el IDE, y quien renombra lo arregla. Lo que no puede quedar es
  roto y callado. De tests\python\test_banco_del_rename_138.py.

  B0 los proyectos de los casos compilan antes de tocarlos
  B1 ningun rename se aplica y rompe SIN DECIRLO, fuera de ROTOS_CONOCIDOS
  B2 ...y esa lista esta al dia: lo que ya no rompe callado sale de ella (deuda declarada, que solo encoge)
  B2b los que rompe diciendo que el compilador no lo comprobo, los de SIN_COMPROBAR y ninguno mas
  B2c los que rompe por una cadena, los de POR_MIRAR y ninguno mas, y en cada uno la respuesta nombra su linea
  B3 un rename negado no escribe nada
  B4 los que se aplicaban bien se siguen aplicando (APLICAN): arreglar uno roto no puede costar negar uno bueno
  B4b ...y son todos los que se aplican: uno que no esta en la lista podria dejar de aplicarse sin que nadie lo viera
  B7 se niegan los de siempre: uno mas es un rename que se perdio, y uno menos, uno que se gano y hay que mirar
  B5 el compilador no avisa en falso: uno que queda igual no trae nada suyo
  B6 un rename que dice que se aplico ha cambiado algun fichero

  BANCO_TABLA=1 escribe el veredicto de cada caso. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.StrUtils, System.Hash, System.RegularExpressions,
  System.Generics.Collections, Bat.Arnes, Bat.BancoRename.Proyectos, Lsp.Texts;

const
  { Los que se aplican, rompen y NADIE lo dice, por su causa: el compilador compila igual y no lo ve - lo que exporta una DLL, un
    nombre leido por RTTI o por OLE, o escrito en una cadena de una libreria -. Y c5/dos_en_carpeta, FUERA DEL ALCANCE (David,
    24-dic-2026): otro proyecto en la misma carpeta, sin project group; con el grupo (c5/dos_en_carpeta_all), en los dos }
  ROTOS_CONOCIDOS: TArray<string> = ['c3/exports', 'c7/json_campo', 'c10/ole_real', 'c12/cadena_en_libreria', 'c12/exports_dll', 'c5/dos_en_carpeta'];
  { ...y los que rompen y la respuesta dice que el compilador NO pudo comprobarlo: un proyecto que lee de fuera de las raices (la
    puerta del build lo niega) y un .dpr sin .dproj (suelto) }
  SIN_COMPROBAR: TArray<string> = ['c5/uso_fuera_jaula', 'c5/uso_fuera_sp', 'c11/sin_dproj', 'c11/sin_dproj_dpr'];
  // ...y los que rompen porque el nombre va tambien en una cadena que se busca al ejecutar; y lo que lleva la linea que la
  // respuesta tiene que poner para mirar (RENAME-051; B1 de la 1.41: hasta entonces se negaban)
  POR_MIRAR: TArray<string> = ['c12/cadena_misma_carpeta', 'c8/cadena_getfield'];
  SU_CADENA: TArray<string> = ['''AlIniciar''', 'GetField(''Valor'')'];
  { Los que se aplican y el programa queda igual, TODOS: uno nuevo entra aqui, o nadie lo guarda (el 28-dic-2026 eran 7) }
  APLICAN: TArray<string> = [
    'c2/atrib_nombre_entero', 'c2/cabecera_partida', 'c2/cabecera_partida_impl', 'c2/ifdef_descuadra', 'c2/param_sobrecarga1',
    'c2/param_sobrecarga2', 'c2/sobrecarga_una', 'c3/cabecera_partida_impl', 'c3/ifdef_mitad', 'c3/miembro_choca_hija',
    'c3/prop_republicada', 'c3/prop_republicada_sp', 'c4/cadena_multilinea', 'c4/fam_generica', 'c4/fam_med_generica',
    'c4/fam_normal', 'c4/fam_partida', 'c4/for_var_dos', 'c4/for_var_uno', 'c4/on_e_segundo', 'c4/on_e_tapa_campo',
    'c4/on_e_unico', 'c4/t_array', 'c4/t_classprop', 'c4/t_defaultprop', 'c4/t_forward', 'c4/t_gato', 'c4/t_getter',
    'c4/t_nodo', 'c4/t_puntero', 'c4/t_tipofn', 'c4/t_variante', 'c5/dos_en_carpeta_all', 'c5/fam2_control',
    'c5/fam2_partida', 'c6/form_dato', 'c6/form_dato_tag', 'c7/external_name', 'c7/if_const', 'c7/if_otra_unidad',
    'c8/captura_uses_antes', 'c8/if_const_bool', 'c8/if_const_eq', 'c8/if_const_lt', 'c9/ole_nombrado',
    'c9/sobrecarga_global_rtl', 'c9/sobrecarga_rtl', 'c9/with_rtl', 'c11/ifdef_begin_doble', 'c11/ifdef_end_doble',
    'c11/local_a_nombre_usado_por_with', 'c11/main_en_otra_carpeta', 'c11/main_en_otra_carpeta_dpr',
    'c11/main_en_otra_carpeta_ub', 'c13/suelta_uso_en_inc', 'c13/suelta_uso_en_writeln', 'c14/alias2_a', 'c14/alias2_c',
    'c14/alias_a', 'c14/alias_c', 'c14/anid2_a', 'c14/anid_a', 'c14/campo2', 'c14/capas_b', 'c14/capas_c', 'c14/capas_c2',
    'c14/crtp', 'c14/crtp_uso', 'c14/dos_b', 'c14/dos_c', 'c14/enlinea', 'c14/fw_crtp', 'c14/fw_crtp_uso', 'c14/fw_entera',
    'c14/fw_forward', 'c14/fwn_entera', 'c14/fwn_forward', 'c14/gen_g', 'c14/genpar', 'c14/genpar0', 'c14/genpar0_i',
    'c14/genpar_i', 'c14/grupo_a', 'c14/grupo_c', 'c14/homo_a', 'c14/konst', 'c14/konst2', 'c14/local_a', 'c14/local_c',
    'c14/local_y', 'c14/local_z', 'c14/met_tipo', 'c14/miem_a', 'c14/miem_p', 'c14/miem_t', 'c14/prop_base',
    'c14/prop_redecl', 'c14/raro_a', 'c14/raro_c', 'c15/cadena_a', 'c15/cadena_c', 'c15/cadena_d', 'c15/gen_c',
    'c15/hereda_a', 'c15/hereda_c', 'c15/partido_a', 'c15/partido_c', 'c15/ricas_a', 'c15/ricas_c', 'c15/rtl_a',
    'c15/soltipo_a', 'c15/soltipo_c', 'c15/tipo_a', 'c15/tipo_c', 'c15/tipo_igual', 'c15/tipo_igual_t', 'c16/amp_campo',
    'c16/amp_metodo', 'c16/ayuda_alias', 'c16/ayuda_metodo', 'c16/ayuda_tipo', 'c16/constructor_virtual', 'c16/gen_clase',
    'c16/gen_defecto', 'c16/gen_lector', 'c16/global_valor', 'c16/heredado', 'c16/metaclase', 'c16/metodo_valor',
    'c16/prop_escritor', 'c16/prop_lector', 'c16/tapa_impl_a', 'c16/tapa_impl_b', 'c16/tapa_propio_a', 'c16/tapa_propio_d'];
  { ...y los que se niegan. Los demas se aplican y la respuesta dice lo que rompen }
  NIEGAN: TArray<string> = [
    'c1/external', 'c1/itf_misma_carpeta', 'c1/itf_searchpath_clase', 'c2/generico_lista_gen', 'c2/generico_lista_propia',
    'c2/generico_lista_propia_sp', 'c2/generico_tpair', 'c2/nombre_programa', 'c2/unidad_desde_cualif',
    'c2/unidad_desde_unit', 'c2/unidad_desde_uses', 'c3/ifdef_dos_decl', 'c3/inc_compartido', 'c3/nombre_programa',
    'c3/unidad_sin_in_cualif', 'c3/unidad_sin_in_uses', 'c4/resolucion_cls', 'c4/resolucion_itf', 'c4/t_variante_bytes',
    'c5/prop_rtl', 'c6/form_manejador', 'c6/raiz_tapada_global', 'c7/external_dpr', 'c7/external_impl', 'c7/generico_solo',
    'c7/tpair_en_su_unidad', 'c7/unidad_puntos', 'c7/unidad_puntos_unit', 'c7/unidad_unit_sin_in',
    'c8/if_sizeof', 'c9/calificado_rtl', 'c9/hija_tlist_generica', 'c9/nodo_anidado', 'c9/variante_miembro',
    'c10/coste_250', 'c11/param_en_inc', 'c13/suelta_with', 'c14/anid2_c', 'c14/anid_c',
    'c14/gen_a', 'c14/homo_b', 'c14/intfdecl', 'c14/kalias_b', 'c14/kalias_e', 'c15/gen_a', 'c16/amp_campo_uso',
    'c16/enum_anidado', 'c16/enum_anidado_uso', 'c16/enum_scoped', 'c16/enum_scoped_uso', 'c16/gen_prop', 'c16/prop_stored'];
  { El programa escribe el nombre de la clase que se renombra: escribe otra cosa, y esta bien }
  CAMBIA_SU_SALIDA: TArray<string> = ['c6/raiz_variable', 'c6/raiz_clase'];

type
  TVeredicto = (vSinMedir, vFixture, vAplicado, vAplicadoYAvisado, vAplicadoSinEscribir, vDicho, vSinComprobar, vPorMirar, vRoto, vNegado,
    vNegadoYEscribio);

const
  NOMBRE_DE: array[TVeredicto] of string = ('sin medir', 'fixture', 'aplicado', 'aplicado y avisado', 'aplicado sin escribir', 'dicho',
    'sin comprobar', 'por mirar', 'roto', 'negado', 'negado y escribio');

type
  { Un caso, en sus tres pasos. }
  TMedida = class
  strict private
    FCaso: TCasoDeRename;
    FBase: string;
    FAntes, FEscribio: TArray<string>;
    FFoto: TDictionary<string, string>;
    FRespuesta: string;
    procedure Paso(AHace: TProc);
    function Fotografia: TDictionary<string, string>;
    procedure Dictamina(AVeredicto: TVeredicto; const ADetalle: string);
  public
    Veredicto: TVeredicto;
    Detalle: string;
    constructor Create(const ACaso: TCasoDeRename; const AJaula: string);
    destructor Destroy; override;
    procedure Prepara;                       // se escribe, se compila y se ejecuta
    procedure Renombra(ACliente: TCliente);
    procedure Juzga;                         // se compila y se ejecuta otra vez
    property Caso: TCasoDeRename read FCaso;
  end;

constructor TMedida.Create(const ACaso: TCasoDeRename; const AJaula: string);
begin
  inherited Create;
  FCaso := ACaso;
  FBase := AJaula + '\' + ACaso.Clave.Replace('/', '_');
end;

destructor TMedida.Destroy;
begin
  FFoto.Free;
  inherited;
end;

{ El caso que no se pudo medir cuenta como fixture malo, con su porque; y al ya dictaminado no se le hace nada mas. }
procedure TMedida.Paso(AHace: TProc);
begin
  if Veredicto = vSinMedir then
    try
      AHace();
    except
      on E: Exception do
        Dictamina(vFixture, E.ClassName + ': ' + Copy(E.Message, 1, 300));
    end;
end;

procedure TMedida.Dictamina(AVeredicto: TVeredicto; const ADetalle: string);
begin
  Veredicto := AVeredicto;
  Detalle := ADetalle;
end;

{ Cada fichero del caso y lo que lleva: lo que hay detras de un cambio. Sin lo nuestro ni lo compilado. }
function TMedida.Fotografia: TDictionary<string, string>;
begin
  Result := TDictionary<string, string>.Create;
  for var F in TDirectory.GetFiles(FBase, '*', TSearchOption.soAllDirectories) do
    if not F.Contains('__delphi') and not F.Contains('\_out\') then
      Result.Add(F.Substring(Length(FBase) + 1), THashMD5.GetHashStringFromFile(F));
end;

procedure TMedida.Prepara;
begin
  Paso(
    procedure
    begin
      FCaso.Proyecto.Escribe(FBase);
      FAntes := FCaso.Proyecto.LoQueHace(FBase, [FCaso.Nombre, FCaso.Nuevo]);
      // (uno que no se deja ejecutar no mide nada: dos fallos iguales parecian "queda igual")
      for var A in FAntes do
        if A.Contains(NO_COMPILA.Trim) or A.Contains(NO_EJECUTA.Trim) then
          Dictamina(vFixture, Junta(FAntes));
      if FCaso.EnGrupo then
        FCaso.Proyecto.EscribeGrupo(FBase);
      FFoto := Fotografia;
    end);
end;

procedure TMedida.Renombra(ACliente: TCliente);
begin
  Paso(
    procedure
    begin
      var Ruta := FBase + '\' + FCaso.Fichero.Replace('/', '\');
      var Lineas := TFile.ReadAllText(Ruta, TEncoding.UTF8).Replace(#13, '').Split([#10]);
      var K := 0;
      while not Lineas[K].Contains(FCaso.Trozo) do
        Inc(K);
      var Desde := Lineas[K].IndexOf(FCaso.Trozo);
      // en su segunda letra: un cursor dentro del nombre, no solo delante
      var Col := Desde + TRegEx.Match(Lineas[K].Substring(Desde), '(?i)(?<!\w)' + TRegEx.Escape(FCaso.Nombre) + '(?!\w)').Index - 1 +
        Ord(Length(FCaso.Nombre) > 1);
      FRespuesta := ACliente.Call('delphi_rename_symbol', ['path', Ruta, 'line', K, 'character', Col, 'newname', FCaso.Nuevo,
        'mode', 'apply'], 200);
      var Despues := Fotografia;
      try
        for var P in Despues do
        begin
          var Era: string;
          if not FFoto.TryGetValue(P.Key, Era) or (Era <> P.Value) then
            FEscribio := FEscribio + [P.Key];
        end;
      finally
        Despues.Free;
      end;
      if not TJson.De(FRespuesta)['applied'].Si then
        if FEscribio <> nil then
          Dictamina(vNegadoYEscribio, Junta(FEscribio) + ' ' + Copy(FRespuesta, 1, 300))
        else
          Dictamina(vNegado, Copy(FRespuesta, 1, 300));
    end);
end;

procedure TMedida.Juzga;
begin
  Paso(
    procedure
    begin
      var Despues := FCaso.Proyecto.LoQueHace(FBase, [FCaso.Nombre, FCaso.Nuevo]);
      var J := TJson.De(FRespuesta);
      var Dice: TArray<string> := nil;
      for var H in J['compilerFindings'].Lista do
        Dice := Dice + [Format('%s:%s %s', [TPath.GetFileName(H['path'].Txt + H['file'].Txt), H['line'].Txt, H['says'].Txt])];
      var Igual := string.Join(#10, FAntes) = string.Join(#10, Despues);
      var Que := Format('antes %s / despues %s / dice %s', [Junta(FAntes), Junta(Despues), Junta(Dice, 3)]);
      // (aplicado y sin cambiar un fichero no es un exito aunque el programa escriba lo mismo)
      if FEscribio = nil then
        Dictamina(vAplicadoSinEscribir, Junta(FAntes) + ' ' + Copy(FRespuesta, 1, 300))
      else if Igual and (Dice <> nil) then
        Dictamina(vAplicadoYAvisado, Que)
      else if Igual then
        Dictamina(vAplicado, Que)
      else if Dice <> nil then
        Dictamina(vDicho, Que)
      // (RENAME-040: "renamed in its own folder, the only place looked at... A unit elsewhere that uses it keeps the old name")
      else if (J['compilerChecked'].No and Es(FRespuesta, SN_RENAME_SIN_COMPILAR_FMT)) or
        Es(FRespuesta, SN_RENAME_SIN_PROYECTO_FMT) then
        Dictamina(vSinComprobar, Que)
      else if Es(FRespuesta, SN_RENAME_STRINGS_FMT) then
        Dictamina(vPorMirar, Que + ' ' + string.Join(' ', J['warnings'].Textos))
      else
        Dictamina(vRoto, Que);
    end);
end;

procedure Bateria;
var
  Medidas: TObjectList<TMedida>;

  function Los(AVeredicto: TVeredicto): TArray<string>;
  begin
    Result := nil;
    for var M in Medidas do
      if M.Veredicto = AVeredicto then
        Result := Result + [M.Caso.Clave];
    Result := Menos(Result, nil);
  end;

  { Lo que paso en esos casos, los seis primeros. }
  function Que(const AClaves: TArray<string>): string;
  begin
    Result := '';
    for var K in Copy(AClaves, 0, 6) do
      for var M in Medidas do
        if M.Caso.Clave = K then
          Result := Result + Format('%s: %s (%s) || ', [K, NOMBRE_DE[M.Veredicto], M.Detalle]);
  end;

  procedure Ninguno(const ANombre: string; const AClaves: TArray<string>);
  begin
    Check(ANombre, AClaves = nil, Que(AClaves));
  end;

begin
  var Base := Carpeta('d_banco_rename');
  var Jaula := Base + '\jail';
  ForceDirectories(Jaula);
  Medidas := TObjectList<TMedida>.Create;
  // un proyecto por caso, y sin tope un motor por proyecto: 211 vivos y 4,4 GB (medido el 28-dic-2026)
  var S := TStdio.Create(CopiaExe(Base + '\srv', []), ['DELPHI_MCP_ROOTS=' + Jaula, 'DELPHI_MCP_MAX_ENGINES=8'], 'banco-138', 240);
  try
    Dcc := RaizDelIde(S) + '\bin\dcc64.exe';
    Check('B0 preparacion: el dcc64 de la instalacion activa', TFile.Exists(Dcc), Dcc);
    for var C in LosCasos do
      Medidas.Add(TMedida.Create(C, Jaula));
    var T: array[1..3] of UInt64;
    FillChar(T, SizeOf(T), 0);
    for var M in Medidas do
    begin
      var T0 := GetTickCount64;
      M.Prepara;
      var T1 := GetTickCount64;
      M.Renombra(S);
      var T2 := GetTickCount64;
      M.Juzga;
      Inc(T[1], T1 - T0);
      Inc(T[2], T2 - T1);
      Inc(T[3], GetTickCount64 - T2);
      if GetEnvironmentVariable('BANCO_TABLA') <> '' then
        Writeln('TABLA ', M.Caso.Clave.PadRight(34), ' ', NOMBRE_DE[M.Veredicto]);
    end;
    Writeln(Format('NOTA: preparar %d s, renombrar %d s, juzgar %d s', [T[1] div 1000, T[2] div 1000, T[3] div 1000]));

    var Malos := Los(vFixture);
    Check(Format('B0 los %d proyectos compilan antes de tocarlos', [Medidas.Count]), (Malos = nil) and (Medidas.Count >= 240), Que(Malos));
    var Rotos := Menos(Los(vRoto), CAMBIA_SU_SALIDA);
    Writeln(Format('NOTA: %d aplicados, %d dichos por el compilador, %d sin comprobar y dicho, %d rotos y callados, %d negados',
      [Length(Los(vAplicado)), Length(Los(vDicho)), Length(Los(vSinComprobar)), Length(Rotos), Length(Los(vNegado))]));
    Ninguno(Format('B1 ningun rename se aplica y rompe SIN DECIRLO, fuera de los %d conocidos', [Length(ROTOS_CONOCIDOS)]),
      Menos(Rotos, ROTOS_CONOCIDOS));
    Ninguno('B2 ...y la lista de conocidos, al dia: lo que ya no rompe callado sale de ella', Menos(ROTOS_CONOCIDOS, Rotos));
    Check(Format('B2b los que rompe diciendo que el compilador no pudo comprobarlo (RENAME-045): los %d de siempre',
      [Length(SIN_COMPROBAR)]), Mismos(Los(vSinComprobar), SIN_COMPROBAR), Junta(Los(vSinComprobar)));
    // el sitio y el texto de su linea, en el aviso: ...\U.pas:14 ...GetField('Valor')...
    var ConSuLinea := True;
    for var K := 0 to High(POR_MIRAR) do
      ConSuLinea := ConSuLinea and TRegEx.IsMatch(Que([POR_MIRAR[K]]), '\.pas:\d+ .*' + TRegEx.Escape(SU_CADENA[K]));
    Check(Format('B2c los que rompe por una cadena que se busca al ejecutar: los %d de siempre, cada uno con su linea para mirar ' +
      '(RENAME-051)', [Length(POR_MIRAR)]), Mismos(Los(vPorMirar), POR_MIRAR) and ConSuLinea, Que(Los(vPorMirar) + POR_MIRAR));
    Ninguno('B3 un rename negado no escribe nada', Los(vNegadoYEscribio));
    Ninguno(Format('B4 los %d que se aplicaban bien se siguen aplicando', [Length(APLICAN)]), Menos(APLICAN, Los(vAplicado)));
    Ninguno('B4b ...y no falta ninguno en la lista', Menos(Los(vAplicado), APLICAN));
    Ninguno(Format('B7 se niegan los %d de siempre, ni uno mas ni uno menos', [Length(NIEGAN)]),
      Menos(Los(vNegado), NIEGAN) + Menos(NIEGAN, Los(vNegado)));
    Ninguno('B6 un rename que dice que se aplico ha cambiado algun fichero', Los(vAplicadoSinEscribir));
    Ninguno('B5 el compilador no avisa en falso: uno que queda igual no trae nada suyo', Menos(Los(vAplicadoYAvisado), CAMBIA_SU_SALIDA));
  finally
    S.Free;
    Medidas.Free;
  end;
  Borra(Base);
end;

initialization
  Apunta('banco_del_rename_138', '1.38: el banco del renombrado', Bateria);

end.
