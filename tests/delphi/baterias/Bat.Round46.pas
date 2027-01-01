unit Bat.Round46;

{ Round 46: la red de la auditoria del 2026-09-21.

  Cada check de aqui es un bug CONFIRMADO ese dia (revision multi-agente +
  verificacion a mano sobre el codigo vivo). Los junctions son la pieza
  central: la jaula ya comparaba con RealPath, pero (1) el perdon de
  ReadOnlyPaths recomprobaba POR TEXTO y perdonaba el enlace que RealPath
  acababa de cazar, y (2) el TDirectory.Delete recursivo de la RTL entra en
  cualquier faDirectory sin mirar el bit de reparse, asi que la purga del
  arranque borraba AL OTRO LADO del enlace. Ademas: el eco RESTAURAR de
  delphi_edit salia sin enmascarar (el segundo emisor, otra vez), delphi_edit
  no conocia la veda de __delphi-temp, delphi_package se llevaba los
  temporales en el zip, el centinela 'srvx' chocaba con una unidad X: servida
  (ahora 'srv0'), y un arranque stdio purgaba los temporales del servicio
  vivo (ahora: solo purga la PRIMERA instancia del exe).

  Lo que esta bateria NO mide, y se dice en voz alta para no mentir en verde:
  la decodificacion CESU-8 (necesita un hijo que emita esos bytes) y la clave
  de cache de sesion entre workspaces solapados (necesita dos tokens y un
  arbol LSP vivo). Apuntados en el CHANGELOG. (El AgentTempDir con la primera
  raiz en ReadOnlyPaths ya no aplica: desde la 1.18.2 las capturas viven en la
  casa del servidor; lo mide test_desktop_casa_1182.)

  De tests\python\test_round46.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOK = 'r46';

type
  TRound46 = class(TPrueba)
  strict private
    Unidad: string;
    Cli: TCliente;
    function Arranca_(Puerto: Integer): TServidorHttp;
    procedure Sesion;
    function Filtra(const ElTexto: string): Boolean;
  public
    procedure Mide; override;
  end;

function TRound46.Arranca_(Puerto: Integer): TServidorHttp;
begin
  // espera a que ESCUCHE; la purga del arranque (Wire) va antes del listen, asi que T7/T7b miran con la purga ya hecha, como
  // con el sleep de antes
  Result := ArrancaHttp(Puerto);
end;

procedure TRound46.Sesion;
begin
end;

function TRound46.Filtra(const ElTexto: string): Boolean;
begin
  // por EL lector de la casa (revisor de baterias, 18-oct-2026: uno de siete)
  Result := (FugaDeLetra(ElTexto, [Copy(Unidad, 1, 1)]) <> nil);
end;

procedure TRound46.Mide;
var
  R: string;
begin
  // lo que deje una pasada rota (solo lectura, enlaces) lo quita mc.carpeta: borra lo de solo lectura y no cruza enlaces
  // (antes, un borra() propio)
  var Exedir := Base + '\srv';
  // fuera de la jaula
  var Victima := Base + '\victima';
  // fuera de la jaula
  var Secreto := Base + '\secreto';
  CreaCarpeta(Exedir);
  CreaCarpeta(Jaula + '\vendor');
  CreaCarpeta(Victima);
  CreaCarpeta(Secreto);
  EscribeDos(Victima + '\vive.txt', 'sigo aqui');
  EscribeDos(Secreto + '\secreto.txt', 'ultrasecreto-r46');
  EscribeDos(Jaula + '\vendor\normal.txt', 'vendor legitimo');
  var Port := PuertoLibre;
  var Port2 := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R46]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]),
    Format('ReadOnlyPaths=%s', [Jaula + '\vendor']), '']));
  // Los dos junctions, ANTES de arrancar: el de lectura bajo el ReadOnlyPath (el perdon), y el de la purga dentro de __delphi-
  // temp: la de la CASA del servidor, junto a su exe, la que la purga del arranque vacia (hasta la 1.23 era la de la raiz, que
  // ya no se toca: V31)
  var TempCasa := Exedir + '\' + TEMPORALES;
  // la de la raiz: T5 y el zip de delphi_package
  var TempJaula := Jaula + '\' + TEMPORALES;
  CreaCarpeta(TempCasa + '\normal');
  EscribeDos(TempCasa + '\normal\basura.txt', 'x');
  var HAYJ1 := Junction(Jaula + '\vendor\out', Secreto);
  var HAYJ2 := Junction(TempCasa + '\trampa', Victima);
  var Proc := Arranca_(Port);
  Cli := Cliente(Port, TOK, 120, 'r46');
  Sesion;
  // p.ej. 'c:\'
  Unidad := ExtractFileDrive(Jaula).ToLower + '\';
  // La fuga es la unidad CRUDA. Cuidado con el substring a secas: 'c:\' esta DENTRO de 'srvc:\' y este check se puso en rojo a
  // si mismo la primera vez que corrio, con la mascara funcionando perfectamente.
  try
    // J1 El perdon de ReadOnlyPaths ya no perdona al junction: PathDenied lo cazo con RealPath y ReadPathDenied recomprobaba
    // POR TEXTO (GetFullPath) y lo dejaba pasar - delphi_fetch servia ficheros de FUERA de la jaula.
    if HAYJ1 then
    begin
      R := Llama('delphi_read', ['path', Jaula + '\vendor\out\secreto.txt']);
      Check('J1 leer a traves del junction bajo ReadOnlyPaths se rechaza', not R.Contains('ultrasecreto-r46') and
        Rechazado(R) and Es(R, SR_JAIL_LINK_FMT), Copy(R, 1, 240));
      R := Llama('delphi_fetch', ['path', Jaula + '\vendor\out\secreto.txt']);
      // fetch sirve en BASE64: el secreto servido nunca se veria en claro, asi que "no contiene ultrasecreto" pasaba aunque lo
      // sirviera
      Check('J1b ...y delphi_fetch tampoco lo sirve', not R.Contains('ultrasecreto-r46') and not R.Contains('chunkBase64') and
        Rechazado(R) and Es(R, SR_JAIL_LINK_FMT), Copy(R, 1, 240));
    end
    else
      Writeln('NOTA: mklink /J fallo en este sistema de ficheros; J1/J1b no se miden.');
    // El otro lado, siempre: lo LEGITIMO se sigue leyendo (ReadOnlyPaths solo importa al escribir; desde la 1.7.4 ya no es un
    // perdon). Un guardian que cierra de mas hace mas dano que el agujero.
    R := Llama('delphi_read', ['path', Jaula + '\vendor\normal.txt']);
    Check('J1c un fichero REAL bajo ReadOnlyPaths se sigue leyendo', R.Contains('vendor legitimo'), Copy(R, 1, 240));
    // T5 La veda de __delphi-temp vale tambien para delphi_edit: la regla entro en 1 de los 3 guardianes y delphi_edit era el
    // que faltaba.
    var Pobre := TempJaula + '\Pobre.pas';
    CreaCarpeta(TempJaula);
    EscribeDos(Pobre, '''
      unit Pobre;
      interface
      implementation
      end.

      ''');
    R := Llama('delphi_edit', ['path', Pobre, 'old', 'unit Pobre;', 'new', 'unit Rico;']);
    Check('T5 delphi_edit tambien rechaza escribir en __delphi-temp', Rechazado(R) and Es(R, SR_GUARD_DEAD_TEMP),
      Copy(R, 1, 240));
    Borra(Pobre);
    // T6 delphi_package no se lleva los temporales: ahi caen capturas del escritorio del OPERADOR, y este era el unico
    // recorredor que las COPIABA fuera del workspace.
    EscribeDos(Jaula + '\datos.txt', 'parte del entregable');
    CreaCarpeta(TempJaula + '\alice');
    EscribeCrudo(TempJaula + '\alice\cap.png', 'PNGno');
    var Zpath := Jaula + '\paq.zip';
    R := Llama('delphi_package', ['dir', Jaula, 'outfile', Zpath]);
    var Dentro: TArray<string> := nil;
    if Existe(Zpath) then
    begin
      Dentro := NombresDelZip(Zpath);
    end;
    Check('T6 el zip lleva el trabajo y NO los temporales', Alguno(Dentro, function(const N: string): Boolean
begin
  Result := N.Contains('datos.txt');
end) and not Alguno(Dentro, function(const N: string): Boolean
begin
  Result := N.Contains(TEMPORALES);
end), Format('%s | %s', [Junta(Copy(Dentro, 0, 6)), Copy(R, 1, 120)]));
    // T3 El RESTAURAR/RESTAURADO de delphi_edit sale enmascarado: era el segundo emisor vivo tras el barrido de 1.0.11, en la
    // MISMA unidad donde BackupFile dejo escrita la obligacion.
    var Uno := Jaula + '\Uno.pas';
    Escribe(Uno, '''
      unit Uno;
      interface
      const K = 1;
      implementation
      end.

      ''');
    Llama('delphi_edit', ['path', Uno, 'old', 'const K = 1;', 'new', 'const K = 2;']);
    R := Llama('delphi_edit', ['path', Uno, 'restore', True]);
    Check('T3 el aviso de RESTAURAR no filtra la letra real del disco', Abre(R, SN_EDIT_RESTAURAR_NADA_HECHO_FMT) and
      not Filtra(R) and R.ToLower.Contains('srv'), Copy(R, 1, 240));
    R := Llama('delphi_edit', ['path', Uno, 'restore', True, 'confirm', True]);
    Check('T3b ...y el RESTAURADO (con Src y PreCopy) tampoco', Abre(R, SK_EDIT_RESTAURADO_DESDE_FMT) and not Filtra(R),
      Copy(R, 1, 280));
    // T4 El centinela de letra no servida es 'srv0' (el viejo 'srvx' ERA la mascara de una unidad X: servida de verdad: el
    // nombrador dejaba de ser inyectivo). Las dos formas se rechazan POR NOMBRE, sin tocar disco y sin filtrar ninguna letra
    // real.
    R := Llama('delphi_read', ['path', 'srv0:\loque\sea.pas']);
    Check('T4 el centinela srv0: se rechaza por nombre', Rechazado(R) and Es(R, SR_UNIT_UNKNOWN_FMT) and not Filtra(R),
      Copy(R, 1, 240));
    R := Llama('delphi_read', ['path', 'srvq:\loque\sea.pas']);
    Check('T4b una unidad virtual no servida tambien', Rechazado(R) and Es(R, SR_UNIT_UNKNOWN_FMT) and not Filtra(R),
      Copy(R, 1, 240));
    // T7 Solo purga la PRIMERA instancia viva del exe: la premisa "no pueden correr dos a la vez, comparten puerto" era falsa
    // para stdio, y la purga del segundo borraba ficheros EN USO del primero.
    var EnUso := Exedir + '\' + TEMPORALES + '\git';
    CreaCarpeta(EnUso);
    var Testigo := EnUso + '\msg-en-vuelo.txt';
    EscribeDos(Testigo, 'commit -F en vuelo');
    var B := Arranca_(Port2);
    Check('T7 una SEGUNDA instancia del mismo exe no purga al primero', Existe(Testigo),
      Format('la instancia B se llevo %s', [Testigo]));
    Para(B);
    Sleep(1000);
    // J2 La purga del arranque no cruza enlaces: el junction cae como ENTRADA y su destino ni se mira. Antes,
    // TDirectory.Delete recursivo entraba y borraba AL OTRO LADO (fuera de la jaula, con las credenciales del servicio y sin
    // peticion de nadie).
    Para(Proc);
    Sleep(1500);
    Proc := Arranca_(Port);
    Sesion;
    Check('T7b ...y al morir el primero, el siguiente arranque SI purga', not Existe(Testigo),
      Format('sobrevivio %s', [Testigo]));
    if HAYJ2 then
    begin
      // sobrevive a una purga que OCURRIO (la basura normal ya no esta): sin purga, la victima seguia ahi igual
      Check('J2 el fichero al OTRO LADO del junction sobrevive a la purga', Existe(Victima + '\vive.txt') and
        not Existe(TempCasa + '\normal'), 'la purga cruzo el enlace y borro la victima, o no hubo purga');
      Check('J2b el junction mismo si se quita de la carpeta', not Existe(TempCasa + '\trampa'), 'el enlace sigue plantado');
    end
    else
      Writeln('NOTA: mklink /J fallo; J2/J2b no se miden.');
    Check('J2c y la purga normal sigue purgando', not Existe(TempCasa + '\normal'), 'quedo __delphi-temp\normal');
    Writeln('NOTA: sin medir aqui y apuntado en el CHANGELOG: la caida CESU-8 del decodificador (necesita un hijo que ' +
        'emita esos bytes) y la clave de cache entre workspaces solapados.');
  finally
    try
      Para(Proc);
    except
    end;
    Sleep(500);
    // Los junctions se quitan como ENTRADA antes del rmtree, por la misma razon que la purga: no vaya a cruzarlos alguien.
    for var J in [Jaula + '\vendor\out', TempCasa + '\trampa'] do
    begin
      try
        QuitaCarpeta(J);
      except
      end;
    end;
  end;
end;

initialization
  Apunta('round46', 'test_round46', TRound46);

end.
