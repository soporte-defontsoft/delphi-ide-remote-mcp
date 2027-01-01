unit Bat.Round51;

{ Round 51: quien lee un fichero como UTF-8 ESTRICTO muere con el primer CP1252.

  Salio revisando un pendiente viejo ("delphi_styles lint escanea comentarios",
  que ya estaba arreglado): el lint leia los .pas con TEncoding.UTF8 "porque los
  lookups son ASCII" - pero el FICHERO no lo es. Un solo fuente en CP1252 con un
  acento, que es lo normal en un proyecto Delphi con anos, tumbaba el lint entero
  con "No mapping for the Unicode character". Es el gemelo del fallo CESU-8 del
  decodificador de hijos (test_round47).

  El paisaje: los otros lectores UTF-8 estrictos eran los del vault. Una nota
  guardada en CP1252 por un editor viejo no se podia ni leer.

  La regla: nadie decodifica a mano. El lector de la casa es
  Lsp.Deteccion.DecodeSourceBytes / Lsp.Puertas.PatchLoadText (BOM, UTF-8 estricto, y CP1252 solo
  cuando algun byte alto no forma secuencia valida).

  De tests\python\test_round51.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOK = 'r51';
  ACENTOS = 'Atención: el camión lleva señales';

type
  TRound51 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TRound51.Mide;
begin
  var Exedir := Base + '\srv';
  var Fuera := Base + '\fuera';
  var Vault := Base + '\vault';
  for var D in [Exedir, Jaula, Fuera, Vault] do
    CreaCarpeta(D);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R51]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]),
    Format('VaultPath=%s', [Vault]), 'VaultReadOnly=0', '']));
  // espera a que ESCUCHE (antes un sleep fijo de 3 s)
  ArrancaHttp(Port, nil);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  Cliente(Port, TOK);
  // L Un proyecto FMX de los de verdad: fuentes viejos en CP1252 con acentos.
  var Proy := Jaula + '\App';
  CreaCarpeta(Proy + '\Styles');
  EscribeDos(Proy + '\Styles\App.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'cardstyle'
      end
    end

    ''');
  EscribeCrudo(Proy + '\ULegado.pas', AAnsi(Format('unit ' +
      'ULegado;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'// %s. StyleLookup := ' +
      '''comentadostyle'';'#13#10'procedure P(B: TObject);'#13#10'begin'#13#10'  TButton(B).StyleLookup := ' +
      '''noexistestyle'';'#13#10'  TButton(B).StyleLookup := ''cardstyle'';'#13#10'end;'#13#10#13#10'end.'#13#10, [ACENTOS])));
  var R := Llama('delphi_styles', ['command', 'lint', 'path', Proy + '\Styles']);
  // no morir Y contestar: el informe del lint, que ha leido el estilo y el .pas (antes bastaba con no ver el error: un timeout
  // pasaba)
  var Lint := TJson.De(R);
  Check('L1 el lint de estilos no muere con un .pas en CP1252', not R.Contains('EEncodingError') and
    not R.Contains('No mapping') and (Lint['styleFiles'].Num = 1) and (Lint['lookupsUsed'].Num >= 1) and
    Lint.Trae('lookupsWithoutStyle'), Copy(R, 1, 240));
  Check('L2 ...ve el lookup que ningun estilo define', R.Contains('noexistestyle'), Copy(R, 1, 400));
  Check('L3 ...y NO cuenta el que esta en un comentario', not R.Contains('comentadostyle'), Copy(R, 1, 400));
  // V Un vault con una nota que alguien guardo en CP1252 con un editor viejo.
  EscribeCrudo(Vault + '\MEMORY.md', '# Indice'#13#10'- [[vieja]]'#13#10);
  EscribeCrudo(Vault + '\vieja.md', AAnsi(Format('# Nota vieja'#13#10#13#10'%s'#13#10, [ACENTOS])));
  R := Llama('vault_read', ['path', 'vieja.md']);
  // no morir Y contestar: la nota, con su cabecera y su primera linea
  Check('V1 vault_read de una nota en CP1252 no muere', not R.Contains('EEncodingError') and not R.Contains('No mapping') and
    Abre(R, SN_VAULT_CABECERA_NOTA_FMT) and (R.Split([#10])[0]).Contains('vieja.md') and R.Contains('1|# Nota vieja'),
    Copy(R, 1, 240));
  Check1252('V2 ...y los acentos llegan bien, no como U+FFFD', R.Contains('camión') and not R.Contains(#$FFFD),
    Copy(R, 1, 240));
  R := Llama('vault_search', ['pattern', 'lleva', 'target', 'content']);
  Check('V3 vault_search por contenido tampoco muere, y la encuentra', not R.Contains('No mapping') and R.Contains('vieja'),
    Copy(R, 1, 240));
  R := Llama('vault_read', []);
  Check('V4 el arranque del vault (reglas + indice) sigue contestando', not R.Contains('No mapping') and R.Contains('Indice'),
    Copy(R, 1, 240));
end;

initialization
  Apunta('round51', 'test_round51', TRound51);

end.
