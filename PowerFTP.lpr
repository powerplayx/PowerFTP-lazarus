program PowerFTP;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces, Forms, SysUtils, Classes,
  PowerFTP.MainForm;

{$IFDEF WINDOWS}
{$R *.res}
{$ENDIF}

var
  MainForm: TPowerFTPMainForm;
begin
  Application.Scaled := True;
  Application.Title := 'PowerFTP';
  Application.Initialize;
  Application.CreateForm(TPowerFTPMainForm, MainForm);
  Application.Run;
end.
