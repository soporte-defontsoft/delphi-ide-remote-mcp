unit Bat.SitioVirtual1182;

{ 2ae de la 1.18.2 (re-revision del 2i, medido): una entrada de ReadOnlyPaths
  escrita con la unidad VIRTUAL que ven los agentes (srvc:\...) - el operador
  copia lo que le ensena un agente - pasaba por RELATIVA: se pegaba a cada raiz
  ('<raiz>\srvc:\...'), se cargaba, no protegia nada y el aviso del arranque
  hablaba de "una entrada fuera de las raices". Ahora el lector de entradas
  (EntradaDeSitio) la deja fuera por EL reconocedor de esa forma
  (EmpiezaPorUnidadVirtual) y, como toda proteccion que no se carga, su
  workspace no admite a nadie hasta que se arregle (fail closed); el aviso lo
  dice.

    V1 ReadOnlyPaths=srvc:\...\prot: escribir en prot NO pasa (ROJO en
       produccion: se escribia), y es el CIERRE del workspace: tampoco fuera de
       prot (miraba solo que a.txt no estuviera, y pasaba con la sesion caida:
       J7 del revisor de cierre); y lo que contesta lo dice: 403 SYS-034, el
       token es bueno y su workspace esta cerrado - era el 401 de SYS-017,
       "token invalido" (J9 del revisor de cierre, ROJO en produccion)
    V4 control: un token que no es de nadie sigue siendo 401 SYS-017
    V2 el aviso del arranque dice que es la forma virtual
    V3 control: la misma entrada con su letra protege prot y el workspace
       funciona (se escribe fuera de prot, no dentro)

  De tests\python\test_sitio_virtual_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSitioVirtual1182 = class(TPrueba)
  strict private
    procedure Servidor(out ASale1: string; out ASale2: string; out ASale3: string; out ASale4: string; out ASale5: Integer; out ASale6: TServidorHttp; const Nombre: string; const Ro: TFunc<string, string>);
    function Intenta(Puerto: Integer; const Token: string; const Ruta: string): string;
    function LogDe(const Srv_: string): string;
  public
    procedure Mide; override;
  end;

procedure TSitioVirtual1182.Servidor(out ASale1: string; out ASale2: string; out ASale3: string; out ASale4: string; out ASale5: Integer; out ASale6: TServidorHttp; const Nombre: string; const Ro: TFunc<string, string>);
begin
  var Srv_ := Base + '\' + Nombre + '\srv';
  var Exe_ := CopiaExe(Srv_, []);
  var Jail := Base + '\' + Nombre + '\jail';
  var Prot := Jail + '\prot';
  CreaCarpeta(Prot);
  var Token := Format('sitiovirtual-%s-0123456789', [Nombre]);
  var Puerto := PuertoLibre;
  EscribeDos(Srv_ + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.W]'#10'Token=%s'#10'Roots=%s'#10'ReadOnlyPaths=%s'#10, [Puerto, Token, Jail, Ro(Prot)]));
  var Proc := ArrancaHttp(Puerto, nil, Exe_, True);
  ASale1 := Srv_;
  ASale2 := Jail;
  ASale3 := Prot;
  ASale4 := Token;
  ASale5 := Puerto;
  ASale6 := Proc;
end;

function TSitioVirtual1182.Intenta(Puerto: Integer; const Token: string; const Ruta: string): string;
begin
  try
    var Op: TCliente := Cliente(Puerto, Token, 60, 'ana');
    Exit(Op.Call('delphi_textedit', ['path', Ruta, 'create', True, 'content', 'x']));
  except
    on E: Exception do
    begin
      Exit(Format('EXCEPCION %s', [E]));
    end;
  end;
end;

function TSitioVirtual1182.LogDe(const Srv_: string): string;
begin
  var T: string := '';
  for var Ruta in Debajo(Srv_) do
  begin
    if ExtractFileName(Ruta).EndsWith('.log') then
      T := T + TextoUtf8(Ruta);
  end;
  Result := T;
end;

procedure TSitioVirtual1182.Mide;
begin
  var Srv_: string;
  var Jail: string;
  var Prot: string;
  var Token: string;
  var Puerto: Integer;
  var Proc: TServidorHttp;
  Servidor(Srv_, Jail, Prot, Token, Puerto, Proc, 'v1', function(P: string): string
begin
  Result := 'srv' + Copy(P, 1, 1).ToLower + ':' + P.Substring(2);
end);
  var R := Intenta(Puerto, Token, Prot + '\a.txt');
  var Fuera := Intenta(Puerto, Token, Jail + '\b.txt');
  Check('V1 ReadOnlyPaths con la unidad virtual: el workspace se CIERRA (403 SYS-034, que lo dice), ni en prot ni fuera',
    not Existe(Prot + '\a.txt') and not Existe(Jail + '\b.txt') and Todos([R, Fuera], function(const X: string): Boolean
begin
  Result := X.Contains('403') and Es(X, SR_SYS_WORKSPACE_CERRADO_FMT) and X.Contains('[Workspace.W]');
end), Dice([Copy(R, 1, 300), Copy(Fuera, 1, 300)]));
  var Otro := Intenta(Puerto, 'no-es-de-nadie-0123456789', Jail + '\c.txt');
  Check('V4 control: un token que no es de nadie sigue siendo 401 SYS-017', Otro.Contains('401') and
    Es(Otro, SR_SYS_UNAUTHORIZED) and not Es(Otro, SR_SYS_WORKSPACE_CERRADO_FMT), Copy(Otro, 1, 300));
  Para(Proc); // vivo, su log puede ir por detras
  Check('V2 el aviso del arranque dice que es la forma virtual de los agentes', LogDe(Srv_).Contains(SF_GUARD_SITIO_VIRTUAL),
    Cola(LogDe(Srv_), 600));
  Servidor(Srv_, Jail, Prot, Token, Puerto, Proc, 'v3', function(P: string): string
begin
  Result := P;
end);
  var Dentro := Intenta(Puerto, Token, Prot + '\a.txt');
  Fuera := Intenta(Puerto, Token, Jail + '\b.txt');
  Check('V3 control: con su letra protege prot y el workspace escribe fuera de prot', not Existe(Prot + '\a.txt') and
    Existe(Jail + '\b.txt'), Dice([Copy(Dentro, 1, 200), Copy(Fuera, 1, 200)]));
end;

initialization
  Apunta('sitio_virtual_1182', 'ReadOnlyPaths con la unidad virtual 1182 (2ae)', TSitioVirtual1182);

end.
