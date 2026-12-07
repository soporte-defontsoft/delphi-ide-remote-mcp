program DelphiFormRenderVcl;

{ Helper of the Delphi Remote MCP server: renders a VCL .dfm to a PNG of what
  the IDE designer shows, without showing anything on the server's desktop.
  Kept OUT of the server executable on purpose (the IDE's design packages are
  loaded into this process; if one of them crashes, this process dies and the
  server answers with the error). Invoked by delphi_designer command=preview.
  Arguments and output: FormRender.Comun / FormRenderProtocolo.inc.
  Exit codes: 0 ok, 1 error (ERROR= line), 2 usage, 3 timeout. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  FormRender.Comun in 'FormRender.Comun.pas',
  FormRender.Vcl in 'FormRender.Vcl.pas',
  FormRender.Textos in 'FormRender.Textos.pas',
  Lsp.DesignerForma in '..\Server\Lsp.DesignerForma.pas',
  Lsp.Pascal in '..\Server\Lsp.Pascal.pas',
  Lsp.ShaCache in '..\Server\Lsp.ShaCache.pas',
  Lsp.AtomosRtl in '..\Server\Lsp.AtomosRtl.pas',
  Lsp.Reparse in '..\Server\Lsp.Reparse.pas',
  Lsp.PascalDecl in '..\Server\Lsp.PascalDecl.pas',
  FormRender.Partes in 'FormRender.Partes.pas',
  Lsp.Json in '..\Server\Lsp.Json.pas';

// el .res del proyecto, como en todo programa del IDE: lleva el manifiesto que
// su build compone (Common Controls 6, como bds.exe; sin el, un control nativo
// no se creaba: 1.27)
{$R *.res}

begin
  ExitCode := Main;
end.
