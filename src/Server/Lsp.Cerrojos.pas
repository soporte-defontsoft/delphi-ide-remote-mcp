unit Lsp.Cerrojos;

{ Un cerrojo por CLAVE: el mismo para la misma clave, creado la primera vez que
  se pide y vivo mientras viva quien los guarda. Para lo que no puede ir de dos
  en dos sobre lo MISMO y si en paralelo sobre lo distinto: un gesto de
  escritorio por maquina (Mcp.Tools.Desktop, por perfil), un inicio de sesion
  por credencial (Mcp.Tools.Api, por la huella del login). Estaba escrito dos
  veces, cada una con su diccionario, su guarda y su alta (M4 del revisor del
  paisaje de la 1.35): el siguiente que lo necesite es una variable de esta
  clase, no otra copia.

  La clave va tal cual: quien llama la compone con SU nombrador (la de un
  perfil, la huella de un login), y dos claves distintas son dos cerrojos. }

interface

uses
  System.SyncObjs,
  System.Generics.Collections;

type
  TCerrojosPorClave = class
  private
    // solo guarda el diccionario, un instante: nunca se espera bajo ella
    FGuarda: TCriticalSection;
    FCerrojos: TObjectDictionary<string, TCriticalSection>;
  public
    constructor Create;
    destructor Destroy; override;
    { El cerrojo de AClave: el mismo cada vez; uno nuevo la primera. }
    function De(const AClave: string): TCriticalSection;
  end;

implementation

constructor TCerrojosPorClave.Create;
begin
  inherited Create;
  FGuarda := TCriticalSection.Create;
  FCerrojos := TObjectDictionary<string, TCriticalSection>.Create([doOwnsValues]);
end;

destructor TCerrojosPorClave.Destroy;
begin
  FCerrojos.Free;
  FGuarda.Free;
  inherited;
end;

function TCerrojosPorClave.De(const AClave: string): TCriticalSection;
begin
  FGuarda.Enter;
  try
    if not FCerrojos.TryGetValue(AClave, Result) then
    begin
      Result := TCriticalSection.Create;
      FCerrojos.Add(AClave, Result);
    end;
  finally
    FGuarda.Leave;
  end;
end;

end.
