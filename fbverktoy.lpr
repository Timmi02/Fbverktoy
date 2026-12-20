program fbverktoy;

{$mode delphi}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, sprak, hoved;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.CreateForm(THovedForm, HovedForm);
  Application.Run;
end.
