unit Bat.LookupsSinJuez129;

{ 1.29 (A21): sin el estilo por defecto de la plataforma - el juez de un StyleLookup de un form FMX que no toma
  StyleBook, que da el conversor (DelphiStyleConvert.exe junto al servidor) -, el lint del disenador callaba y decia
  CLEAN (DSGN-020) de un form con un StyleLookup que nadie habia juzgado (medido al hacer C4, 7-nov: el mismo insert da
  DSGN-175 con el conversor). Ahora lo dice: DSGN-199, cuantos y por que. Y delphi_styles lint decia siempre
  "converter missing" (STYLE-017), tambien cuando el conversor fallaba: dice el motivo de verdad.

    (Contra 166bea8b: 3 de 7 en rojo, L1, L2 -que dice CLEAN- y L5; los controles pasan.)
    L1 sin conversor: insert con StyleLookup -> la nota de la escritura lleva DSGN-199 con el motivo.
       ROJO contra 166bea8b (callaba)
    L2 ...y lint: no CLEAN, DSGN-199 con 1 lookup. ROJO contra 166bea8b (CLEAN)
    L3 control: un form FMX sin StyleLookup da CLEAN sin conversor
    L4 control: con el conversor, el mismo form da DSGN-175 (el juez existe y lo juzga)
    L5 delphi_styles lint sin conversor: STYLE-017 con el motivo (no esta desplegado). ROJO contra 166bea8b
    (El conversor que falla o se pasa de plazo da otro motivo, con su codigo: no se provoca aqui.)

  De tests\python\test_lookups_sin_juez_129.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TLookupsSinJuez129 = class(TPrueba)
  strict private
    function Servidor(const Nombre: string; Conversor: Boolean): TCliente;
    function Proyecto(const Srv_: TCliente; const Nombre: string): string;
    function Dijo(const T: string; const Nombre: string): Boolean;
  public
    procedure Mide; override;
  end;

function TLookupsSinJuez129.Servidor(const Nombre: string; Conversor: Boolean): TCliente;
begin
  // los renderizadores siempre: sin el lector del IDE el lint no dice CLEAN de nada (DSGN-154)
  var Suyos := RENDERIZADORES;
  if Conversor then
    Suyos := Suyos + [Bat.Arnes.CONVERSOR];
  var Exe_ := CopiaExe(Base + '\' + Nombre, Suyos);
  Result := Arranca([], 600, '', Exe_);
end;

function TLookupsSinJuez129.Proyecto(const Srv_: TCliente; const Nombre: string): string;
begin
  var D := Jaula + '\' + Nombre;
  var R := Srv_.Call('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', D]);
  Check(Format('fixture: %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  Result := D + '\UMain.fmx';
end;

{ Un texto sin etiqueta (SF_) por su formato. }
function TLookupsSinJuez129.Dijo(const T: string; const Nombre: string): Boolean;
begin
  Result := TRegEx.Match(T, PatronDeFormato(Nombre), [roSingleLine]).Success;
end;

procedure TLookupsSinJuez129.Mide;
begin
  var Sin: TCliente := Servidor('sin', False);
  var Form := Proyecto(Sin, 'ConLookup');
  var R := Sin.Call('delphi_designer', ['command', 'insert', 'path', Form, 'classname', 'TButton', 'component', 'Boton1',
    'props', 'StyleLookup=sinJuezAqui'], 300);
  Check('L1 sin conversor: la nota de la escritura dice DSGN-199 con el motivo. ROJO contra 166bea8b', not Fallo(R) and
    Es(R, SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT) and Dijo(R, SF_ESTILO_DEFECTO_SIN_CONVERSOR), Copy(R, 1, 800));
  R := Sin.Call('delphi_designer', ['command', 'lint', 'path', Form], 300);
  var M := TRegEx.Match(R, PatronDeFormato(SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT), [roSingleLine]);
  Check('L2 ...y lint: no CLEAN, DSGN-199 con 1 lookup de UMain.fmx. ROJO contra 166bea8b',
    not Es(R, SN_DESIGNER_LINT_OK_FMT) and M.Success and (M.Groups[1].Value = '1') and (M.Groups[2].Value = 'UMain.fmx'),
    Copy(R, 1, 800));
  var Limpio := Proyecto(Sin, 'SinLookup');
  R := Sin.Call('delphi_designer', ['command', 'lint', 'path', Limpio], 300);
  Check('L3 control: un form FMX sin StyleLookup, CLEAN sin conversor', Abre(R, SN_DESIGNER_LINT_OK_FMT) and
    not Es(R, SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT), Copy(R, 1, 600));
  var Estilos := Jaula + '\Estilos';
  CreaCarpeta(Estilos);
  Escribe(Estilos + '\Propio.style', Crlf('''
    object TStyleContainer
      object TLayout
        StyleName = 'propio'
      end
    end

    '''));
  R := Sin.Call('delphi_styles', ['command', 'lint', 'path', Estilos], 300);
  Check('L5 delphi_styles lint sin conversor: STYLE-017 con el motivo. ROJO contra 166bea8b', not Fallo(R) and
    Es(R, SN_STYLES_NO_DEFAULTS_FMT) and Dijo(R, SF_ESTILO_DEFECTO_SIN_CONVERSOR), Copy(R, 1, 800));
  var Con: TCliente := Servidor('con', True);
  R := Con.Call('delphi_designer', ['command', 'lint', 'path', Form], 300);
  Check('L4 control: con el conversor, el mismo form da DSGN-175 (hay juez y lo juzga)',
    Es(R, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT) and R.Contains('sinJuezAqui') and not Es(R, SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT),
    Copy(R, 1, 800));
end;

initialization
  Apunta('lookups_sin_juez_129', 'lookups sin juez 1.29 (A21)', TLookupsSinJuez129);

end.
