unit Bat.CarpetaDistingue135;

{ W18 de la 1.35 (W9, decision de David el 18-dic-2026: "la a"): la jaula NIEGA dentro de las raices las
  carpetas que distinguen mayusculas (NTFS por carpeta: `fsutil file setCaseSensitiveInfo`, sin administrador
  en una carpeta propia, o las que crea WSL). Dentro de una, dos nombres pueden diferir solo en mayusculas, y
  el servidor compara las rutas sin ellas (sus listas, sus claves, la papelera): no se lee ni se escribe ahi.
  El juez es Windows (Lsp.Rutas.MayusculasDeCarpeta, el de W3a, solo cuando Windows lo DICE: una carpeta sin
  permiso tiene su causa, GUARD-040).

  Dos puertas, porque son dos caminos: lo que NOMBRA el agente (la jaula, JaulaDecide: cada carpeta de la raiz
  a la ruta) y lo que RECORRE el servidor (EL enumerador de un nivel, EntradasConDatos: los recorredores entran
  en las carpetas sin preguntar a la jaula).

    D1  delphi_read de un fichero de una carpeta que distingue: GUARD-049 (ROJO contra b3855afd: lo leia)
    D2  delphi_textedit create dentro: GUARD-049, y no se crea nada
    D3  una carpeta hija de la que distingue (hereda la marca al nacer): igual
    D4  delphi_search sobre la raiz: no lee dentro (GUARD-049; ROJO: encontraba el texto de dentro)
    D5  delphi_list recursivo de la raiz: no lista lo de dentro (ROJO: lo listaba)
    D6  delphi_delete de la carpeta: negado, y la carpeta y lo suyo siguen ahi
    D7  control: la carpeta de al lado, que no distingue, se lee, se escribe y se lista
    D8  control: delphi_workspace contesta
    D9  delphi_build de un proyecto con una subcarpeta que distingue: lo niega (GUARD-049) sin compilar. La
        puerta del build recorre el arbol del proyecto para juzgar sus enlaces; lo que el recorrido no pudo
        revisar no se compila, porque dcc si lo lee (ROJO contra b3855afd: compilaba)

  De tests\python\test_carpeta_distingue_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  MARCA = 'TextoDeDentroW18';

type
  TCarpetaDistingue135 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TCarpetaDistingue135.Mide;
begin
  var Normal := Jaula + '\normal';
  var CS := Jaula + '\distingue';
  CreaCarpeta(Normal);
  CreaCarpeta(CS);
  Escribe(Normal + '\Fuera.pas', Crlf(Format('unit Fuera;'#10'// %s fuera'#10'end.'#10, [MARCA])));
  // VACIA: con algo dentro fsutil no la marca y sale con 0 igual (medido el 18-dic-2026, la primera version de esta bateria);
  // la marca se lee de vuelta de Windows (mc.distingue_mayusculas)
  Check('(preparacion) la carpeta distingue mayusculas, leido de Windows (fsutil, sin administrador)', DistingueMayusculas(CS),
    CS);
  Escribe(CS + '\Dentro.pas', Crlf(Format('unit Dentro;'#10'// %s dentro'#10'end.'#10, [MARCA])));
  var Hija := CS + '\hija';
  var Proy := Normal + '\Proy';
  var ProyCS := Proy + '\cs';
  // nace distinguiendo, como su madre
  CreaCarpeta(Hija);
  Check('(preparacion) ...y su hija nace distinguiendo', CarpetaDistingue(Hija), Hija);
  Escribe(Hija + '\Nieta.pas', Crlf('unit Nieta;'#10'end.'#10));
  // ...y siete mas, hermanas, para la nota de las que un recorrido salto: nombra cinco y CUENTA las demas
  var Muchas := Jaula + '\muchas';
  for var K := 0 to 6 do
    CreaCarpeta(Muchas + '\' + Format('c%d', [K]));
  Check('(preparacion) siete carpetas mas que distinguen',
    Todos(CadaNumero(0, 6, function(K: Integer): string
begin
  Result := Muchas + '\c' + K.ToString;
end), function(const C: string): Boolean
begin
  Result := DistingueMayusculas(C);
end), Muchas);
  Arranca;
  try
    var R := Llama('delphi_read', ['path', CS + '\Dentro.pas']);
    Check('D1 leer un fichero de una carpeta que distingue: GUARD-049 (ROJO contra b3855afd: lo leia)', Rechazado(R) and
      Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) and not R.Contains(MARCA), Copy(R, 1, 300));
    R := Llama('delphi_textedit', ['path', CS + '\Nuevo.txt', 'create', True, 'content', 'x']);
    Check('D2 crear dentro: GUARD-049, y no se crea nada', Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) and
      not Existe(CS + '\Nuevo.txt'), Copy(R, 1, 300));
    R := Llama('delphi_read', ['path', Hija + '\Nieta.pas']);
    Check('D3 una hija de la que distingue (nacio distinguiendo): GUARD-049', Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT),
      Copy(R, 1, 300));
    R := Llama('delphi_search', ['root', Jaula, 'query', MARCA]);
    // (la nota de saltadas lleva el id de la negativa como TEXTO, no como etiqueta: un exito no abre con un DENIED; ronda 3 de
    // revisores de la 1.35)
    var Nota := TJson.De(R)['skippedNote'];
    Check('D4 buscar sobre la raiz no lee dentro: lo dice (la nota con GUARD-049) y no trae su texto (ROJO: lo encontraba)',
      Es(Nota.Txt, SN_RECORRIDO_CARPETAS_SALTADAS_FMT) and Nota.Trae(Etiqueta(SR_GUARD_DISTINGUE_MAYUSCULAS_FMT)) and
      not R.Contains('Dentro.pas') and not R.Contains(MARCA + ' dentro'), Copy(R, 1, 400));
    R := Llama('delphi_search', ['root', Muchas, 'query', MARCA]);
    Nota := TJson.De(R)['skippedNote'];
    Check('D4b siete saltadas: la nota nombra cinco y cuenta las otras dos (ROJO en la r14: "7 folder(s)" y cinco ' +
        'nombres, sin mas)', Es(Nota.Txt, SN_RECORRIDO_CARPETAS_SALTADAS_FMT) and
      (Veces(Etiqueta(SR_GUARD_DISTINGUE_MAYUSCULAS_FMT), Nota.Txt) = 5) and
      Nota.Trae(TrozoDeFormato(SF_FILE_Y_MAS_FMT, 0, [IntToStr(2)])), Copy(Nota.Txt, 1, 700));
    // (delphi_list baja siempre: un 'recursive' es SYS-015, y con el este check pasaba por el error - medido en la primera
    // version, verde tambien contra b3855afd). Un listado de verdad: o lo niega nombrando la carpeta (GUARD-049) o lista la de
    // al lado; y nada de dentro
    R := Llama('delphi_list', ['path', Jaula]);
    Check('D5 listar la raiz no entra (ROJO: listaba Dentro.pas)', not Es(R, SR_SYS_UNKNOWN_PARAM_FMT) and
      (Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) or R.Contains('Fuera.pas')) and not R.Contains('Dentro.pas') and
      not R.Contains('Nieta.pas'), Copy(R, 1, 400));
    R := Llama('delphi_delete', ['path', CS]);
    Check('D6 borrar la carpeta: negado, y ella y lo suyo siguen ahi', Abre(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) and
      TFile.Exists(CS + '\Dentro.pas') and TFile.Exists(Hija + '\Nieta.pas'), Copy(R, 1, 300));
    R := Llama('delphi_read', ['path', Normal + '\Fuera.pas']);
    Check('D7 control: la de al lado se lee', R.Contains(MARCA) and not Fallo(R), Copy(R, 1, 200));
    R := Llama('delphi_textedit', ['path', Normal + '\Nuevo.txt', 'create', True, 'content', 'x']);
    Check('D7 control: ...y se escribe', TFile.Exists(Normal + '\Nuevo.txt'), Copy(R, 1, 200));
    R := Llama('delphi_list', ['path', Normal]);
    Check('D7 control: ...y se lista', R.Contains('Fuera.pas'), Copy(R, 1, 200));
    R := Llama('delphi_workspace', []);
    Check('D8 control: delphi_workspace contesta', TJson.De(R)['roots'].EsLista, Copy(R, 1, 200));
    R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Proy', 'dir', Proy]);
    CreaCarpeta(ProyCS);
    Check('D9 (preparacion) el proyecto nace, con una subcarpeta que distingue', TFile.Exists(Proy + '\Proy.dproj') and
      DistingueMayusculas(ProyCS), Copy(R, 1, 200));
    R := Llama('delphi_build', ['project', Proy + '\Proy.dproj', 'platform', 'Win64'], 300);
    Check('D9 el build la niega (GUARD-049) y no compila (ROJO contra b3855afd: compilaba)',
      Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) and not TFile.Exists(Proy + '\Win64\Debug\Proy.exe'), Copy(R, 1, 300));
  finally
    Cierra(Srv);
    // se quita la marca antes de borrar (la hija primero: nacio con ella)
    DistingueMayusculas(Hija, False);
    DistingueMayusculas(CS, False);
    if TDirectory.Exists(ProyCS) then
      DistingueMayusculas(ProyCS, False);
  end;
end;

initialization
  Apunta('carpeta_distingue_135', 'carpetas que distinguen mayusculas dentro de las raices (W18 de la 1.35)',
    TCarpetaDistingue135);

end.
