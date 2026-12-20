unit om;

(* Om-vinduet og logoen i verktøylinjen.

   Logoen ligger i logo.lrs, laget med
     lazres logo.lrs td_logo.png td_liten.png
   td_logo.png er logoen i full størrelse, td_liten.png er skalert til
   verktøylinjen med litt tykkere streker, så den kan leses i liten størrelse. *)

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, Forms, StdCtrls, ExtCtrls, Buttons, LCLIntf,
  LResources, LCLVersion, IB;

const
  ProgramVersjon = '1.0';
  Byggedato = {$I %DATE%};
  Nettsted = 'https://github.com/Timmi02/Fbverktoy';

{ Logoen som bilde; Liten er versjonen for verktøylinjen. }
function LagLogo(Liten: Boolean): TPortableNetworkGraphic;

{ Viser Om-vinduet. Server er Firebird-versjonen til den tilkoblede
  databasen ('' når ingen er koblet til). }
procedure VisOm(const Server, Database: string);

implementation

type
  TLenke = class
    procedure Klikk(Sender: TObject);
  end;

procedure TLenke.Klikk(Sender: TObject);
begin
  OpenURL(Nettsted);
end;

function LagLogo(Liten: Boolean): TPortableNetworkGraphic;
begin
  Result := TPortableNetworkGraphic.Create;
  if Liten then
    Result.LoadFromLazarusResource('td_liten')
  else
    Result.LoadFromLazarusResource('td_logo');
end;

function Klient: string;
begin
  { Versjonen av fbclient som er lastet; tom hvis den ikke finnes. }
  try
    Result := FirebirdAPI.GetImplementationVersion;
  except
    Result := '';
  end;
end;

procedure VisOm(const Server, Database: string);
var
  F: TForm;
  Bilde: TImage;
  Tekst: TPanel;
  Y: Integer;
  Lenke: TLenke;
  Knapp: TButton;
  Logo: TPortableNetworkGraphic;

  function Etikett(const S: string; Storrelse: Integer; Fet: Boolean): TLabel;
  begin
    Result := TLabel.Create(F);
    Result.Parent := Tekst;
    Result.Left := 0;
    Result.Top := Y;
    Result.Caption := S;
    if Storrelse > 0 then
      Result.Font.Size := Storrelse;
    if Fet then
      Result.Font.Style := [fsBold];
    Result.AutoSize := True;
    Y := Y + Result.Canvas.TextHeight('Ag') + 6;
    if Storrelse > 12 then
      Inc(Y, 6);
  end;

begin
  F := TForm.CreateNew(nil);
  Lenke := TLenke.Create;
  Logo := LagLogo(False);
  try
    F.Caption := 'Om Fbverktoy';
    F.BorderStyle := bsDialog;
    F.Position := poMainFormCenter;
    F.ClientWidth := 600;
    F.ClientHeight := 260;

    Bilde := TImage.Create(F);
    Bilde.Parent := F;
    Bilde.SetBounds(20, 20, Logo.Width, Logo.Height);
    Bilde.Picture.Assign(Logo);

    Tekst := TPanel.Create(F);
    Tekst.Parent := F;
    Tekst.BevelOuter := bvNone;
    Tekst.SetBounds(Logo.Width + 44, 20, F.ClientWidth - Logo.Width - 60, 200);

    Y := 0;
    Etikett('Fbverktoy', 18, True);
    Etikett('Verktøy for Firebird-databaser', 0, False);
    Etikett('Versjon ' + ProgramVersjon + ', bygd ' + StringReplace(Byggedato, '/', '-', [rfReplaceAll]), 0, False);
    Inc(Y, 6);
    Etikett('© 2026 Atle Timland, Timland Data. MIT-lisens.', 0, False);
    Etikett('Utviklet sammen med Claude (Opus 5.5) fra Anthropic.', 0, False);
    with Etikett(Nettsted, 0, False) do
    begin
      Font.Color := clBlue;
      Font.Style := [fsUnderline];
      Cursor := crHandPoint;
      OnClick := @Lenke.Klikk;
    end;
    Inc(Y, 6);
    Etikett('Laget med Lazarus ' + lcl_version + ' og Free Pascal ' + {$I %FPCVERSION%} + '.', 0, False);
    if Klient <> '' then
      Etikett('Firebird-klient: ' + Klient, 0, False);
    if Server <> '' then
      Etikett('Tilkoblet: Firebird ' + Server + ' (' + ExtractFileName(Database) + ')', 0, False);

    Knapp := TButton.Create(F);
    Knapp.Parent := F;
    Knapp.Caption := 'OK';
    Knapp.ModalResult := mrOK;
    Knapp.Default := True;
    Knapp.Cancel := True;
    Knapp.SetBounds(F.ClientWidth - 100, F.ClientHeight - 44, 80, 30);
    if Y + 20 + 50 > F.ClientHeight then
    begin
      F.ClientHeight := Y + 20 + 50;
      Knapp.Top := F.ClientHeight - 44;
    end;
    Tekst.Height := Y;
    F.ShowModal;
  finally
    Logo.Free;
    Lenke.Free;
    F.Free;
  end;
end;

initialization
  {$I logo.lrs}

end.
