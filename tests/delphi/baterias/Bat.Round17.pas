unit Bat.Round17;

{ E2E battery for v0.78.0-beta - hermes' supplement #1 and #2.

  #1 Structured outcomes: a failing call carries structuredContent (ok, code)
     and isError, so a client never has to parse Spanish prefixes. Codes:
     DENIED (policy refusal: jail, guard, ownership), NOT_FOUND (the named
     thing is not there), INVALID_PARAM (the call was wrong), INTERNAL (server
     broke - report it). The jail's anti-probing property survives:
     outside-the-jail refusals use one fixed text whether the target exists or
     not, so both map to DENIED.

     A PROSE SUCCESS PUBLISHES NO structuredContent (fixed 2026-09-20). The
     field is the tool's output for the protocol, so a client that understands
     it SHOWS IT AND HIDES 'content': publishing ("ok": true) there left
     delphi_read, delphi_help and delphi_git status answering literally
     nothing in Claude Code. A JSON answer is its own structuredContent; a
     prose answer has none, and prose failures carry their text inside it.

  #2 Real JSON Schema defaults: optional parameters that have a measured
     default now emit it as a schema "default" (typed), instead of prose only.

    R1  prose success: no structuredContent at all, and the text arrives
    R1b JSON success: the JSON IS the structuredContent, with ok:true
    R2  in-jail missing file answers NOT_FOUND + isError
    R3  outside-the-jail answers DENIED whether the target exists or not
    R4  a wrong parameter value answers INVALID_PARAM
    R5  tools/list carries typed defaults (build config, search maxresults,
        config section); the platform of build and test has NONE since 1.16.0:
        omitted, it is the project's own, as in the IDE

  De tests\python\test_round17.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TRound17 = class(TPrueba)
  strict private
    Tools: TJson;
    function Call(const Tool: string; const Args: array of const): TJson;
    function Prop(const Tool: string; const Name: string): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound17.SitioDelExe: string;
begin
  Result := '';
end;

{ The FULL MCP result object (content + structuredContent + isError): what this battery measures is the envelope, not the text. {) if it did not arrive or came back as a JSON-RPC error. }
function TRound17.Call(const Tool: string; const Args: array of const): TJson;
begin
  Result := Mensaje(Tool, Obj(Args))['result'];
end;

function TRound17.Prop(const Tool: string; const Name: string): TJson;
begin
  Result := Tools[Tool]['inputSchema']['properties'][Name];
end;

procedure TRound17.Mide;
var
  LosNombres: TArray<string>;
begin
  EscribeDos(Base + '\ok.pas', '''
    unit ok;
    interface
    implementation
    end.

    ''');
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  Sleep(300);
  // R1: prose success - NOTHING may hide the answer
  var R := Call('delphi_read', ['path', Base + '\ok.pas']);
  var Txt := R['content'].Debe('[0]')['text'];
  Check('R1 exito en prosa: sin structuredContent, sin isError, y el texto llega', not R.Trae('structuredContent') and
    not R.Trae('isError') and Txt.Trae('unit ok;'), Dice([R['structuredContent'].Txt, R['isError'].Txt, Copy(Txt.Txt, 1, 80)]));
  // R1b: JSON success - the JSON itself is the structuredContent
  R := Call('delphi_list', ['root', Base]);
  var Sc := R['structuredContent'];
  Check('R1b exito en JSON: el JSON ES structuredContent, ok true, sin isError', Sc['ok'].Si and not Sc.Trae('code') and
    not R.Trae('isError') and Sc.Trae('folders'), Dice([Junta(Copy(Sc.Textos, 0, 6)), R['isError'].Txt]));
  // R2: in-jail missing file
  R := Call('delphi_read', ['path', Base + '\no-esta.pas']);
  Sc := R['structuredContent'];
  Check('R2 no existe (dentro del jail): NOT_FOUND + isError', Sc['ok'].No and (Sc['code'].Txt = 'NOT_FOUND') and
    R['isError'].Si, Dice([Sc.Txt, Copy(R['content'].Debe('[0]')['text'].Txt, 1, 120)]));
  Check('R2b el fallo en prosa se lleva su texto dentro de structuredContent',
    Sc['text'].Txt = R['content'].Debe('[0]')['text'].Txt, Dice([Copy(Sc['text'].Txt, 1, 80)]));
  // R3: outside the jail - existing and non-existing must answer the SAME
  var RExist := Call('delphi_read', ['path', 'C:\Windows\win.ini']);
  var RGhost := Call('delphi_read', ['path', 'C:\Windows\no-such-file-zz.ini']);
  var Sce := RExist['structuredContent'];
  var Scg := RGhost['structuredContent'];
  var Te := RExist['content'].Debe('[0]')['text'];
  var Tg := RGhost['content'].Debe('[0]')['text'];
  Check('R3 fuera del jail: DENIED + isError', (Sce['code'].Txt = 'DENIED') and RExist['isError'].Si, Sce.Txt);
  Check('R3 anti-sondeo intacto: mismo code y mismo texto exista o no', (Scg['code'].Txt = 'DENIED') and
    (Te.Txt.Replace('win.ini', 'X') = Tg.Txt.Replace('no-such-file-zz.ini', 'X')),
    Dice([Copy(Te.Txt, 1, 80), Copy(Tg.Txt, 1, 80)]));
  // R4: wrong parameter value
  R := Call('delphi_config', ['project', Base + '\ok.pas', 'command', 'marte']);
  Sc := R['structuredContent'];
  Check('R4 parametro invalido: INVALID_PARAM + isError', Sc['ok'].No and (Sc['code'].Txt = 'INVALID_PARAM') and
    R['isError'].Si, Sc.Txt);
  // R5: schema defaults in tools/list
  var Tl := TJson.De(Srv.Entera('tools/list'));
  Tools := PorClave(Tl['result']['tools'].Lista, 'name');
  // que los parametros EXISTAN: de uno renombrado prop da {} y "sin default" pasaba (revisor de baterias, 18-oct-2026)
  Check('R5 delphi_build: platform y config SIN default (las que el proyecto tiene seleccionadas, 1.20.2), target tipado',
    Prop('delphi_build', 'platform').Algo and Prop('delphi_build', 'config').Algo and
    not Prop('delphi_build', 'platform').Trae('default') and not Prop('delphi_build', 'config').Trae('default') and
    (Prop('delphi_build', 'target')['default'].Txt = 'Build'),
    DicDe(['platform', 'config', 'target'], function(K: string): string
begin
  Result := Prop('delphi_build', K)['default'].Txt;
end).Txt);
  Check('R5 delphi_build: verbosity default quiet (el contrato del bat de la casa)',
    Prop('delphi_build', 'verbosity')['default'].Txt = 'quiet', Prop('delphi_build', 'verbosity').Txt);
  // Y que quiet de VERDAD cuesta menos: mismo proyecto, dos verbosidades.
  var Pr := Call('delphi_create', ['kind', 'project-console', 'name', 'Verb', 'dir', Base]);
  var Dprojs := Ficheros(Base, 'Verb.dproj', True);
  if Dprojs <> nil then
  begin
    var Q := Call('delphi_build', ['project', Dprojs[0], 'platform', 'Win64', 'config', 'Debug']);
    var N := Call('delphi_build', ['project', Dprojs[0], 'platform', 'Win64', 'config', 'Debug', 'verbosity',
      'normal']);
    var Tq := Q['content'].Debe('[0]')['text'];
    var Tn := N['content'].Debe('[0]')['text'];
    var Jq := TJson.Cargado(Tq.Txt);
    var Jn := TJson.Cargado(Tn.Txt);
    // 1.13.0 (revisor de tokens): la nota BUILD-001 (warningsNote) iba en CADA build quiet; ahora lo dice la descripcion de
    // verbosity y la respuesta quiet no lleva ni la clave warnings ni la nota
    Check('R5b quiet no manda un warnings vacio (no es "no hay", es "no se pidieron")', not Jq.Trae('warnings') and
      not Jq.Trae('warningsNote') and Jn.Trae('warnings'), Dice([Junta(Copy(Jq.Textos, 0, 8)), Junta(Copy(Jn.Textos, 0, 8))]));
    // Lo que se puede pinar siempre es la FORMA: quiet no trae cola (ni la clave vacia), normal si.
    Check('R5b quiet no trae cola de salida y normal si', Jq['success'].Si and Jn['success'].Si and
      not Jq.Trae('outputTail') and Jn['outputTail'].Algo,
      Dice([Length(Jq['outputTail'].Lista), Length(Jn['outputTail'].Lista)]));
  end
  else
    Check('R5b verbosity: proyecto de prueba creado', False, Pr.Txt);
  Check('R5 delphi_search: maxresults default 100 como NUMERO', (Prop('delphi_search', 'maxresults')['default'].Num = 100) and
    not (Prop('delphi_search', 'maxresults')['default'].EsTexto), Prop('delphi_search', 'maxresults').Txt);
  Check('R5 delphi_config: section default summary; delphi_test: platform SIN default (la del proyecto)',
    (Prop('delphi_config', 'section')['default'].Txt = 'summary') and not Prop('delphi_test', 'platform').Trae('default') and
    Prop('delphi_test', 'platform').Algo, Dice([Prop('delphi_config', 'section').Txt, Prop('delphi_test', 'platform').Txt]));
  // v0.79 - hermes' blind eval: the two texts that misled small models.
  Check('R6 build.platform dice que Build local NO usa profile',
    Prop('delphi_build', 'platform')['description'].Trae('NOT use profile'),
    Copy(Prop('delphi_build', 'platform')['description'].Txt, 1, 150));
  Check('R6 fetch.maxbytes ABRE con el aviso de que <=1MB fuerza base64',
    (Prop('delphi_fetch', 'maxbytes')['description'].Txt).StartsWith('NOTE:'),
    Copy(Prop('delphi_fetch', 'maxbytes')['description'].Txt, 1, 120));
  // v0.80 - blind rerun S10: "cap 500" read as a GLOBAL limit. Per page, and offset walks the full hit list.
  Check('R6b search.maxresults dice PER PAGE, no tope global',
    Prop('delphi_search', 'maxresults')['description'].Trae('PER PAGE'),
    Copy(Prop('delphi_search', 'maxresults')['description'].Txt, 1, 120));
  Check('R6b search.offset dice que recorre la lista COMPLETA',
    Prop('delphi_search', 'offset')['description'].Trae('FULL list') and
    Prop('delphi_search', 'offset')['description'].Trae('every hit'),
    Copy(Prop('delphi_search', 'offset')['description'].Txt, 1, 120));
  // R7 (v0.79): package hands the exact next call - a model invented the zip name when it was prose (hermes' blind eval).
  var Sub := Base + '\paquete';
  CreaCarpeta(Sub);
  EscribeDos(Sub + '\a.txt', StringOfChar('x', 100));
  // R7b: las copias muertas del IDE (__history, __recovery) no van en un entregable (entraban en el zip: H11 de la revision
  // del paisaje de Fable, 26-oct-2026)
  for var Muerta in ['__history', '__recovery'] do
  begin
    CreaCarpeta(Sub + '\' + Muerta);
    EscribeDos(Sub + '\' + Muerta + '\a.txt.~1~', 'vieja'#10);
  end;
  R := Call('delphi_package', ['dir', Sub]);
  var Body := TJson.Cargado(R['content'].Debe('[0]')['text'].Txt);
  var Nc := Body['nextCall'];
  Check('R7 package devuelve nextCall exacto para delphi_fetch', (Nc['tool'].Txt = 'delphi_fetch') and
    (Nc['arguments']['path'].Txt = Body['zip'].Txt) and Body['zip'].Txt.EndsWith('-deploy.zip'), Body.Txt);
  try
    LosNombres := NombresDelZip(RutaReal(Body['zip'].Txt));
  except
    on E: Exception do
    begin
      LosNombres := [Format('ERROR %s', [E])];
    end;
  end;
  Check('R7b package deja fuera las copias muertas del IDE (__history, __recovery)', MatchStr('a.txt', LosNombres) and
    not Alguno(LosNombres, function(const NLeido: string): Boolean
begin
  Result := NLeido.Contains('__history') or NLeido.Contains('__recovery');
end), Junta(LosNombres));
  Cierra(Srv);
end;

initialization
  Apunta('round17', 'round-17 battery', TRound17);

end.
