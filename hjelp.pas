unit hjelp;

{ Hjelpevinduet: én HTML-side per språk, lagt inn i programmet (hjelp.lrs, laget
  med lazres fra hjelp/hjelp_nb.html og hjelp/hjelp_en.html). F1 åpner det ved
  delen om fanen eller ruten man står i. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Forms, StdCtrls, ExtCtrls, LCLType, LCLIntf,
  LResources, IpHtml, sprak;

resourcestring
  sHjelpTittel = 'Hjelp til Fbverktoy';
  sHjelpInnhold = 'Innhold';
  sHjelpLukk = 'Lukk';
  sHjelpMangler = 'Hjelpeteksten mangler i programmet.';

{ Viser hjelpen ved ankeret Emne (for eksempel 'sql' eller 'diagram').
  Tomt emne gir innholdslisten. }
procedure VisHjelp(const Emne: string);

implementation

type
  THjelpVindu = class(TForm)
  private
    FHtml: TIpHtmlPanel;
    procedure Lenke(Sender: TObject);
    procedure InnholdClick(Sender: TObject);
    procedure LukkClick(Sender: TObject);
    procedure Tast(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    constructor CreateNew(AOwner: TComponent; Num: Integer = 0); override;
    procedure GaTil(const Emne: string);
  end;

var
  Vindu: THjelpVindu = nil;

function HjelpTekst: string;
var
  R: TLResource;
begin
  R := LazarusResources.Find('hjelp_' + AktivtSprak);
  if R = nil then
    R := LazarusResources.Find('hjelp_nb');
  if R = nil then
    Result := '<html><body><p>' + sHjelpMangler + '</p></body></html>'
  else
    Result := R.Value;
end;

constructor THjelpVindu.CreateNew(AOwner: TComponent; Num: Integer);
var
  Topp: TPanel;
  Knapp: TButton;
begin
  inherited CreateNew(AOwner, Num);
  Caption := sHjelpTittel;
  Width := 780;
  Height := 680;
  Position := poScreenCenter;
  KeyPreview := True;
  OnKeyDown := @Tast;

  Topp := TPanel.Create(Self);
  Topp.Parent := Self;
  Topp.Align := alTop;
  Topp.Height := 36;
  Topp.BevelOuter := bvNone;
  Knapp := TButton.Create(Self);
  Knapp.Parent := Topp;
  Knapp.Caption := sHjelpInnhold;
  Knapp.AutoSize := True;
  Knapp.Left := 6;
  Knapp.Top := 4;
  Knapp.OnClick := @InnholdClick;
  Knapp := TButton.Create(Self);
  Knapp.Parent := Topp;
  Knapp.Caption := sHjelpLukk;
  Knapp.AutoSize := True;
  Knapp.Anchors := [akTop, akRight];
  Knapp.AnchorSide[akRight].Control := Topp;
  Knapp.AnchorSide[akRight].Side := asrRight;
  Knapp.BorderSpacing.Right := 6;
  Knapp.Top := 4;
  Knapp.OnClick := @LukkClick;

  FHtml := TIpHtmlPanel.Create(Self);
  FHtml.Parent := Self;
  FHtml.Align := alClient;
  FHtml.DefaultTypeFace := 'Sans';
  FHtml.DefaultFontSize := 10;
  FHtml.OnHotClick := @Lenke;
  FHtml.SetHtmlFromStr(HjelpTekst);
end;

procedure THjelpVindu.GaTil(const Emne: string);
begin
  if Emne = '' then
    FHtml.MakeAnchorVisible('innhold')
  else
    FHtml.MakeAnchorVisible(Emne);
end;

procedure THjelpVindu.Lenke(Sender: TObject);
var
  Url: string;
begin
  Url := FHtml.HotURL;
  if (Url <> '') and (Url[1] = '#') then
    GaTil(Copy(Url, 2, MaxInt))
  else if Url <> '' then
    OpenURL(Url);
end;

procedure THjelpVindu.InnholdClick(Sender: TObject);
begin
  GaTil('');
end;

procedure THjelpVindu.LukkClick(Sender: TObject);
begin
  Close;
end;

procedure THjelpVindu.Tast(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Close;
    Key := 0;
  end;
end;

procedure VisHjelp(const Emne: string);
begin
  if Vindu = nil then
    Vindu := THjelpVindu.CreateNew(Application);
  Vindu.Show;
  Vindu.BringToFront;
  { Ankeret finnes først når siden er lagt ut i vinduet. }
  Application.ProcessMessages;
  Vindu.GaTil(Emne);
end;

initialization
  {$I hjelp.lrs}

end.
