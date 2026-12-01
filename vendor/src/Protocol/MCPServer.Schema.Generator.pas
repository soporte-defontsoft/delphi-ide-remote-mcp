unit MCPServer.Schema.Generator;

interface

uses
  System.SysUtils,
  System.Rtti,
  System.TypInfo,
  System.JSON;

type
  TMCPSchemaGenerator = class
  private
    class function GetJsonTypeFromRttiType(RttiType: TRttiType): string;
    class function CreateEnumValuesArray(RttiType: TRttiType): TJSONArray;
  public
    // [local change 2026-09-27] publica: el deserializador nombra un
    // parametro como lo publica el esquema ("create", no el "create_" de
    // Pascal): un nombrador para los dos
    class function GetPropertyJsonName(Prop: TRttiProperty; RType: TRttiType): string;
    // [local change 2026-09-27] publica: el deserializador la usa para
    // HACER CUMPLIR lo que el esquema publica (un solo lector del atributo)
    class function IsRequiredProperty(Prop: TRttiProperty): Boolean;
    // [local change 2026-11-26] el UNICO lector de [ConAlias]: un [Required] que
    // puede llegar por un alias no sale en "required" (C2 de la 1.29.4)
    class function LlegaPorAlias(Prop: TRttiProperty): Boolean;
    // [local change 2026-10-09] el UNICO lector de [JsonComoTexto]: el
    // esquema publica "array de objetos" y el deserializador acepta el JSON
    // en ese texto - la misma pregunta para lo que se promete y lo que se hace
    class function AceptaJsonComoTexto(Prop: TRttiProperty): Boolean;
    class function ElementosDeJsonComoTexto(Prop: TRttiProperty): string;
    // [local change 2026-11-10] el UNICO lector de [NumeroComoTexto]: un texto
    // que es un numero por contrato se publica como number
    class function PublicaComoNumero(Prop: TRttiProperty; out AConSigno: Boolean): Boolean;
    class function GenerateSchema(Cls: TClass): TJSONObject;
    class function GenerateSchemaFromInstance(Instance: TObject): TJSONObject;
  end;

implementation

uses
  System.Generics.Collections,
  Lsp.Attributes, // [local change 2026-10-09] [JsonComoTexto]
  MCPServer.Types;

{ TMCPSchemaGenerator }

class function TMCPSchemaGenerator.GenerateSchema(Cls: TClass): TJSONObject;
var
  Attr: TCustomAttribute;
  EnumArray: TJSONArray;
  JsonName: string;
  JsonType: string;
  Properties: TJSONObject;
  PropSchema: TJSONObject;
  RequiredArray: TJSONArray;
  RttiContext: TRttiContext;
  RttiProp: TRttiProperty;
  RttiType: TRttiType;
  Value: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('type', 'object');

  Properties := TJSONObject.Create;
  Result.AddPair('properties', Properties);
  RequiredArray := TJSONArray.Create;

  RttiContext := TRttiContext.Create;
  try
    RttiType := RttiContext.GetType(Cls);

    for RttiProp in RttiType.GetProperties do
    begin
      if RttiProp.IsReadable and RttiProp.IsWritable then
      begin
        JsonName := GetPropertyJsonName(RttiProp, RttiType);

        PropSchema := TJSONObject.Create;
        Properties.AddPair(JsonName, PropSchema);

        JsonType := GetJsonTypeFromRttiType(RttiProp.PropertyType);
        // [local change 2026-10-09] un texto que lleva un JSON por contrato
        // ([JsonComoTexto]: "edits") se publica como lo que es, un array de
        // objetos: el cliente que valida contra el esquema rechazaba el array
        // antes de llamar y el modelo acababa mandando un texto con el JSON
        // dentro (Hermes, 8-oct-2026). El texto se sigue aceptando (el
        // deserializador), por los clientes que tengan el esquema viejo.
        var ArrayDeObjetos := (JsonType = 'string') and AceptaJsonComoTexto(RttiProp);
        if ArrayDeObjetos then
          JsonType := 'array';
        // [local change 2026-11-10] ...y un texto que es un numero, como number:
        // un cliente que valida negaba 152 en una coordenada (C3 de
        // cierre-final-1-29-1); el deserializador acepta los dos
        // [local change 2026-11-11] ...como integer (y su minimum 0, el de abajo): el
        // binder solo acepta enteros no negativos, y "number" prometia 152.5, que
        // acababa en un "fuera de la imagen" que despistaba (revisor del paisaje de la 1.29.1)
        var ConSigno := False;
        if (JsonType = 'string') and PublicaComoNumero(RttiProp, ConSigno) then
          JsonType := 'integer';
        PropSchema.AddPair('type', JsonType);
        // [local change 2026-09-28] el binder rechaza un entero negativo en
        // TODOS los parametros (MotivoEntero): el esquema lo dice (decima)
        // [local change 2026-11-17] ...menos el texto marcado con signo, al que el
        // binder no pasa por MotivoEntero: las muescas de la rueda de
        // delphi_desktop van hacia los dos lados (D19 de la 1.29.3)
        if (JsonType = 'integer') and not ConSigno then
          PropSchema.AddPair('minimum', TJSONNumber.Create(0));

        // [local change 2026-10-14] el tipo de sus elementos, el que diga la
        // marca ([JsonComoTexto('string')]: "paths" de delphi_git, 1.19.0)
        if ArrayDeObjetos then
          PropSchema.AddPair('items', TJSONObject.Create(TJSONPair.Create('type',
            ElementosDeJsonComoTexto(RttiProp))))
        else if JsonType = 'array' then
          PropSchema.AddPair('items', TJSONObject.Create);

        EnumArray := nil;

        for Attr in RttiProp.GetAttributes do
        begin
          if Attr is SchemaDescriptionAttribute then
          begin
            PropSchema.AddPair('description', SchemaDescriptionAttribute(Attr).Description);
          end
          else if Attr is SchemaDefaultAttribute then
          begin
            // [local change] typed by the property's JSON type
            if (JsonType = 'integer') or (JsonType = 'number') then
              PropSchema.AddPair('default',
                TJSONNumber.Create(StrToIntDef(SchemaDefaultAttribute(Attr).Value, 0)))
            else if JsonType = 'boolean' then
              PropSchema.AddPair('default',
                TJSONBool.Create(SameText(SchemaDefaultAttribute(Attr).Value, 'true')))
            else
              PropSchema.AddPair('default', SchemaDefaultAttribute(Attr).Value);
          end
          else if Attr is SchemaEnumAttribute then
          begin
            EnumArray := TJSONArray.Create;
            for Value in SchemaEnumAttribute(Attr).Values do
              EnumArray.Add(Value);
          end;
        end;

        if not Assigned(EnumArray) then
          EnumArray := CreateEnumValuesArray(RttiProp.PropertyType);

        if Assigned(EnumArray) then
          PropSchema.AddPair('enum', EnumArray);

        // [local change 2026-11-26] ...salvo el que puede llegar por un alias: el
        // binder lo exige igual, ya con el alias aplicado
        if IsRequiredProperty(RttiProp) and not LlegaPorAlias(RttiProp) then
          RequiredArray.Add(JsonName);
      end;
    end;

    if RequiredArray.Count > 0 then
      Result.AddPair('required', RequiredArray)
    else
      RequiredArray.Free;
  finally
    RttiContext.Free;
  end;
end;

class function TMCPSchemaGenerator.GenerateSchemaFromInstance(Instance: TObject): TJSONObject;
begin
  Result := GenerateSchema(Instance.ClassType);
end;

class function TMCPSchemaGenerator.GetJsonTypeFromRttiType(RttiType: TRttiType): string;
begin
  case RttiType.TypeKind of
    // [local change 2026-09-28] el binder solo acepta enteros: "number"
    // prometia 1.5 (octava revision)
    tkInteger, tkInt64: Result := 'integer';
    tkFloat: Result := 'number';
    tkString, tkLString, tkWString, tkUString: Result := 'string';
    tkEnumeration:
      if RttiType.Name = 'Boolean' then
        Result := 'boolean'
      else
        Result := 'string';
    tkSet: Result := 'array';
    tkClass:
      if RttiType.Name = 'TJSONArray' then
        Result := 'array'
      else
        Result := 'object';
    tkArray, tkDynArray: Result := 'array';
  else
    Result := 'string';
  end;
end;

class function TMCPSchemaGenerator.GetPropertyJsonName(Prop: TRttiProperty; RType: TRttiType): string;
begin
  Result := LowerCase(Prop.Name);
  // [local change] A trailing underscore is a PASCAL problem, not part of the
  // parameter's name: `ClassName_` and `Create_` exist only because ClassName
  // and Create are taken in Delphi. Advertising them with the underscore made
  // the schema contradict every description, which says class= and
  // create=true (measured 2026-08-25: a client reading only the schema writes
  // classname_, one reading only the prose writes class). Deserialization
  // ignores underscores anyway - NormalizeKey strips them - so all spellings
  // keep working; this only stops the schema from teaching the ugly one.
  while Result.EndsWith('_') do
    Result := Result.Substring(0, Result.Length - 1);
end;

class function TMCPSchemaGenerator.IsRequiredProperty(Prop: TRttiProperty): Boolean;
var
  Attr: TCustomAttribute;
begin
  // [local change] Required only when it says so. Upstream had it the other
  // way round (required unless [Optional]), which published every parameter
  // of every tool as mandatory while the server happily accepted partial
  // calls - clients that validate the schema could not call anything.
  for Attr in Prop.GetAttributes do
    if Attr is RequiredAttribute then
      Exit(True);
  Result := False;
end;

class function TMCPSchemaGenerator.LlegaPorAlias(Prop: TRttiProperty): Boolean;
var
  Attr: TCustomAttribute;
begin
  for Attr in Prop.GetAttributes do
    if Attr is ConAliasAttribute then
      Exit(True);
  Result := False;
end;

class function TMCPSchemaGenerator.AceptaJsonComoTexto(Prop: TRttiProperty): Boolean;
var
  Attr: TCustomAttribute;
begin
  for Attr in Prop.GetAttributes do
    if Attr is JsonComoTextoAttribute then
      Exit(True);
  Result := False;
end;

class function TMCPSchemaGenerator.PublicaComoNumero(Prop: TRttiProperty; out AConSigno: Boolean): Boolean;
var
  Attr: TCustomAttribute;
begin
  AConSigno := False;
  for Attr in Prop.GetAttributes do
    if Attr is NumeroComoTextoAttribute then
    begin
      AConSigno := NumeroComoTextoAttribute(Attr).ConSigno;
      Exit(True);
    end;
  Result := False;
end;

class function TMCPSchemaGenerator.ElementosDeJsonComoTexto(Prop: TRttiProperty): string;
var
  Attr: TCustomAttribute;
begin
  for Attr in Prop.GetAttributes do
    if Attr is JsonComoTextoAttribute then
      Exit(JsonComoTextoAttribute(Attr).Items);
  Result := 'object';
end;

class function TMCPSchemaGenerator.CreateEnumValuesArray(RttiType: TRttiType): TJSONArray;
var
  EnumType: TRttiEnumerationType;
  Ordinal: Integer;
begin
  Result := nil;

  if not (RttiType is TRttiEnumerationType) then
    Exit;

  if RttiType.Handle = TypeInfo(Boolean) then
    Exit;

  EnumType := TRttiEnumerationType(RttiType);

  Result := TJSONArray.Create;
  for Ordinal := EnumType.MinValue to EnumType.MaxValue do
    Result.Add(GetEnumName(RttiType.Handle, Ordinal));
end;

end.