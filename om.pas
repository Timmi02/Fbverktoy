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
  LResources, LCLVersion, IB, Dialogs, sprak;

resourcestring
  sOmTittel = 'Om Fbverktoy';
  sOmUndertittel = 'Verktøy for Firebird-databaser';
  sOmVersjon = 'Versjon %s, bygd %s';
  sOmLisens = '© 2026 Atle Timland, Timland Data. MIT-lisens.';
  sOmClaude = 'Utviklet sammen med Claude (Opus 5.5) fra Anthropic.';
  sOmLaget = 'Laget med Lazarus %s og Free Pascal %s.';
  sOmKlient = 'Firebird-klient: %s';
  sOmTilkoblet = 'Tilkoblet: Firebird %s (%s)';
  sOmSprak = 'Språk:';
  sSprakAuto = 'Som systemet (%s)';
  sSprakNorsk = 'Norsk';
  sSprakEngelsk = 'English';

const
  ProgramVersjon = '1.0';
  Byggedato = {$I %DATE%};
  Nettsted = 'https://github.com/Timmi02/Fbverktoy';
  Firmaside = 'https://timland.no';

{ Logoen som bilde; Liten er versjonen for verktøylinjen. }
function LagLogo(Liten: Boolean): TPortableNetworkGraphic;

{ Viser Om-vinduet. Server er Firebird-versjonen til den tilkoblede
  databasen ('' når ingen er koblet til). }
procedure VisOm(const Server, Database: string);

{ Lagrer språkvalget og sier at det gjelder fra neste oppstart. }
procedure VelgSprak(V: TSprakValg);
{ Navnet på et valg, slik det vises i menyer. }
function SprakNavn(V: TSprakValg): string;

implementation

type
  TLenke = class
    procedure Klikk(Sender: TObject);
    procedure FirmaKlikk(Sender: TObject);
    procedure SprakEndret(Sender: TObject);
  end;

procedure TLenke.Klikk(Sender: TObject);
begin
  OpenURL(Nettsted);
end;

procedure TLenke.FirmaKlikk(Sender: TObject);
begin
  OpenURL(Firmaside);
end;

procedure TLenke.SprakEndret(Sender: TObject);
begin
  VelgSprak(TSprakValg(TComboBox(Sender).ItemIndex));
end;

function SprakNavn(V: TSprakValg): string;
begin
  case V of
    svNorsk: Result := sSprakNorsk;
    svEngelsk: Result := sSprakEngelsk;
  else
    if SystemSprak = 'en' then
      Result := Format(sSprakAuto, [sSprakEngelsk])
    else
      Result := Format(sSprakAuto, [sSprakNorsk]);
  end;
end;

procedure VelgSprak(V: TSprakValg);
var
  Ny: string;
begin
  if V = SprakValg then
    Exit;
  SettSprakValg(V);
  case V of
    svNorsk: Ny := 'nb';
    svEngelsk: Ny := 'en';
  else
    Ny := SystemSprak;
  end;
  { Meldingen står på begge språk, siden tekstene ennå er på det gamle. }
  if Ny = AktivtSprak then
    ShowMessage(NoEn('Språkvalget er lagret.', 'The language choice is saved.'))
  else
    ShowMessage('Språket byttes neste gang Fbverktoy startes.' + LineEnding +
      'The language changes the next time Fbverktoy starts.');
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
  SprakTekst: TLabel;
  Velger: TComboBox;
  V: TSprakValg;
  Firma: TLabel;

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
    F.Caption := sOmTittel;
    F.BorderStyle := bsDialog;
    F.Position := poMainFormCenter;
    F.ClientWidth := 660;
    F.ClientHeight := 260;

    Bilde := TImage.Create(F);
    Bilde.Parent := F;
    Bilde.SetBounds(20, 20, Logo.Width, Logo.Height);
    Bilde.Picture.Assign(Logo);
    Bilde.Cursor := crHandPoint;
    Bilde.Hint := Firmaside;
    Bilde.ShowHint := True;
    Bilde.OnClick := @Lenke.FirmaKlikk;
    { Firmasiden sentrert under logoen. }
    Firma := TLabel.Create(F);
    Firma.Parent := F;
    Firma.AutoSize := False;
    Firma.Alignment := taCenter;
    Firma.SetBounds(20, 20 + Logo.Height + 6, Logo.Width, 20);
    Firma.Caption := 'timland.no';
    Firma.Font.Color := clBlue;
    Firma.Font.Style := [fsUnderline];
    Firma.Cursor := crHandPoint;
    Firma.OnClick := @Lenke.FirmaKlikk;

    Tekst := TPanel.Create(F);
    Tekst.Parent := F;
    Tekst.BevelOuter := bvNone;
    Tekst.SetBounds(Logo.Width + 44, 20, F.ClientWidth - Logo.Width - 60, 200);

    Y := 0;
    Etikett('Fbverktoy', 18, True);
    Etikett(sOmUndertittel, 0, False);
    Etikett(Format(sOmVersjon, [ProgramVersjon, StringReplace(Byggedato, '/', '-', [rfReplaceAll])]), 0, False);
    Inc(Y, 6);
    Etikett(sOmLisens, 0, False);
    Etikett(sOmClaude, 0, False);
    with Etikett(Nettsted, 0, False) do
    begin
      Font.Color := clBlue;
      Font.Style := [fsUnderline];
      Cursor := crHandPoint;
      OnClick := @Lenke.Klikk;
    end;
    Inc(Y, 6);
    Etikett(Format(sOmLaget, [lcl_version, {$I %FPCVERSION%}]), 0, False);
    if Klient <> '' then
      Etikett(Format(sOmKlient, [Klient]), 0, False);
    if Server <> '' then
      Etikett(Format(sOmTilkoblet, [Server, ExtractFileName(Database)]), 0, False);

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
    { Språkvalget nede til venstre. }
    SprakTekst := TLabel.Create(F);
    SprakTekst.Parent := F;
    SprakTekst.Caption := sOmSprak;
    Velger := TComboBox.Create(F);
    Velger.Parent := F;
    Velger.Style := csDropDownList;
    for V := Low(TSprakValg) to High(TSprakValg) do
      Velger.Items.Add(SprakNavn(V));
    Velger.ItemIndex := Ord(SprakValg);
    Velger.SetBounds(20 + SprakTekst.Canvas.TextWidth(sOmSprak) + 8, Knapp.Top + 2, 200, 26);
    SprakTekst.SetBounds(20, Knapp.Top + 6, 100, 20);
    Velger.OnChange := @Lenke.SprakEndret;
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
