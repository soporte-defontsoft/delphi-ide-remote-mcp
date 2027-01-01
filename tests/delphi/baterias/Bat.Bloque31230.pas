unit Bat.Bloque31230;

{ Bloque 3 de la 1.23: reglas que vivian dos o tres veces, una sola.

    C1 (A16) get de un componente que no esta: la negativa de los comandos que
       escriben (DSGN-078), con los nombres del form (ROJO hasta la 1.23: DSGN-017)
    C2 (A23) delphi_create form-vcl formname=Begin: se niega y no se escribe nada
       (ROJO hasta la 1.23: escribia "Begin: TBegin", que no compila)
    C3 (A33) set-version en una consola con VerInfo_IncludeVerInfo=yes, que msbuild
       lee como verdad: no dice que la version no se incluye (ROJO hasta la 1.23)
    C4 (A37) set-output output=none vuelve a lo de RAD Studio, como default
       (ROJO hasta la 1.23: escribia una carpeta "none")
    C5 (A20, guarda) un preview con out=: 'screenshot' y 'screenshotBytes', que
       compone DeliverCapture para toda tool que captura

  De tests\python\test_bloque3_1230.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBloque31230 = class(TPrueba)
  strict private
    function LeeUno(const Ruta: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TBloque31230.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TBloque31230.LeeUno(const Ruta: string): string;
begin
  Result := TextoUtf8(Ruta);
end;

procedure TBloque31230.Mide;
begin
  // C5: el preview, con sus renderizadores
  Arranca([], 300);
  var Vcl := Jaula + '\V';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PV', 'dir', Vcl], 120);
  var Dpr := Vcl + '\PV.dpr';
  var Dfms := LosQue(Nombres(Vcl), function(const F: string): Boolean
begin
  Result := F.EndsWith('.dfm');
end);
  var Dfm: string;
  if Dfms <> nil then
    Dfm := Vcl + '\' + Dfms[0]
  else
    Dfm := '';
  var R := Llama('delphi_designer', ['command', 'get', 'path', Dfm, 'component', 'NoEsta'], 120);
  // los nombres del form, el del propio form leido del .dfm: 'NoEsta' era solo el eco de lo pedido (revisor de baterias de la
  // 1.27)
  var Cabeza: string := '';
  if Dfm <> '' then
    Cabeza := LeeUno(Dfm);
  var M := TRegEx.Match(Cabeza, '\A\s*(?:object|inherited)\s+(\w+)');
  Check('C1 get de un componente que no esta: DSGN-078, con los nombres del form', Rechazado(R) and
    Es(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and R.Contains('NoEsta') and M.Success and R.Contains(M.Groups[1].Value),
    Dice([M.Success and (M.Groups[1].Value <> ''), Copy(R, 1, 300)]));
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UBegin', 'formname', 'Begin', 'project', Dpr], 120);
  Check('C2 form-vcl formname=Begin: se niega (CREATE-026) y no escribe la unit', Rechazado(R) and
    Es(R, SR_CREATE_IDENTIFICADOR_FORM_FMT) and not Existe(Vcl + '\UBegin.pas'), Copy(R, 1, 300));
  var Con := Jaula + '\C';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PC', 'dir', Con], 120);
  var Dproj := Con + '\PC.dproj';
  // la nota, del catalogo (sin etiqueta: es un trozo); y su control, la misma consola SIN VerInfo_IncludeVerInfo, donde SI
  // sale: sin el, "no lo dice" pasaba con cualquier respuesta, y not rechazado dejaba pasar un timeout (revisor de baterias de
  // la 1.27)
  var NotaVI := Copy(SF_CFG_VERSION_NO_INCLUIDA, 1, 60);
  R := Llama('delphi_config', ['command', 'set-version', 'project', Dproj, 'version', '1.2.3.3']);
  Check('C3a (control) set-version en la consola sin VerInfo_IncludeVerInfo: dice que no se incluye',
    Abre(R, SN_CONFIG_VERSION_OK_FMT) and R.Contains(NotaVI), Copy(R, 1, 400));
  var X := LeeUno(Dproj);
  M := TRegEx.Match(X, '<PropertyGroup Condition=\"''\$\(Base\)''!=''''\">');
  X := Copy(X, 1, M.Index - 1 + M.Length) + #13#10'        <VerInfo_IncludeVerInfo>yes</VerInfo_IncludeVerInfo>' +
    X.Substring(M.Index - 1 + M.Length);
  Escribe(Dproj, X);
  R := Llama('delphi_config', ['command', 'set-version', 'project', Dproj, 'version', '1.2.3.4']);
  Check('C3 set-version con VerInfo_IncludeVerInfo=yes (verdad para msbuild): no dice que no se incluye',
    Abre(R, SN_CONFIG_VERSION_OK_FMT) and not R.Contains(NotaVI), Copy(R, 1, 400));
  Llama('delphi_config', ['command', 'set-output', 'project', Dproj, 'output', 'bin']);
  R := Llama('delphi_config', ['command', 'set-output', 'project', Dproj, 'output', 'none']);
  X := LeeUno(Dproj);
  Check('C4 set-output output=none vuelve a lo de RAD Studio, sin una carpeta "none"', not Fallo(R) and
    R.Contains(SF_CFG_RAD_STUDIO_DEFAULT) and not Alguno(Todas(X, '<DCC_ExeOutput>([^<]*)'), function(const V: string): Boolean
begin
  Result := V.ToLower.Contains('none');
end), Dice([Copy(R, 1, 300), Junta(Copy(Todas(X, '<DCC_ExeOutput>[^<]*'), 0, 3))]));
  var Sale := Jaula + '\cap.png';
  R := Llama('delphi_designer', ['command', 'preview', 'path', Dfm, 'out', Sale, 'inline', False], 240);
  var J: TJson;
  if R.TrimLeft.StartsWith('{') then
    J := TJson.De(R)
  else
    J := TJson.De('{}');
  Check('C5 (guarda) preview con out=: screenshot y screenshotBytes, de DeliverCapture', Existe(Sale) and
    (J['screenshotBytes'].Num = Length(Crudo(Sale))) and J['screenshot'].Txt.Contains('cap.png'), Copy(R, 1, 400));
end;

initialization
  Apunta('bloque3_1230', 'bloque 3 de la 1.23: una regla donde habia dos', TBloque31230);

end.
