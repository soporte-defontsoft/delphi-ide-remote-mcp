unit Bat.SeguridadP1231;

{ Revisor del paisaje del 29-oct, seguridad (V193, V194, V195 de la 1.23.1), medido con sondas.

    P1 alice borra la carpeta X (una marca .by para la carpeta entera); bob purga X-<sello>\U.pas, de DENTRO
       de la copia de alice: negado y U.pas sigue (V193; ROJA contra b6c7ff9: FILE-014 PURGED y la copia de
       alice desaparecia)
    P2 bob purga la carpeta X-<sello> entera: negado (V193)
    P3 alice mezcla la carpeta MM en DD, que ya existe: la copia previa de delphi_move en la papelera lleva
       SU marca, y bob no la purga (V194; ROJA: sin marca, bob la purgaba). Era el move de M.txt a N.txt:
       desde la 1.30 un renombrado no copia nada (informes de Fable), la copia la lleva la mezcla
    P4 control: alice SI purga lo suyo de dentro de su copia
    P5 una CLAVE repetida (ReadOnlyPaths dos veces) bajo "[Workspace. W]", con un espacio tras el punto: el
       workspace queda CERRADO como con "[Workspace.W]" (V195; ROJA: ABIERTO, la segunda ReadOnlyPaths sin
       efecto, y se creaba en la carpeta protegida)

  De tests\python\test_seguridad_p_1231.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'seguridad-p-1231-0123456789';

type
  TSeguridadP1231 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TSeguridadP1231.Mide;
begin
  var SRV_ := Base + '\srv';
  CreaCarpeta(Jaula + '\X');
  EscribeDos(Jaula + '\X\U.pas', '''
    unit U;
    interface
    implementation
    end.

    ''');
  EscribeDos(Jaula + '\X\V.pas', '''
    unit V;
    interface
    implementation
    end.

    ''');
  CreaCarpeta(Jaula + '\MM');
  EscribeDos(Jaula + '\MM\m.txt', 'm');
  CreaCarpeta(Jaula + '\DD');
  var Puerto := PuertoLibre;
  EscribeDos(SRV_ + '\settings.ini', Format('[Workspace.S]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Alice := Cliente(Puerto, TOKEN, 120, 'alice');
  var Bob := Cliente(Puerto, TOKEN, 120, 'bob');
  Exige((Alice.Sesion <> '') and (Bob.Sesion <> '') and (Alice.Sesion <> Bob.Sesion), 'alice y bob, cada uno en su sesion');
  Alice.Call('delphi_delete', ['path', Jaula + '\X']);
  var Cx := Copias(Jaula, 'X', CAJON_BORRADOS);
  var Dentro: string;
  if Cx <> nil then
    Dentro := Cx[0] + '\U.pas'
  else
    Dentro := '';
  var R := Bob.Call('delphi_delete', ['path', Dentro, 'purge', True]);
  Check('P1 bob purga U.pas de DENTRO de la copia de alice: negado y sigue', Rechazado(R) and
    Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and R.Contains('alice') and Existe(Dentro), Copy(R, 1, 200));
  R := Bob.Call('delphi_delete', ['path', (if (Cx <> nil) then Cx[0] else ''), 'purge', True]);
  Check('P2 bob purga la copia entera de alice: negado y sigue', Rechazado(R) and R.Contains('alice') and (Cx <> nil) and
    Existe(Cx[0]), Copy(R, 1, 200));
  Alice.Call('delphi_move', ['path', Jaula + '\MM', 'dest', Jaula + '\DD']);
  var Cm := Copias(Jaula, 'MM', CAJON_BORRADOS);
  var Marca := (Cm <> nil) and Existe(MarcaDe(Cm[0])) and
    TextoUtf8(MarcaDe(Cm[0])).Trim.EndsWith('alice');
  R := Bob.Call('delphi_delete', ['path', (if (Cm <> nil) then Cm[0] else ''), 'purge', True]);
  Check('P3 la copia previa de un move lleva la marca de alice y bob no la purga', Marca and Rechazado(R) and (Cm <> nil) and
    Existe(Cm[0]), Dice([Marca, Copy(R, 1, 200)]));
  var Otro: string;
  if Cx <> nil then
    Otro := Cx[0] + '\V.pas'
  else
    Otro := '';
  R := Alice.Call('delphi_delete', ['path', Otro, 'purge', True]);
  // con la copia ENCONTRADA y la purga contestada: sin cx, otro era '' y "no existe" pasaba solo (revisor de baterias de la
  // 1.27)
  Check('P4 control: alice purga lo suyo de dentro de su copia', (Cx <> nil) and not Fallo(R) and not Existe(Otro),
    Copy(R, 1, 200));
  // P5: el ini con una clave repetida bajo "[Workspace. W]"
  var Srv2 := Base + '\srv2';
  var Exe2 := CopiaExe(Srv2, []);
  var RO := Jaula + '\ro';
  CreaCarpeta(RO);
  var Puerto2 := PuertoLibre;
  EscribeDos(Srv2 + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace. ' +
      'W]'#10'Token=%s'#10'Roots=%s'#10'ReadOnlyPaths=%s'#10'ReadOnlyPaths=%s'#10,
    [Puerto2, TOKEN, Jaula, Jaula + '\otra', RO]));
  ArrancaHttp(Puerto2, nil, Exe2, True);
  var Cli := Cliente(Puerto2, TOKEN, 60, 'p5');
  R := Cli.Call('delphi_textedit', ['path', RO + '\x.txt', 'create', True, 'content', 'x']);
  Check('P5 clave repetida bajo "[Workspace. W]": el workspace se CIERRA (SYS-034) y nada se crea',
    Es(R, SR_SYS_WORKSPACE_CERRADO_FMT) and not Existe(RO + '\x.txt'), Copy(R, 1, 200));
end;

initialization
  Apunta('seguridad_p_1231', 'seguridad del revisor del paisaje 1231 (V193, V194, V195)', TSeguridadP1231);

end.
