unit diagram;

(* ER-diagram: tabeller som bokser og relasjoner som streker.

   Modellen (TDiagram) fylles av hovedvinduet fra databasen. Ekte fremmednøkler
   tegnes med hel strek. Mangler de (vanlig i databaser som kom fra Paradox),
   gjettes relasjoner ut fra feltnavn og datatype; de tegnes stiplet.

   Koordinatene i modellen er i skjermpunkter ved zoom 1. *)

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Contnrs, Controls, Graphics, Forms, ExtCtrls, LCLType, Menus, IniFiles,
  Dialogs, Printers, PrintersDlgs;

type
  TDiagFelt = class
  public
    Navn, Typ, Klasse: string;
    PK, FK: Boolean;
  end;

  TDiagTabell = class
  public
    Navn: string;
    Felter: TObjectList;
    X, Y, B, H: Double;
    Komp: Integer;
    Plassert: Boolean;
    Synlig: Boolean;        { False når den er utenfor et utsnitt }
    HelX, HelY: Double;     { plasseringen i helhetsbildet mens et utsnitt vises }
    constructor Create(const ANavn: string);
    destructor Destroy; override;
    function Felt(I: Integer): TDiagFelt;
    function FeltNr(const ANavn: string): Integer;
    function PkAntall: Integer;
    function ForstePk: TDiagFelt;
  end;

  TRelArt = (raEkte, raGjettet, raEnTilEn);

  TDiagRel = class
  public
    Fra, Til: TDiagTabell;   { Fra peker på Til (barn → forelder) }
    FraFelt, TilFelt: string;
    Art: TRelArt;
    Navn: string;
    Bekreftet: Boolean;   { gjetning du har godkjent }
    Manuell: Boolean;     { lagt til av deg }
    function Nokkel: string;
  end;

  TDiagram = class
  private
    FLinje, FHode, FMerke: Double;
    procedure Kraft(L: TList);
  public
    Tabeller, Relasjoner: TObjectList;
    { Dine valg, lagret i .diagram-filen. Nøkkel: FRA.FELT>TIL }
    Fjernet, Godkjent, LagtTil: TStringList;
    Utsnitt: string;   { tabellen et utsnitt er bygd rundt, '' = hele databasen }
    constructor Create;
    destructor Destroy; override;
    procedure Tom;
    procedure LesValg(const Fil: string);
    procedure BrukValg;
    procedure MerkFK;
    function LeggTilRel(Fra: TDiagTabell; const FraFelt: string; Til: TDiagTabell): TDiagRel;
    procedure VisUtsnitt(const Navn: string);
    procedure VisHele;
    function Vises(R: TDiagRel): Boolean;
    function Tabell(I: Integer): TDiagTabell;
    function Rel(I: Integer): TDiagRel;
    function Finn(const Navn: string): TDiagTabell;
    procedure LeggFelt(const Tab, Navn, Typ, Klasse: string);
    procedure SettPK(const Tab, Felt: string);
    procedure LeggEkte(const Navn, FraTab, FraFelter, TilTab, TilFelter: string);
    procedure Gjett;
    function Antall(Art: TRelArt): Integer;
    procedure Mal(C: TCanvas);
    procedure Plasser;
    procedure Grenser(out B, H: Double);
    function BrukFil(const Fil: string; out Nye: Integer): Boolean;
    procedure SkrivFil(const Fil: string);
    function RadY(T: TDiagTabell; const Felt: string): Double;
    property Linje: Double read FLinje;
    property Hode: Double read FHode;
    property Merke: Double read FMerke;
  end;

  TMeldingEvent = procedure(const Tekst: string) of object;

  { Det samme diagrammet tegnes på skjerm, skriver, til SVG og til DXF.
    Koordinatene er modellens (zoom 1). Lag er DXF-laget; '' = bare pynt. }
  TFlate = class
  public
    procedure Rekt(X, Y, B, H: Double; Fyll, Kant: TColor; Bredde: Double; const Lag: string); virtual; abstract;
    procedure Linje(X1, Y1, X2, Y2: Double; Farge: TColor; Bredde: Double; Stiplet: Boolean;
      const Lag: string); virtual; abstract;
    { Y er toppen av teksten; Hoyre: X er høyre kant. }
    procedure Tekst(X, Y: Double; const S: string; Fet: Boolean; Farge: TColor; Hoyre: Boolean;
      const Lag: string); virtual; abstract;
  end;

  TCanvasFlate = class(TFlate)
  private
    C: TCanvas;
    Z, OX, OY: Double;
    function PX(V: Double): Integer;
    function PY(V: Double): Integer;
  public
    PennSkala: Double;   { strektykkelse: 1 på skjerm, større på skriver }
    constructor Create(AC: TCanvas; AZoom, AX, AY: Double);
    procedure Rekt(X, Y, B, H: Double; Fyll, Kant: TColor; Bredde: Double; const Lag: string); override;
    procedure Linje(X1, Y1, X2, Y2: Double; Farge: TColor; Bredde: Double; Stiplet: Boolean;
      const Lag: string); override;
    procedure Tekst(X, Y: Double; const S: string; Fet: Boolean; Farge: TColor; Hoyre: Boolean;
      const Lag: string); override;
  end;

  TSvgFlate = class(TFlate)
  private
    L: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Rekt(X, Y, B, H: Double; Fyll, Kant: TColor; Bredde: Double; const Lag: string); override;
    procedure Linje(X1, Y1, X2, Y2: Double; Farge: TColor; Bredde: Double; Stiplet: Boolean;
      const Lag: string); override;
    procedure Tekst(X, Y: Double; const S: string; Fet: Boolean; Farge: TColor; Hoyre: Boolean;
      const Lag: string); override;
    procedure Lagre(const Fil: string; B, H: Double);
  end;

  TDxfFlate = class(TFlate)
  private
    L: TStringList;
    HTot: Double;
    procedure Kode(N: Integer; const V: string);
    procedure Strek(X1, Y1, X2, Y2: Double; const Lag: string; Stiplet: Boolean);
  public
    constructor Create(AHoyde: Double);
    destructor Destroy; override;
    procedure Rekt(X, Y, B, H: Double; Fyll, Kant: TColor; Bredde: Double; const Lag: string); override;
    procedure Linje(X1, Y1, X2, Y2: Double; Farge: TColor; Bredde: Double; Stiplet: Boolean;
      const Lag: string); override;
    procedure Tekst(X, Y: Double; const S: string; Fet: Boolean; Farge: TColor; Hoyre: Boolean;
      const Lag: string); override;
    procedure Lagre(const Fil: string; B: Double);
  end;
  TFkEvent = procedure(const Fra, FraFelt, Til, TilFelt: string) of object;

  TDiagramVisning = class(TScrollBox)
  private
    FBoks: TPaintBox;
    FMaal: TBitmap;
    FZoom: Double;
    FMeny: TPopupMenu;
    FValgt, FDra: TDiagTabell;     { valgt boks, boks som dras }
    FDraFra: TPoint;               { musen da dragingen startet (skjerm) }
    FDraStart: TPoint;             { … og boksens X, Y da (modell) }
    FPanorer, FFlyttet: Boolean;
    FPanStart: TPoint;             { rullefeltenes posisjon da panoreringen startet }
    FKobleTab: TDiagTabell;        { «Legg til relasjon»: venter på klikk på måltabellen }
    FKobleFelt: string;
    FMenyTab: TDiagTabell;         { det høyreklikket traff }
    FMenyFelt: string;
    FMenyRel: TDiagRel;
    FMappe: string;                { sist brukte mappe for eksport }
    function TreffRel(X, Y: Integer): TDiagRel;
    procedure Endret;
    procedure UtsnittClick(Sender: TObject);
    procedure HeleClick(Sender: TObject);
    procedure KobleClick(Sender: TObject);
    procedure GodkjennClick(Sender: TObject);
    procedure FjernClick(Sender: TObject);
    procedure SqlClick(Sender: TObject);
    procedure GjenopprettClick(Sender: TObject);
    procedure MusNed(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure MusFlytt(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure MusOpp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    function Treff(X, Y: Integer): TDiagTabell;
    procedure SjekkPekere;
    procedure Melde(const Tekst: string);
    procedure TilpassClick(Sender: TObject);
    procedure HundreClick(Sender: TObject);
    procedure PlasserClick(Sender: TObject);
    procedure ZoomRundt(Z: Double; Skjerm: TPoint);
    procedure Tegn(Sender: TObject);
    procedure TegnPaa(F: TFlate);
    procedure EksportClick(Sender: TObject);
    procedure SkrivUtClick(Sender: TObject);
    procedure Hjul(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
    procedure TegnRel(F: TFlate; R: TDiagRel);
    procedure TegnTabell(F: TFlate; T: TDiagTabell);
    procedure SettFont(C: TCanvas; Fet: Boolean);
    function S(V: Double): Integer;
  public
    Diagram: TDiagram;
    Tomtekst: string;
    DbNavn: string;           { databasens navn, forslag til filnavn ved eksport }
    OnMelding: TMeldingEvent;
    OnEndret: TNotifyEvent;   { boksene er flyttet: plasseringen bør lagres }
    OnLesInn: TNotifyEvent;   { diagrammet må leses fra databasen på nytt }
    OnFkSql: TFkEvent;        { «SQL for fremmednøkkel» }
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Oppdater(const Fil: string = '');
    procedure SettZoom(Z: Double);
    procedure Tilpass;
    procedure LagrePng(const Fil: string; Z: Double);
    procedure LagreSvg(const Fil: string);
    procedure LagreDxf(const Fil: string);
    { Skriver ut til Printer uten dialog; gir skriftstørrelsen i pt. }
    function SkrivUtNa(const Tittel: string): string;
    function Grunnnavn: string;
    procedure TilpassVindu;
    procedure VisUtsnitt(const Navn: string);
    procedure VisHele;
    { Høyreklikkmenyen for punktet X, Y i lerretet (bygges, vises ikke). }
    procedure ByggMeny(X, Y: Integer);
    procedure Rute(R: TDiagRel; out X1, Y1, X2, Y2, XM, O1, O2: Double);
    property Meny: TPopupMenu read FMeny;
    property Zoom: Double read FZoom;
    property Valgt: TDiagTabell read FValgt write FValgt;
  end;

implementation

resourcestring
  sDGUtsnittTittel = 'Utsnitt: %s og naboene';
  { -- meldinger og dialoger -- }
  sDGZoom = 'Zoom %s %%';
  sDGBokseneErPlassertAutomatiskPaNytt = 'Boksene er plassert automatisk på nytt';
  sDGUtsnittOgNaboerFlytterDuBokser = 'Utsnitt: %s og %s naboer. Flytter du bokser her, lagres det ikke. Høyreklikk → Vis hele databasen for å gå tilbake.';
  sDGHeleDatabasen = 'Hele databasen';
  sDGKlikkPaTabellenSomPekerPa = 'Klikk på tabellen som %s.%s peker på. Klikk utenfor en tabell for å avbryte.';
  sDGGodkjentDenTegnesNaMedHel = 'Godkjent: %s.%s → %s. Den tegnes nå med hel strek.';
  sDGFjernet = 'Fjernet: %s.%s → %s';
  sDGDeFjernedeRelasjoneneErTilbake = 'De fjernede relasjonene er tilbake';
  sDGRelasjonenErLagtTil = 'Relasjonen %s.%s → %s er lagt til';
  sDGAvbruttIngenRelasjonLagtTil = 'Avbrutt, ingen relasjon lagt til';
  sDGFeltRelasjonerDraForAFlytte = '%s: %s felt, %s relasjoner. Dra for å flytte, klikk utenfor for å oppheve.';
  sDGFbverktoy = 'Fbverktoy - %s';
  sDGLagreDiagrammetSomBilde = 'Lagre diagrammet som bilde';
  sDGPNGBildePngPng = 'PNG-bilde (*.png)|*.png';
  sDGLagreDiagrammetSomSVG = 'Lagre diagrammet som SVG';
  sDGSVGTegningSvgSvg = 'SVG-tegning (*.svg)|*.svg';
  sDGLagreDiagrammetSomDXFLibreCADAutoC = 'Lagre diagrammet som DXF (LibreCAD, AutoCAD)';
  sDGDXFTegningDxfDxf = 'DXF-tegning (*.dxf)|*.dxf';
  sDGLagret = 'Lagret %s';
  sDGKunneIkkeLagre = 'Kunne ikke lagre: %s';
  sDGSkrevetUtPaEttArkTeksten = 'Skrevet ut på ett ark. Teksten ble %s pt; er det for smått, velg A3 i skriverens egenskaper eller skriv ut et utsnitt.';
  sDGUtskriftenFeilet = 'Utskriften feilet: %s';
  { -- menyer og faner -- }
  sDMVisBare = 'Vis bare %s og naboene';
  sDMLeggTilRelasjon = 'Legg til relasjon fra %s …';
  sDMEkteFremmednokkel = 'Ekte fremmednøkkel %s';
  sDMGodkjent = 'godkjent';
  sDMArtFremmed = 'fremmednøkkel';
  sDMArtGjettet = 'gjettet';
  sDMArtEnTilEn = '1:1, gjettet';
  sDMGjenopprettFjernede = 'Gjenopprett fjernede relasjoner (%d)';
  sDMGodkjennRelasjonen = 'Godkjenn relasjonen';
  sDMFjernRelasjonen = 'Fjern relasjonen';
  sDMSQLForFremmednokkel = 'SQL for fremmednøkkel …';
  sDMVisHeleDatabasen = 'Vis hele databasen';
  sDMTilpassTilVinduet = 'Tilpass til vinduet';
  sDMZoom100 = 'Zoom 100 %';
  sDMPlasserAutomatiskPaNytt = 'Plasser automatisk på nytt';
  sDMLagreSomBildePNG = 'Lagre som bilde (PNG) …';
  sDMLagreSomSVG = 'Lagre som SVG …';
  sDMLagreSomDXFForLibreCAD = 'Lagre som DXF for LibreCAD …';
  sDMSkrivUt = 'Skriv ut …';

const
  FontHoyde = 12;     { piksler ved zoom 1 }
  Marg = 40;
  AvstandX = 70;      { minste luft mellom bokser }
  AvstandY = 45;
  Stump = 24;         { strekens første rette stykke ut fra boksen }

function ForsteDelAv(const Liste: string): string;
begin
  if Pos(',', Liste) > 0 then
    Result := Copy(Liste, 1, Pos(',', Liste) - 1)
  else
    Result := Liste;
end;

{ ---------------------------------------------------------------- TDiagTabell }

constructor TDiagTabell.Create(const ANavn: string);
begin
  Navn := ANavn;
  Felter := TObjectList.Create(True);
  Synlig := True;
end;

function TDiagRel.Nokkel: string;
begin
  Result := Fra.Navn + '.' + ForsteDelAv(FraFelt) + '>' + Til.Navn;
end;

destructor TDiagTabell.Destroy;
begin
  Felter.Free;
  inherited Destroy;
end;

function TDiagTabell.Felt(I: Integer): TDiagFelt;
begin
  Result := TDiagFelt(Felter[I]);
end;

function TDiagTabell.FeltNr(const ANavn: string): Integer;
begin
  for Result := 0 to Felter.Count - 1 do
    if Felt(Result).Navn = ANavn then
      Exit;
  Result := -1;
end;

function TDiagTabell.PkAntall: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Felter.Count - 1 do
    if Felt(I).PK then
      Inc(Result);
end;

function TDiagTabell.ForstePk: TDiagFelt;
var
  I: Integer;
begin
  for I := 0 to Felter.Count - 1 do
    if Felt(I).PK then
      Exit(Felt(I));
  Result := nil;
end;

{ ------------------------------------------------------------------- TDiagram }

constructor TDiagram.Create;
begin
  Tabeller := TObjectList.Create(True);
  Relasjoner := TObjectList.Create(True);
  Fjernet := TStringList.Create;
  Godkjent := TStringList.Create;
  LagtTil := TStringList.Create;
  FLinje := 17;
  FHode := 23;
  FMerke := 24;
end;

destructor TDiagram.Destroy;
begin
  Relasjoner.Free;
  Tabeller.Free;
  Fjernet.Free;
  Godkjent.Free;
  LagtTil.Free;
  inherited Destroy;
end;

procedure TDiagram.Tom;
begin
  Relasjoner.Clear;
  Tabeller.Clear;
  Utsnitt := '';
end;

procedure TDiagram.LesValg(const Fil: string);
var
  Ini: TMemIniFile;
begin
  Fjernet.Clear;
  Godkjent.Clear;
  LagtTil.Clear;
  if (Fil = '') or not FileExists(Fil) then
    Exit;
  Ini := TMemIniFile.Create(Fil);
  try
    Ini.ReadSection('Fjernet', Fjernet);
    Ini.ReadSection('Godkjent', Godkjent);
    Ini.ReadSectionValues('Lagt til', LagtTil);
  finally
    Ini.Free;
  end;
end;

procedure TDiagram.MerkFK;
var
  I, J: Integer;
  R: TDiagRel;
begin
  for I := 0 to Tabeller.Count - 1 do
    for J := 0 to Tabell(I).Felter.Count - 1 do
      Tabell(I).Felt(J).FK := False;
  for I := 0 to Relasjoner.Count - 1 do
  begin
    R := Rel(I);
    if R.Art = raEnTilEn then
      Continue;
    J := R.Fra.FeltNr(ForsteDelAv(R.FraFelt));
    if J >= 0 then
      R.Fra.Felt(J).FK := True;
  end;
end;

function TDiagram.LeggTilRel(Fra: TDiagTabell; const FraFelt: string; Til: TDiagTabell): TDiagRel;
var
  I: Integer;
  P: TDiagFelt;
begin
  { Finnes den fra før (gjettet), godkjennes den i stedet. }
  for I := 0 to Relasjoner.Count - 1 do
    if (Rel(I).Fra = Fra) and (ForsteDelAv(Rel(I).FraFelt) = FraFelt) and (Rel(I).Til = Til) then
    begin
      Rel(I).Bekreftet := True;
      Exit(Rel(I));
    end;
  Result := TDiagRel.Create;
  Result.Fra := Fra;
  Result.Til := Til;
  Result.FraFelt := FraFelt;
  P := Til.ForstePk;
  if P = nil then
    P := Til.Felt(0);
  Result.TilFelt := P.Navn;
  if (Fra.PkAntall = 1) and (Fra.ForstePk.Navn = FraFelt) and (Til.PkAntall = 1) then
    Result.Art := raEnTilEn
  else
    Result.Art := raGjettet;
  Result.Bekreftet := True;
  Result.Manuell := True;
  Relasjoner.Add(Result);
end;

procedure TDiagram.BrukValg;
var
  I: Integer;
  R: TDiagRel;
  K, FraTab, FraFelt, TilTab: string;
  Fra, Til: TDiagTabell;
begin
  for I := Relasjoner.Count - 1 downto 0 do
  begin
    R := Rel(I);
    if R.Art = raEkte then
      Continue;
    K := R.Nokkel;
    if Fjernet.IndexOf(K) >= 0 then
      Relasjoner.Delete(I)
    else if Godkjent.IndexOf(K) >= 0 then
      R.Bekreftet := True;
  end;
  for I := 0 to LagtTil.Count - 1 do
  begin
    K := LagtTil.Names[I];
    if (Pos('.', K) = 0) or (Pos('>', K) = 0) then
      Continue;
    FraTab := Copy(K, 1, Pos('.', K) - 1);
    FraFelt := Copy(K, Pos('.', K) + 1, Pos('>', K) - Pos('.', K) - 1);
    TilTab := Copy(K, Pos('>', K) + 1, MaxInt);
    Fra := Finn(FraTab);
    Til := Finn(TilTab);
    if (Fra = nil) or (Til = nil) or (Fra.FeltNr(FraFelt) < 0) or (Til.Felter.Count = 0) then
      Continue;
    LeggTilRel(Fra, FraFelt, Til);
  end;
  MerkFK;
end;

function SammenlignNavn(A, B: Pointer): Integer;
begin
  Result := CompareText(TDiagTabell(A).Navn, TDiagTabell(B).Navn);
end;

procedure TDiagram.VisUtsnitt(const Navn: string);
const
  Gap = 150;      { luft mellom midten og kolonnene, plass til strekene }
  RadGap = 25;
var
  C: TDiagTabell;
  Naboer, Venstre, Hoyre: TList;
  I: Integer;
  HV, HH, MinX, MinY: Double;

  procedure Kolonne(L: TList; Retning: Integer);
  var
    J: Integer;
    Y, Hoyde, Bredde: Double;
    T: TDiagTabell;
  begin
    { Én kolonne på hver side: hver strek går rett inn uten å krysse andre bokser. }
    Hoyde := 0;
    Bredde := 0;
    for J := 0 to L.Count - 1 do
    begin
      Hoyde := Hoyde + TDiagTabell(L[J]).H + RadGap;
      Bredde := Max(Bredde, TDiagTabell(L[J]).B);
    end;
    Y := C.Y + C.H / 2 - (Hoyde - RadGap) / 2;
    for J := 0 to L.Count - 1 do
    begin
      T := TDiagTabell(L[J]);
      if Retning > 0 then
        T.X := C.X + C.B + Gap
      else
        T.X := C.X - Gap - T.B;
      T.Y := Y;
      Y := Y + T.H + RadGap;
    end;
  end;

begin
  C := Finn(Navn);
  if C = nil then
    Exit;
  { Helhetsbildet tas vare på første gang. }
  if Utsnitt = '' then
    for I := 0 to Tabeller.Count - 1 do
    begin
      Tabell(I).HelX := Tabell(I).X;
      Tabell(I).HelY := Tabell(I).Y;
    end;
  Utsnitt := Navn;
  Naboer := TList.Create;
  Venstre := TList.Create;
  Hoyre := TList.Create;
  try
    for I := 0 to Relasjoner.Count - 1 do
    begin
      if (Rel(I).Fra = C) and (Rel(I).Til <> C) and (Naboer.IndexOf(Rel(I).Til) < 0) then
        Naboer.Add(Rel(I).Til);
      if (Rel(I).Til = C) and (Rel(I).Fra <> C) and (Naboer.IndexOf(Rel(I).Fra) < 0) then
        Naboer.Add(Rel(I).Fra);
    end;
    { Alfabetisk, hver til den laveste siden, så blir kolonnene omtrent like høye. }
    Naboer.Sort(@SammenlignNavn);
    HV := 0;
    HH := 0;
    for I := 0 to Naboer.Count - 1 do
      if HV <= HH then
      begin
        Venstre.Add(Naboer[I]);
        HV := HV + TDiagTabell(Naboer[I]).H;
      end
      else
      begin
        Hoyre.Add(Naboer[I]);
        HH := HH + TDiagTabell(Naboer[I]).H;
      end;
    for I := 0 to Tabeller.Count - 1 do
      Tabell(I).Synlig := (Tabell(I) = C) or (Naboer.IndexOf(Tabell(I)) >= 0);
    C.X := 0;
    C.Y := 0;
    Kolonne(Venstre, -1);
    Kolonne(Hoyre, 1);
    MinX := 0;
    MinY := 0;
    for I := 0 to Tabeller.Count - 1 do
      if Tabell(I).Synlig then
      begin
        MinX := Min(MinX, Tabell(I).X);
        MinY := Min(MinY, Tabell(I).Y);
      end;
    for I := 0 to Tabeller.Count - 1 do
      if Tabell(I).Synlig then
      begin
        Tabell(I).X := Tabell(I).X - MinX + Marg;
        Tabell(I).Y := Tabell(I).Y - MinY + Marg + 20;
      end;
  finally
    Naboer.Free;
    Venstre.Free;
    Hoyre.Free;
  end;
end;

function TDiagram.Vises(R: TDiagRel): Boolean;
begin
  { I et utsnitt vises bare strekene til tabellen i midten. }
  Result := R.Fra.Synlig and R.Til.Synlig and
    ((Utsnitt = '') or (R.Fra.Navn = Utsnitt) or (R.Til.Navn = Utsnitt));
end;

procedure TDiagram.VisHele;
var
  I: Integer;
begin
  if Utsnitt <> '' then
    for I := 0 to Tabeller.Count - 1 do
    begin
      Tabell(I).X := Tabell(I).HelX;
      Tabell(I).Y := Tabell(I).HelY;
    end;
  for I := 0 to Tabeller.Count - 1 do
    Tabell(I).Synlig := True;
  Utsnitt := '';
end;

function TDiagram.Tabell(I: Integer): TDiagTabell;
begin
  Result := TDiagTabell(Tabeller[I]);
end;

function TDiagram.Rel(I: Integer): TDiagRel;
begin
  Result := TDiagRel(Relasjoner[I]);
end;

function TDiagram.Finn(const Navn: string): TDiagTabell;
var
  I: Integer;
begin
  for I := 0 to Tabeller.Count - 1 do
    if Tabell(I).Navn = Navn then
      Exit(Tabell(I));
  Result := nil;
end;

procedure TDiagram.LeggFelt(const Tab, Navn, Typ, Klasse: string);
var
  T: TDiagTabell;
  F: TDiagFelt;
begin
  T := Finn(Tab);
  if T = nil then
  begin
    T := TDiagTabell.Create(Tab);
    Tabeller.Add(T);
  end;
  F := TDiagFelt.Create;
  F.Navn := Navn;
  F.Typ := Typ;
  F.Klasse := Klasse;
  T.Felter.Add(F);
end;

procedure TDiagram.SettPK(const Tab, Felt: string);
var
  T: TDiagTabell;
  I: Integer;
begin
  T := Finn(Tab);
  if T = nil then
    Exit;
  I := T.FeltNr(Felt);
  if I >= 0 then
    T.Felt(I).PK := True;
end;

function ForsteDel(const Liste: string): string;
begin
  if Pos(',', Liste) > 0 then
    Result := Copy(Liste, 1, Pos(',', Liste) - 1)
  else
    Result := Liste;
end;

procedure TDiagram.LeggEkte(const Navn, FraTab, FraFelter, TilTab, TilFelter: string);
var
  R: TDiagRel;
  T: TDiagTabell;
  L: TStringList;
  I: Integer;
begin
  if (Finn(FraTab) = nil) or (Finn(TilTab) = nil) then
    Exit;
  R := TDiagRel.Create;
  R.Navn := Navn;
  R.Fra := Finn(FraTab);
  R.Til := Finn(TilTab);
  R.FraFelt := FraFelter;
  R.TilFelt := TilFelter;
  R.Art := raEkte;
  Relasjoner.Add(R);
  T := R.Fra;
  L := TStringList.Create;
  try
    L.CommaText := FraFelter;
    for I := 0 to L.Count - 1 do
      if T.FeltNr(L[I]) >= 0 then
        T.Felt(T.FeltNr(L[I])).FK := True;
  finally
    L.Free;
  end;
end;

function Rot(const S: string): string;
const
  Haler: array[0..3] of string = ('NUMMER', 'ID', 'NR', 'NO');
var
  I: Integer;
begin
  for I := 0 to High(Haler) do
    if (Length(S) > Length(Haler[I]) + 1) and
       (Copy(S, Length(S) - Length(Haler[I]) + 1, MaxInt) = Haler[I]) then
      Exit(Copy(S, 1, Length(S) - Length(Haler[I])));
  Result := S;
end;

function Likhet(const Tab, Felt: string): Integer;
var
  R: string;
begin
  { Hvor godt tabellnavnet passer til nøkkelfeltet: KUNDEID → KUNDE,
    VAREID → VARER, ORDREID → KUNDEORDRE. }
  R := Rot(Felt);
  if Tab = R then
    Result := 3
  else if (Copy(Tab, 1, Length(R)) = R) and (Length(Tab) - Length(R) <= 3) then
    Result := 2
  else if (Length(Tab) > Length(R)) and (Copy(Tab, Length(Tab) - Length(R) + 1, MaxInt) = R) then
    Result := 1
  else
    Result := 0;
end;

function Passer(const Felt, Nokkel: string): Boolean;
begin
  { VAREID = VAREID, VARE → VAREID, POSTNR → POSTNUMMER (begge med hale). }
  Result := (Felt = Nokkel) or (Felt + 'ID' = Nokkel) or (Felt + 'NR' = Nokkel) or
    (Felt + 'NO' = Nokkel) or
    ((Rot(Felt) <> Felt) and (Rot(Nokkel) <> Nokkel) and (Rot(Felt) = Rot(Nokkel)));
end;

procedure TDiagram.Gjett;
var
  Eiere: TStringList;   { nøkkelfelt = eiertabell }
  I, J, K: Integer;
  T, E, Best: TDiagTabell;
  F, P: TDiagFelt;
  Nokkel: string;
  R: TDiagRel;
  HarEkte: Boolean;
begin
  { Hver nøkkel (en primærnøkkel med ett felt) får én eier: tabellen der navnet
    passer best. Andre tabeller med samme primærnøkkel blir 1:1-utvidelser. }
  Eiere := TStringList.Create;
  try
    for I := 0 to Tabeller.Count - 1 do
    begin
      T := Tabell(I);
      if T.PkAntall <> 1 then
        Continue;
      Nokkel := T.ForstePk.Navn;
      J := Eiere.IndexOfName(Nokkel);
      if J < 0 then
        Eiere.AddObject(Nokkel + '=' + T.Navn, T)
      else
      begin
        Best := TDiagTabell(Eiere.Objects[J]);
        if (Likhet(T.Navn, Nokkel) > Likhet(Best.Navn, Nokkel)) or
           ((Likhet(T.Navn, Nokkel) = Likhet(Best.Navn, Nokkel)) and
            ((Length(T.Navn) < Length(Best.Navn)) or
             ((Length(T.Navn) = Length(Best.Navn)) and (T.Navn < Best.Navn)))) then
        begin
          Eiere[J] := Nokkel + '=' + T.Navn;
          Eiere.Objects[J] := T;
        end;
      end;
    end;

    for I := 0 to Tabeller.Count - 1 do
    begin
      T := Tabell(I);
      for J := 0 to T.Felter.Count - 1 do
      begin
        F := T.Felt(J);
        { Finnes det en ekte fremmednøkkel på feltet, gjettes det ikke. }
        HarEkte := False;
        for K := 0 to Relasjoner.Count - 1 do
          if (Rel(K).Art = raEkte) and (Rel(K).Fra = T) and
             (Pos(',' + F.Navn + ',', ',' + Rel(K).FraFelt + ',') > 0) then
            HarEkte := True;
        if HarEkte then
          Continue;
        for K := 0 to Eiere.Count - 1 do
        begin
          E := TDiagTabell(Eiere.Objects[K]);
          if E = T then
            Continue;
          P := E.ForstePk;
          if not Passer(F.Navn, P.Navn) or (F.Klasse <> P.Klasse) then
            Continue;
          R := TDiagRel.Create;
          R.Fra := T;
          R.Til := E;
          R.FraFelt := F.Navn;
          R.TilFelt := P.Navn;
          if (T.PkAntall = 1) and F.PK then
            R.Art := raEnTilEn
          else
          begin
            R.Art := raGjettet;
            F.FK := True;
          end;
          Relasjoner.Add(R);
        end;
      end;
    end;
  finally
    Eiere.Free;
  end;
end;

function TDiagram.Antall(Art: TRelArt): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Relasjoner.Count - 1 do
    if Rel(I).Art = Art then
      Inc(Result);
end;

procedure TDiagram.Mal(C: TCanvas);
var
  I, J, N: Integer;
  T: TDiagTabell;
  W: Double;
begin
  C.Font.Name := 'Sans';
  C.Font.Height := -FontHoyde;
  C.Font.Style := [];
  FLinje := C.TextHeight('ÅgjK') + 3;
  FHode := FLinje + 6;
  FMerke := C.TextWidth('PK') + 10;
  for I := 0 to Tabeller.Count - 1 do
  begin
    T := Tabell(I);
    { Primærnøkkelen først, ellers rekkefølgen fra databasen. }
    N := 0;
    for J := 0 to T.Felter.Count - 1 do
      if T.Felt(J).PK then
      begin
        T.Felter.Move(J, N);
        Inc(N);
      end;
    C.Font.Style := [fsBold];
    W := C.TextWidth(T.Navn) + 20;
    C.Font.Style := [];
    for J := 0 to T.Felter.Count - 1 do
      W := Max(W, FMerke + C.TextWidth(T.Felt(J).Navn) + 18 + C.TextWidth(T.Felt(J).Typ) + 10);
    T.B := Max(W, 110);
    T.H := FHode + Max(T.Felter.Count, 1) * FLinje + 6;
  end;
end;

function TDiagram.RadY(T: TDiagTabell; const Felt: string): Double;
var
  N: Integer;
begin
  N := T.FeltNr(ForsteDel(Felt));
  if N < 0 then
    Result := T.Y + FHode / 2
  else
    Result := T.Y + FHode + 3 + N * FLinje + FLinje / 2;
end;

{ Kraftbasert plassering av én sammenhengende gruppe: koblede bokser trekker i
  hverandre, alle bokser skyver hverandre unna. Deretter fjernes overlapp. }
procedure TDiagram.Kraft(L: TList);
var
  N, I, J, K, It, Gr: Integer;
  CX, CY, DX, DY, R: array of Double;
  Vekt: array of array of Double;
  Orden: array of Integer;
  Brukt: array of Boolean;
  Ti, Tj: TDiagTabell;
  VX, VY, D, KK, F, Temp, Len, OX, OY, Snitt: Double;
  Flyttet: Boolean;
  Fremst, Bakerst: Integer;
begin
  N := L.Count;
  if N = 0 then
    Exit;
  if N = 1 then
  begin
    TDiagTabell(L[0]).X := 0;
    TDiagTabell(L[0]).Y := 0;
    Exit;
  end;
  SetLength(CX, N); SetLength(CY, N); SetLength(DX, N); SetLength(DY, N); SetLength(R, N);
  SetLength(Vekt, N, N);
  for I := 0 to N - 1 do
    for J := 0 to N - 1 do
      Vekt[I][J] := 0;
  for K := 0 to Relasjoner.Count - 1 do
  begin
    I := L.IndexOf(Rel(K).Fra);
    J := L.IndexOf(Rel(K).Til);
    if (I < 0) or (J < 0) or (I = J) then
      Continue;
    if Rel(K).Art = raEnTilEn then
      F := 3
    else
      F := 1;
    Vekt[I][J] := Vekt[I][J] + F;
    Vekt[J][I] := Vekt[I][J];
  end;
  Snitt := 0;
  for I := 0 to N - 1 do
  begin
    Ti := TDiagTabell(L[I]);
    R[I] := 0.25 * (Ti.B + Ti.H);
    Snitt := Snitt + R[I];
  end;
  Snitt := Snitt / N;

  { Start: bredde først fra tabellen med flest koblinger, lagt ut i en spiral. }
  SetLength(Orden, N);
  SetLength(Brukt, N);
  Gr := 0;
  F := -1;
  for I := 0 to N - 1 do
  begin
    Brukt[I] := False;
    D := 0;
    for J := 0 to N - 1 do
      D := D + Vekt[I][J];
    if D > F then
    begin
      F := D;
      Gr := I;
    end;
  end;
  Fremst := 0;
  Bakerst := 1;
  Orden[0] := Gr;
  Brukt[Gr] := True;
  while Fremst < Bakerst do
  begin
    I := Orden[Fremst];
    Inc(Fremst);
    for J := 0 to N - 1 do
      if (Vekt[I][J] > 0) and not Brukt[J] then
      begin
        Brukt[J] := True;
        Orden[Bakerst] := J;
        Inc(Bakerst);
      end;
  end;
  for I := 0 to N - 1 do
    if not Brukt[I] then
    begin
      Orden[Bakerst] := I;
      Inc(Bakerst);
    end;
  for K := 0 to N - 1 do
  begin
    I := Orden[K];
    CX[I] := Cos(K * 2.39996) * Snitt * 1.5 * Sqrt(K);
    CY[I] := Sin(K * 2.39996) * Snitt * 1.5 * Sqrt(K);
  end;

  for It := 0 to 499 do
  begin
    Temp := Snitt * (1 - It / 500) + 1;
    for I := 0 to N - 1 do
    begin
      DX[I] := 0;
      DY[I] := 0;
    end;
    for I := 0 to N - 2 do
      for J := I + 1 to N - 1 do
      begin
        VX := CX[I] - CX[J];
        VY := CY[I] - CY[J];
        D := Max(Sqrt(VX * VX + VY * VY), 1);
        KK := R[I] + R[J] + 30;
        { Skyver bare bokser som er nær hverandre; langt unna gir det bare luft. }
        if D < 2.5 * KK then
          F := KK * KK / D
        else
          F := 0;
        if Vekt[I][J] > 0 then
          F := F - D * D / KK * Vekt[I][J];
        DX[I] := DX[I] + VX / D * F;
        DY[I] := DY[I] + VY / D * F;
        DX[J] := DX[J] - VX / D * F;
        DY[J] := DY[J] - VY / D * F;
      end;
    { Bokser som ligger oppå en strek de ikke hører til, skyves til siden. }
    if It > 100 then
      for I := 0 to N - 2 do
        for J := I + 1 to N - 1 do
          if Vekt[I][J] > 0 then
            for K := 0 to N - 1 do
            begin
              if (K = I) or (K = J) then
                Continue;
              VX := CX[J] - CX[I];
              VY := CY[J] - CY[I];
              Len := VX * VX + VY * VY;
              if Len < 1 then
                Continue;
              F := ((CX[K] - CX[I]) * VX + (CY[K] - CY[I]) * VY) / Len;
              if (F <= 0.05) or (F >= 0.95) then
                Continue;
              OX := CX[K] - (CX[I] + F * VX);
              OY := CY[K] - (CY[I] + F * VY);
              D := Max(Sqrt(OX * OX + OY * OY), 1);
              KK := R[K] * 0.8 + 25;
              if D < KK then
              begin
                DX[K] := DX[K] + OX / D * (KK - D) * 3;
                DY[K] := DY[K] + OY / D * (KK - D) * 3;
              end;
            end;
    for I := 0 to N - 1 do
    begin
      { Litt tyngdekraft mot midten holder løse deler samlet. }
      DX[I] := DX[I] - CX[I] * 0.05;
      DY[I] := DY[I] - CY[I] * 0.05;
      Len := Sqrt(DX[I] * DX[I] + DY[I] * DY[I]);
      if Len > 0 then
      begin
        CX[I] := CX[I] + DX[I] / Len * Min(Len, Temp);
        CY[I] := CY[I] + DY[I] / Len * Min(Len, Temp);
      end;
    end;
  end;

  { Fjern overlapp: skyv bokser fra hverandre langs korteste akse. }
  for It := 0 to 999 do
  begin
    Flyttet := False;
    for I := 0 to N - 2 do
      for J := I + 1 to N - 1 do
      begin
        Ti := TDiagTabell(L[I]);
        Tj := TDiagTabell(L[J]);
        OX := (Ti.B + Tj.B) / 2 + AvstandX - Abs(CX[I] - CX[J]);
        OY := (Ti.H + Tj.H) / 2 + AvstandY - Abs(CY[I] - CY[J]);
        if (OX > 0) and (OY > 0) then
        begin
          Flyttet := True;
          if OX / (Ti.B + Tj.B) < OY / (Ti.H + Tj.H) then
          begin
            if CX[I] < CX[J] then F := -OX / 2 - 0.5 else F := OX / 2 + 0.5;
            CX[I] := CX[I] + F;
            CX[J] := CX[J] - F;
          end
          else
          begin
            if CY[I] < CY[J] then F := -OY / 2 - 0.5 else F := OY / 2 + 0.5;
            CY[I] := CY[I] + F;
            CY[J] := CY[J] - F;
          end;
        end;
      end;
    if not Flyttet then
      Break;
  end;
  for I := 0 to N - 1 do
  begin
    Ti := TDiagTabell(L[I]);
    Ti.X := CX[I] - Ti.B / 2;
    Ti.Y := CY[I] - Ti.H / 2;
  end;
end;

function SammenlignGrupper(A, B: Pointer): Integer;
begin
  { Største gruppe først. }
  Result := TList(B).Count - TList(A).Count;
end;

procedure TDiagram.Plasser;
var
  Grupper: TObjectList;
  G: TList;
  I, J, K, Ant: Integer;
  T: TDiagTabell;
  Endret: Boolean;
  MinX, MinY, MaxX, MaxY, Bredde, Areal, PX, PY, Rad: Double;
begin
  if Tabeller.Count = 0 then
    Exit;
  { Sammenhengende grupper. }
  for I := 0 to Tabeller.Count - 1 do
    Tabell(I).Komp := I;
  repeat
    Endret := False;
    for K := 0 to Relasjoner.Count - 1 do
      if Rel(K).Fra.Komp <> Rel(K).Til.Komp then
      begin
        J := Min(Rel(K).Fra.Komp, Rel(K).Til.Komp);
        Rel(K).Fra.Komp := J;
        Rel(K).Til.Komp := J;
        Endret := True;
      end;
  until not Endret;
  Grupper := TObjectList.Create(True);
  try
    for I := 0 to Tabeller.Count - 1 do
    begin
      G := nil;
      for J := 0 to Grupper.Count - 1 do
        if TDiagTabell(TList(Grupper[J])[0]).Komp = Tabell(I).Komp then
          G := TList(Grupper[J]);
      if G = nil then
      begin
        G := TList.Create;
        Grupper.Add(G);
      end;
      G.Add(Tabell(I));
    end;
    Grupper.Sort(@SammenlignGrupper);

    Areal := 0;
    Bredde := 0;
    for J := 0 to Grupper.Count - 1 do
    begin
      G := TList(Grupper[J]);
      Kraft(G);
      MinX := MaxDouble; MinY := MaxDouble; MaxX := -MaxDouble; MaxY := -MaxDouble;
      for I := 0 to G.Count - 1 do
      begin
        T := TDiagTabell(G[I]);
        MinX := Min(MinX, T.X); MinY := Min(MinY, T.Y);
        MaxX := Max(MaxX, T.X + T.B); MaxY := Max(MaxY, T.Y + T.H);
      end;
      for I := 0 to G.Count - 1 do
      begin
        T := TDiagTabell(G[I]);
        T.X := T.X - MinX;
        T.Y := T.Y - MinY;
      end;
      Areal := Areal + (MaxX - MinX + AvstandX) * (MaxY - MinY + AvstandY);
      Bredde := Max(Bredde, MaxX - MinX);
    end;

    { Gruppene legges i rader, de største først. }
    Bredde := Max(Bredde, Sqrt(Areal) * 1.6);
    PX := Marg;
    PY := Marg;
    Rad := 0;
    for J := 0 to Grupper.Count - 1 do
    begin
      G := TList(Grupper[J]);
      MaxX := 0;
      MaxY := 0;
      for I := 0 to G.Count - 1 do
      begin
        T := TDiagTabell(G[I]);
        MaxX := Max(MaxX, T.X + T.B);
        MaxY := Max(MaxY, T.Y + T.H);
      end;
      if (PX > Marg) and (PX + MaxX > Marg + Bredde) then
      begin
        PX := Marg;
        PY := PY + Rad + AvstandY * 2;
        Rad := 0;
      end;
      for I := 0 to G.Count - 1 do
      begin
        T := TDiagTabell(G[I]);
        T.X := T.X + PX;
        T.Y := T.Y + PY;
      end;
      Ant := G.Count;
      if Ant > 1 then
        PX := PX + MaxX + AvstandX * 2
      else
        PX := PX + MaxX + AvstandX;
      Rad := Max(Rad, MaxY);
    end;
  finally
    Grupper.Free;
  end;
end;

{ Plasseringen lagres som TABELL=X,Y under [Plassering]. Andre seksjoner i
  filen blir stående. }
procedure TDiagram.SkrivFil(const Fil: string);
var
  Ini: TMemIniFile;
  I: Integer;
begin
  ForceDirectories(ExtractFilePath(Fil));
  Ini := TMemIniFile.Create(Fil);
  try
    Ini.EraseSection('Plassering');
    { I et utsnitt er plasseringen midlertidig; helhetsbildet lagres. }
    for I := 0 to Tabeller.Count - 1 do
      if Utsnitt <> '' then
        Ini.WriteString('Plassering', Tabell(I).Navn,
          IntToStr(Round(Tabell(I).HelX)) + ',' + IntToStr(Round(Tabell(I).HelY)))
      else
        Ini.WriteString('Plassering', Tabell(I).Navn,
          IntToStr(Round(Tabell(I).X)) + ',' + IntToStr(Round(Tabell(I).Y)));
    Ini.EraseSection('Fjernet');
    for I := 0 to Fjernet.Count - 1 do
      Ini.WriteString('Fjernet', Fjernet[I], '1');
    Ini.EraseSection('Godkjent');
    for I := 0 to Godkjent.Count - 1 do
      Ini.WriteString('Godkjent', Godkjent[I], '1');
    Ini.EraseSection('Lagt til');
    for I := 0 to LagtTil.Count - 1 do
      Ini.WriteString('Lagt til', LagtTil.Names[I], LagtTil.ValueFromIndex[I]);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

function TDiagram.BrukFil(const Fil: string; out Nye: Integer): Boolean;
var
  Ini: TMemIniFile;
  I, Ant: Integer;
  T: TDiagTabell;
  V: string;
  Bunn, Hoyre, PX, PY, Rad: Double;
begin
  { Lagret plassering brukes. Tabeller som er kommet til siden, legges i rader
    under de andre. Uten lagret plassering: False, og alt plasseres automatisk. }
  Result := False;
  Nye := 0;
  if (Fil = '') or not FileExists(Fil) then
    Exit;
  Ini := TMemIniFile.Create(Fil);
  try
    Ant := 0;
    for I := 0 to Tabeller.Count - 1 do
    begin
      T := Tabell(I);
      V := Ini.ReadString('Plassering', T.Navn, '');
      T.Plassert := (Pos(',', V) > 0) and
        (StrToIntDef(Copy(V, 1, Pos(',', V) - 1), -1) >= 0) and
        (StrToIntDef(Copy(V, Pos(',', V) + 1, MaxInt), -1) >= 0);
      if T.Plassert then
      begin
        T.X := StrToInt(Copy(V, 1, Pos(',', V) - 1));
        T.Y := StrToInt(Copy(V, Pos(',', V) + 1, MaxInt));
        Inc(Ant);
      end;
    end;
  finally
    Ini.Free;
  end;
  if Ant = 0 then
    Exit;
  Result := True;
  Bunn := 0;
  Hoyre := 1200;
  for I := 0 to Tabeller.Count - 1 do
    if Tabell(I).Plassert then
    begin
      Bunn := Max(Bunn, Tabell(I).Y + Tabell(I).H);
      Hoyre := Max(Hoyre, Tabell(I).X + Tabell(I).B);
    end;
  PX := Marg;
  PY := Bunn + AvstandY * 2;
  Rad := 0;
  for I := 0 to Tabeller.Count - 1 do
  begin
    T := Tabell(I);
    if T.Plassert then
      Continue;
    Inc(Nye);
    if (PX > Marg) and (PX + T.B > Hoyre) then
    begin
      PX := Marg;
      PY := PY + Rad + AvstandY;
      Rad := 0;
    end;
    T.X := PX;
    T.Y := PY;
    PX := PX + T.B + AvstandX;
    Rad := Max(Rad, T.H);
  end;
end;

procedure TDiagram.Grenser(out B, H: Double);
var
  I: Integer;
begin
  B := 0;
  H := 0;
  for I := 0 to Tabeller.Count - 1 do
    if Tabell(I).Synlig then
    begin
      B := Max(B, Tabell(I).X + Tabell(I).B);
      H := Max(H, Tabell(I).Y + Tabell(I).H);
    end;
  B := B + Marg + Stump * 2;
  H := H + Marg;
end;

{ ------------------------------------------------------------ TDiagramVisning }

constructor TDiagramVisning.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Diagram := TDiagram.Create;
  FMaal := TBitmap.Create;
  FMaal.SetSize(10, 10);
  FZoom := 1;
  Color := clWhite;
  HorzScrollBar.Tracking := True;
  VertScrollBar.Tracking := True;
  FBoks := TPaintBox.Create(Self);
  FBoks.Parent := Self;
  FBoks.SetBounds(0, 0, 100, 100);
  FBoks.OnPaint := @Tegn;
  FBoks.OnMouseDown := @MusNed;
  FBoks.OnMouseMove := @MusFlytt;
  FBoks.OnMouseUp := @MusOpp;
  OnMouseWheel := @Hjul;
  FBoks.OnMouseWheel := @Hjul;
  { Menyen bygges ved hvert høyreklikk, etter hva som ble truffet. }
  FMeny := TPopupMenu.Create(Self);
end;

destructor TDiagramVisning.Destroy;
begin
  Diagram.Free;
  FMaal.Free;
  inherited Destroy;
end;

function TDiagramVisning.S(V: Double): Integer;
begin
  Result := Round(V * FZoom);
end;

procedure TDiagramVisning.SettFont(C: TCanvas; Fet: Boolean);
begin
  C.Font.Name := 'Sans';
  C.Font.Height := -Max(1, Round(FontHoyde * FZoom));
  if Fet then
    C.Font.Style := [fsBold]
  else
    C.Font.Style := [];
  C.Font.Color := clBlack;
end;

procedure TDiagramVisning.Oppdater(const Fil: string = '');
var
  Nye: Integer;
begin
  Diagram.LesValg(Fil);
  Diagram.BrukValg;
  Diagram.Mal(FMaal.Canvas);
  if not Diagram.BrukFil(Fil, Nye) then
    Diagram.Plasser;
  Tilpass;
end;

procedure TDiagramVisning.Tilpass;
var
  B, H: Double;
begin
  Diagram.Grenser(B, H);
  FBoks.SetBounds(0, 0, Max(S(B), 50), Max(S(H), 50));
  FBoks.Invalidate;
end;

procedure TDiagramVisning.SettZoom(Z: Double);
begin
  FZoom := EnsureRange(Z, 0.2, 3);
  Tilpass;
end;

procedure TDiagramVisning.Hjul(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  if ssCtrl in Shift then
  begin
    if WheelDelta > 0 then
      ZoomRundt(FZoom * 1.15, TControl(Sender).ClientToScreen(MousePos))
    else
      ZoomRundt(FZoom / 1.15, TControl(Sender).ClientToScreen(MousePos));
    Handled := True;
  end
  else if ssShift in Shift then
  begin
    HorzScrollBar.Position := HorzScrollBar.Position - WheelDelta;
    Handled := True;
  end;
end;

procedure TDiagramVisning.ZoomRundt(Z: Double; Skjerm: TPoint);
var
  P: TPoint;
  MX, MY: Double;
begin
  { Punktet under musen blir stående stille. }
  P := ScreenToClient(Skjerm);
  MX := (HorzScrollBar.Position + P.X) / FZoom;
  MY := (VertScrollBar.Position + P.Y) / FZoom;
  SettZoom(Z);
  HorzScrollBar.Position := Round(MX * FZoom) - P.X;
  VertScrollBar.Position := Round(MY * FZoom) - P.Y;
  Melde(Format(sDGZoom, [IntToStr(Round(FZoom * 100))]));
end;

procedure TDiagramVisning.TilpassVindu;
var
  B, H: Double;
begin
  Diagram.Grenser(B, H);
  if (B <= 0) or (H <= 0) then
    Exit;
  SettZoom(Min(Min((ClientWidth - 4) / B, (ClientHeight - 4) / H), 1));
  HorzScrollBar.Position := 0;
  VertScrollBar.Position := 0;
  Melde(Format(sDGZoom, [IntToStr(Round(FZoom * 100))]));
end;

procedure TDiagramVisning.TilpassClick(Sender: TObject);
begin
  TilpassVindu;
end;

procedure TDiagramVisning.HundreClick(Sender: TObject);
begin
  ZoomRundt(1, ClientToScreen(Point(ClientWidth div 2, ClientHeight div 2)));
end;

procedure TDiagramVisning.PlasserClick(Sender: TObject);
begin
  Diagram.Plasser;
  Tilpass;
  Endret;
  Melde(sDGBokseneErPlassertAutomatiskPaNytt);
end;

procedure TDiagramVisning.Endret;
begin
  if Assigned(OnEndret) then
    OnEndret(Self);
end;

procedure TDiagramVisning.VisUtsnitt(const Navn: string);
var
  I, N: Integer;
begin
  if Diagram.Finn(Navn) = nil then
    Exit;
  Diagram.VisUtsnitt(Navn);
  FValgt := Diagram.Finn(Navn);
  TilpassVindu;
  N := 0;
  for I := 0 to Diagram.Tabeller.Count - 1 do
    if Diagram.Tabell(I).Synlig then
      Inc(N);
  Melde(Format(sDGUtsnittOgNaboerFlytterDuBokser, [Navn, IntToStr(N - 1)]));
end;

procedure TDiagramVisning.VisHele;
begin
  Diagram.VisHele;
  TilpassVindu;
  Melde(sDGHeleDatabasen);
end;

procedure TDiagramVisning.UtsnittClick(Sender: TObject);
begin
  if FMenyTab <> nil then
    VisUtsnitt(FMenyTab.Navn);
end;

procedure TDiagramVisning.HeleClick(Sender: TObject);
begin
  VisHele;
end;

procedure TDiagramVisning.KobleClick(Sender: TObject);
begin
  if FMenyTab = nil then
    Exit;
  FKobleTab := FMenyTab;
  FKobleFelt := FMenyFelt;
  FBoks.Cursor := crCross;
  Melde(Format(sDGKlikkPaTabellenSomPekerPa, [FKobleTab.Navn, FKobleFelt]));
end;

procedure TDiagramVisning.GodkjennClick(Sender: TObject);
begin
  SjekkPekere;
  if FMenyRel = nil then
    Exit;
  FMenyRel.Bekreftet := True;
  if Diagram.Godkjent.IndexOf(FMenyRel.Nokkel) < 0 then
    Diagram.Godkjent.Add(FMenyRel.Nokkel);
  Melde(Format(sDGGodkjentDenTegnesNaMedHel, [FMenyRel.Fra.Navn, FMenyRel.FraFelt, FMenyRel.Til.Navn]));
  FBoks.Invalidate;
  Endret;
end;

procedure TDiagramVisning.FjernClick(Sender: TObject);
var
  K: string;
  I: Integer;
begin
  SjekkPekere;
  if (FMenyRel = nil) or (FMenyRel.Art = raEkte) then
    Exit;
  K := FMenyRel.Nokkel;
  I := Diagram.LagtTil.IndexOfName(K);
  if I >= 0 then
    Diagram.LagtTil.Delete(I);
  I := Diagram.Godkjent.IndexOf(K);
  if I >= 0 then
    Diagram.Godkjent.Delete(I);
  if (not FMenyRel.Manuell) and (Diagram.Fjernet.IndexOf(K) < 0) then
    Diagram.Fjernet.Add(K);
  Melde(Format(sDGFjernet, [FMenyRel.Fra.Navn, FMenyRel.FraFelt, FMenyRel.Til.Navn]));
  Diagram.Relasjoner.Remove(FMenyRel);
  FMenyRel := nil;
  Diagram.MerkFK;
  FBoks.Invalidate;
  Endret;
end;

procedure TDiagramVisning.SqlClick(Sender: TObject);
begin
  SjekkPekere;
  if (FMenyRel <> nil) and Assigned(OnFkSql) then
    OnFkSql(FMenyRel.Fra.Navn, ForsteDelAv(FMenyRel.FraFelt), FMenyRel.Til.Navn,
      ForsteDelAv(FMenyRel.TilFelt));
end;

procedure TDiagramVisning.GjenopprettClick(Sender: TObject);
begin
  Diagram.Fjernet.Clear;
  Endret;
  if Assigned(OnLesInn) then
    OnLesInn(Self);
  Melde(sDGDeFjernedeRelasjoneneErTilbake);
end;

procedure TDiagramVisning.ByggMeny(X, Y: Integer);

  procedure Punkt(const Tekst: string; Hendelse: TNotifyEvent);
  begin
    FMeny.Items.Add(NewItem(Tekst, 0, False, Assigned(Hendelse), Hendelse, 0, ''));
  end;

  function ArtTekst(A: TRelArt): string;
  begin
    case A of
      raEkte: Result := sDMArtFremmed;
      raGjettet: Result := sDMArtGjettet;
    else
      Result := sDMArtEnTilEn;
    end;
  end;

var
  N: Integer;
  MY: Double;
begin
  SjekkPekere;
  FMeny.Items.Clear;
  FMenyTab := Treff(X, Y);
  FMenyFelt := '';
  FMenyRel := nil;
  if FMenyTab <> nil then
  begin
    MY := Y / FZoom;
    N := Trunc((MY - FMenyTab.Y - Diagram.Hode - 3) / Diagram.Linje);
    if (MY > FMenyTab.Y + Diagram.Hode) and (N >= 0) and (N < FMenyTab.Felter.Count) then
      FMenyFelt := FMenyTab.Felt(N).Navn;
    if FMenyFelt <> '' then
      Punkt(FMenyTab.Navn + '.' + FMenyFelt, nil)
    else
      Punkt(FMenyTab.Navn, nil);
    if Diagram.Utsnitt <> FMenyTab.Navn then
      Punkt(Format(sDMVisBare, [FMenyTab.Navn]), @UtsnittClick);
    if FMenyFelt <> '' then
      Punkt(Format(sDMLeggTilRelasjon, [FMenyFelt]), @KobleClick);
    FMeny.Items.Add(NewLine);
  end
  else
  begin
    FMenyRel := TreffRel(X, Y);
    if FMenyRel <> nil then
    begin
      if FMenyRel.Bekreftet then
        Punkt(FMenyRel.Fra.Navn + '.' + FMenyRel.FraFelt + ' → ' + FMenyRel.Til.Navn + '.' +
          FMenyRel.TilFelt + '  (' + sDMGodkjent + ')', nil)
      else
        Punkt(FMenyRel.Fra.Navn + '.' + FMenyRel.FraFelt + ' → ' + FMenyRel.Til.Navn + '.' +
          FMenyRel.TilFelt + '  (' + ArtTekst(FMenyRel.Art) + ')', nil);
      if FMenyRel.Art = raEkte then
        Punkt(Format(sDMEkteFremmednokkel, [FMenyRel.Navn]), nil)
      else
      begin
        if not FMenyRel.Bekreftet then
          Punkt(sDMGodkjennRelasjonen, @GodkjennClick);
        Punkt(sDMFjernRelasjonen, @FjernClick);
        Punkt(sDMSQLForFremmednokkel, @SqlClick);
      end;
      FMeny.Items.Add(NewLine);
    end;
  end;
  if Diagram.Utsnitt <> '' then
    Punkt(sDMVisHeleDatabasen, @HeleClick);
  Punkt(sDMTilpassTilVinduet, @TilpassClick);
  Punkt(sDMZoom100, @HundreClick);
  if Diagram.Utsnitt = '' then
  begin
    FMeny.Items.Add(NewLine);
    Punkt(sDMPlasserAutomatiskPaNytt, @PlasserClick);
  end;
  if Diagram.Fjernet.Count > 0 then
    Punkt(Format(sDMGjenopprettFjernede, [Diagram.Fjernet.Count]), @GjenopprettClick);
  if Diagram.Tabeller.Count > 0 then
  begin
    FMeny.Items.Add(NewLine);
    FMeny.Items.Add(NewItem(sDMLagreSomBildePNG, 0, False, True, @EksportClick, 0, ''));
    FMeny.Items[FMeny.Items.Count - 1].Tag := 1;
    FMeny.Items.Add(NewItem(sDMLagreSomSVG, 0, False, True, @EksportClick, 0, ''));
    FMeny.Items[FMeny.Items.Count - 1].Tag := 2;
    FMeny.Items.Add(NewItem(sDMLagreSomDXFForLibreCAD, 0, False, True, @EksportClick, 0, ''));
    FMeny.Items[FMeny.Items.Count - 1].Tag := 3;
    Punkt(sDMSkrivUt, @SkrivUtClick);
  end;
end;

function TDiagramVisning.TreffRel(X, Y: Integer): TDiagRel;
var
  I: Integer;
  MX, MY, Tol, X1, Y1, X2, Y2, XM, O1, O2: Double;
  R: TDiagRel;

  function PaaH(AX, BX, AY: Double): Boolean;
  begin
    Result := (MX >= Min(AX, BX) - Tol) and (MX <= Max(AX, BX) + Tol) and (Abs(MY - AY) <= Tol);
  end;

  function PaaV(AX, AY, BY: Double): Boolean;
  begin
    Result := (MY >= Min(AY, BY) - Tol) and (MY <= Max(AY, BY) + Tol) and (Abs(MX - AX) <= Tol);
  end;

begin
  MX := X / FZoom;
  MY := Y / FZoom;
  Tol := 5 / FZoom;
  for I := Diagram.Relasjoner.Count - 1 downto 0 do
  begin
    R := Diagram.Rel(I);
    if not Diagram.Vises(R) then
      Continue;
    Rute(R, X1, Y1, X2, Y2, XM, O1, O2);
    if PaaH(X1, XM, Y1) or PaaV(XM, Y1, Y2) or PaaH(XM, X2, Y2) then
      Exit(R);
  end;
  Result := nil;
end;

procedure TDiagramVisning.Melde(const Tekst: string);
begin
  if Assigned(OnMelding) then
    OnMelding(Tekst);
end;

procedure TDiagramVisning.SjekkPekere;
begin
  { Diagrammet kan være lest på nytt; gamle pekere er da ugyldige. }
  if Diagram.Tabeller.IndexOf(FValgt) < 0 then
    FValgt := nil;
  if Diagram.Tabeller.IndexOf(FDra) < 0 then
    FDra := nil;
  if Diagram.Tabeller.IndexOf(FKobleTab) < 0 then
    FKobleTab := nil;
  if Diagram.Tabeller.IndexOf(FMenyTab) < 0 then
    FMenyTab := nil;
  if Diagram.Relasjoner.IndexOf(FMenyRel) < 0 then
    FMenyRel := nil;
end;

function TDiagramVisning.Treff(X, Y: Integer): TDiagTabell;
var
  I: Integer;
  MX, MY: Double;
  T: TDiagTabell;
begin
  MX := X / FZoom;
  MY := Y / FZoom;
  { Bakerst i listen tegnes øverst, så den sjekkes først. }
  for I := Diagram.Tabeller.Count - 1 downto 0 do
  begin
    T := Diagram.Tabell(I);
    if T.Synlig and (MX >= T.X) and (MX <= T.X + T.B) and (MY >= T.Y) and (MY <= T.Y + T.H) then
      Exit(T);
  end;
  Result := nil;
end;

procedure TDiagramVisning.MusNed(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  T: TDiagTabell;
begin
  if Button <> mbLeft then
    Exit;
  SjekkPekere;
  FFlyttet := False;
  FDraFra := FBoks.ClientToScreen(Point(X, Y));
  T := Treff(X, Y);
  if T <> nil then
  begin
    FDra := T;
    FDraStart := Point(Round(T.X), Round(T.Y));
    { Boksen som tas, legges øverst. }
    Diagram.Tabeller.Extract(T);
    Diagram.Tabeller.Add(T);
  end
  else
  begin
    FPanorer := True;
    FPanStart := Point(HorzScrollBar.Position, VertScrollBar.Position);
    FBoks.Cursor := crSizeAll;
  end;
end;

procedure TDiagramVisning.MusFlytt(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
  DX, DY: Integer;
begin
  P := FBoks.ClientToScreen(Point(X, Y));
  DX := P.X - FDraFra.X;
  DY := P.Y - FDraFra.Y;
  if (FDra <> nil) and (ssLeft in Shift) then
  begin
    if not FFlyttet and (Abs(DX) + Abs(DY) < 4) then
      Exit;
    FFlyttet := True;
    { Til nærmeste 5 punkter, og ikke ut over venstre eller øvre kant. }
    FDra.X := Max(10, Round((FDraStart.X + DX / FZoom) / 5) * 5);
    FDra.Y := Max(10, Round((FDraStart.Y + DY / FZoom) / 5) * 5);
    FBoks.Invalidate;
  end
  else if FPanorer and (ssLeft in Shift) then
  begin
    FFlyttet := FFlyttet or (Abs(DX) + Abs(DY) >= 4);
    HorzScrollBar.Position := FPanStart.X - DX;
    VertScrollBar.Position := FPanStart.Y - DY;
  end
  else if FKobleTab <> nil then
    FBoks.Cursor := crCross
  else if Treff(X, Y) <> nil then
    FBoks.Cursor := crHandPoint
  else
    FBoks.Cursor := crDefault;
end;

procedure TDiagramVisning.MusOpp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  I, N: Integer;
begin
  if Button = mbRight then
  begin
    ByggMeny(X, Y);
    FMeny.PopUp(FBoks.ClientToScreen(Point(X, Y)).X, FBoks.ClientToScreen(Point(X, Y)).Y);
    Exit;
  end;
  if Button <> mbLeft then
    Exit;
  if (FKobleTab <> nil) and not FFlyttet then
  begin
    { «Legg til relasjon»: klikket viser tabellen feltet peker på. }
    SjekkPekere;
    if (FDra <> nil) and (FKobleTab <> nil) and (FDra.Felter.Count > 0) then
    begin
      Diagram.LagtTil.Values[FKobleTab.Navn + '.' + FKobleFelt + '>' + FDra.Navn] := '1';
      I := Diagram.Fjernet.IndexOf(FKobleTab.Navn + '.' + FKobleFelt + '>' + FDra.Navn);
      if I >= 0 then
        Diagram.Fjernet.Delete(I);
      Diagram.LeggTilRel(FKobleTab, FKobleFelt, FDra);
      Diagram.MerkFK;
      Melde(Format(sDGRelasjonenErLagtTil, [FKobleTab.Navn, FKobleFelt, FDra.Navn]));
      Endret;
    end
    else
      Melde(sDGAvbruttIngenRelasjonLagtTil);
    FKobleTab := nil;
    FDra := nil;
    FBoks.Cursor := crDefault;
    FBoks.Invalidate;
    Exit;
  end;
  if not FFlyttet then
  begin
    { Et klikk: velg boksen (eller ingen), så strekene dens fremheves. }
    if FDra <> nil then
    begin
      FValgt := FDra;
      N := 0;
      for I := 0 to Diagram.Relasjoner.Count - 1 do
        if (Diagram.Rel(I).Fra = FValgt) or (Diagram.Rel(I).Til = FValgt) then
          Inc(N);
      Melde(Format(sDGFeltRelasjonerDraForAFlytte, [FValgt.Navn, IntToStr(FValgt.Felter.Count), IntToStr(N)]));
    end
    else
      FValgt := nil;
    FBoks.Invalidate;
  end
  else if FDra <> nil then
  begin
    Tilpass;   { lerretet vokser hvis boksen er dratt ut over kanten }
    Endret;
  end;
  FDra := nil;
  FPanorer := False;
  FBoks.Cursor := crDefault;
end;

{ ---------------------------------------------------------------- tegneflater }

var
  Punktum: TFormatSettings;

function Tall(V: Double): string;
begin
  Result := FormatFloat('0.##', V, Punktum);
end;

{ TColor er BGR; SVG vil ha #RRGGBB. }
function SvgFarge(F: TColor): string;
begin
  if F = clNone then
    Exit('none');
  F := ColorToRGB(F);
  Result := '#' + IntToHex(Red(F), 2) + IntToHex(Green(F), 2) + IntToHex(Blue(F), 2);
end;

function XmlTekst(const S: string): string;
begin
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
end;

constructor TCanvasFlate.Create(AC: TCanvas; AZoom, AX, AY: Double);
begin
  inherited Create;
  C := AC;
  Z := AZoom;
  PennSkala := 1;
  OX := AX;
  OY := AY;
end;

function TCanvasFlate.PX(V: Double): Integer;
begin
  Result := Round(OX + V * Z);
end;

function TCanvasFlate.PY(V: Double): Integer;
begin
  Result := Round(OY + V * Z);
end;

procedure TCanvasFlate.Rekt(X, Y, B, H: Double; Fyll, Kant: TColor; Bredde: Double; const Lag: string);
begin
  if Fyll = clNone then
    C.Brush.Style := bsClear
  else
  begin
    C.Brush.Style := bsSolid;
    C.Brush.Color := Fyll;
  end;
  if Kant = clNone then
    C.Pen.Style := psClear
  else
  begin
    C.Pen.Style := psSolid;
    C.Pen.Color := Kant;
    C.Pen.Width := Max(1, Round(Bredde * Min(Z, 1) * PennSkala));
  end;
  C.Rectangle(PX(X), PY(Y), PX(X + B), PY(Y + H));
  C.Brush.Style := bsSolid;
  C.Pen.Style := psSolid;
end;

procedure TCanvasFlate.Linje(X1, Y1, X2, Y2: Double; Farge: TColor; Bredde: Double;
  Stiplet: Boolean; const Lag: string);
begin
  C.Pen.Color := Farge;
  C.Pen.Width := Max(1, Round(Bredde * PennSkala));
  if Stiplet then
    C.Pen.Style := psDash
  else
    C.Pen.Style := psSolid;
  C.Line(PX(X1), PY(Y1), PX(X2), PY(Y2));
  C.Pen.Style := psSolid;
end;

procedure TCanvasFlate.Tekst(X, Y: Double; const S: string; Fet: Boolean; Farge: TColor;
  Hoyre: Boolean; const Lag: string);
var
  TX: Integer;
begin
  C.Font.Name := 'Sans';
  C.Font.Height := -Max(1, Round(FontHoyde * Z));
  if Fet then
    C.Font.Style := [fsBold]
  else
    C.Font.Style := [];
  C.Font.Color := Farge;
  C.Brush.Style := bsClear;
  TX := PX(X);
  if Hoyre then
    Dec(TX, C.TextWidth(S));
  C.TextOut(TX, PY(Y), S);
  C.Brush.Style := bsSolid;
end;

constructor TSvgFlate.Create;
begin
  inherited Create;
  L := TStringList.Create;
end;

destructor TSvgFlate.Destroy;
begin
  L.Free;
  inherited Destroy;
end;

procedure TSvgFlate.Rekt(X, Y, B, H: Double; Fyll, Kant: TColor; Bredde: Double; const Lag: string);
begin
  L.Add('<rect x="' + Tall(X) + '" y="' + Tall(Y) + '" width="' + Tall(B) + '" height="' + Tall(H) +
    '" fill="' + SvgFarge(Fyll) + '" stroke="' + SvgFarge(Kant) + '" stroke-width="' + Tall(Bredde) + '"/>');
end;

procedure TSvgFlate.Linje(X1, Y1, X2, Y2: Double; Farge: TColor; Bredde: Double;
  Stiplet: Boolean; const Lag: string);
var
  S: string;
begin
  S := '<line x1="' + Tall(X1) + '" y1="' + Tall(Y1) + '" x2="' + Tall(X2) + '" y2="' + Tall(Y2) +
    '" stroke="' + SvgFarge(Farge) + '" stroke-width="' + Tall(Bredde) + '"';
  if Stiplet then
    S := S + ' stroke-dasharray="6,4"';
  L.Add(S + '/>');
end;

procedure TSvgFlate.Tekst(X, Y: Double; const S: string; Fet: Boolean; Farge: TColor;
  Hoyre: Boolean; const Lag: string);
var
  T: string;
begin
  { Y er toppen av teksten, SVG vil ha grunnlinjen. Skjermen bruker Sans,
    som er Noto Sans på Debian; samme skrift her gir samme bredder. }
  T := '<text x="' + Tall(X) + '" y="' + Tall(Y + FontHoyde * 1.02) + '" fill="' + SvgFarge(Farge) + '"';
  if Fet then
    T := T + ' font-weight="bold"';
  if Hoyre then
    T := T + ' text-anchor="end"';
  L.Add(T + '>' + XmlTekst(S) + '</text>');
end;

procedure TSvgFlate.Lagre(const Fil: string; B, H: Double);
var
  Ut: TStringList;
begin
  Ut := TStringList.Create;
  try
    Ut.Add('<?xml version="1.0" encoding="UTF-8"?>');
    Ut.Add('<svg xmlns="http://www.w3.org/2000/svg" width="' + Tall(B) + '" height="' + Tall(H) +
      '" viewBox="0 0 ' + Tall(B) + ' ' + Tall(H) + '" font-family="Noto Sans, Liberation Sans, Arial, Helvetica, sans-serif" font-size="' +
      IntToStr(FontHoyde) + '">');
    Ut.Add('<rect width="100%" height="100%" fill="#FFFFFF"/>');
    Ut.AddStrings(L);
    Ut.Add('</svg>');
    Ut.SaveToFile(Fil);
  finally
    Ut.Free;
  end;
end;

{ DXF R12: lest av LibreCAD, AutoCAD og det meste annet. Én enhet er ett punkt
  ved zoom 1. Y snus, fordi DXF har Y oppover. Fyll og skygge tas ikke med. }

constructor TDxfFlate.Create(AHoyde: Double);
begin
  inherited Create;
  L := TStringList.Create;
  HTot := AHoyde;
end;

destructor TDxfFlate.Destroy;
begin
  L.Free;
  inherited Destroy;
end;

procedure TDxfFlate.Kode(N: Integer; const V: string);
begin
  L.Add(IntToStr(N));
  L.Add(V);
end;

procedure TDxfFlate.Strek(X1, Y1, X2, Y2: Double; const Lag: string; Stiplet: Boolean);
begin
  Kode(0, 'LINE');
  Kode(8, Lag);
  if Stiplet then
    Kode(6, 'DASHED');
  Kode(10, Tall(X1));
  Kode(20, Tall(HTot - Y1));
  Kode(30, '0');
  Kode(11, Tall(X2));
  Kode(21, Tall(HTot - Y2));
  Kode(31, '0');
end;

procedure TDxfFlate.Rekt(X, Y, B, H: Double; Fyll, Kant: TColor; Bredde: Double; const Lag: string);
begin
  if (Lag = '') or (Kant = clNone) then
    Exit;
  Strek(X, Y, X + B, Y, Lag, False);
  Strek(X + B, Y, X + B, Y + H, Lag, False);
  Strek(X + B, Y + H, X, Y + H, Lag, False);
  Strek(X, Y + H, X, Y, Lag, False);
end;

procedure TDxfFlate.Linje(X1, Y1, X2, Y2: Double; Farge: TColor; Bredde: Double;
  Stiplet: Boolean; const Lag: string);
begin
  if Lag <> '' then
    Strek(X1, Y1, X2, Y2, Lag, Stiplet);
end;

function DxfTekst(const S: string): string;
var
  U: UnicodeString;
  I: Integer;
begin
  { Æ, Ø, Å og annet utenfor ASCII skrives som \U+00D8, som LibreCAD forstår. }
  U := UTF8Decode(S);
  Result := '';
  for I := 1 to Length(U) do
    if Ord(U[I]) < 128 then
      Result := Result + Char(Ord(U[I]))
    else
      Result := Result + '\U+' + IntToHex(Ord(U[I]), 4);
end;

procedure TDxfFlate.Tekst(X, Y: Double; const S: string; Fet: Boolean; Farge: TColor;
  Hoyre: Boolean; const Lag: string);
var
  GY: Double;
begin
  if Lag = '' then
    Exit;
  GY := HTot - (Y + FontHoyde * 0.93);   { grunnlinjen }
  Kode(0, 'TEXT');
  Kode(8, Lag);
  Kode(10, Tall(X));
  Kode(20, Tall(GY));
  Kode(30, '0');
  Kode(40, Tall(FontHoyde * 0.7));   { DXF-høyden er høyden på store bokstaver }
  Kode(1, DxfTekst(S));
  if Hoyre then
  begin
    Kode(72, '2');
    Kode(11, Tall(X));
    Kode(21, Tall(GY));
    Kode(31, '0');
  end;
end;

procedure TDxfFlate.Lagre(const Fil: string; B: Double);
const
  { navn, ACI-farge }
  Lagene: array[0..9] of record N: string; F: Integer; end = (
    (N: 'TABELLER'; F: 8), (N: 'TABELLNAVN'; F: 7), (N: 'FELT'; F: 7), (N: 'TYPER'; F: 8),
    (N: 'PK'; F: 30), (N: 'FK'; F: 150), (N: 'REL_EKTE'; F: 250), (N: 'REL_GJETTET'; F: 5),
    (N: 'REL_1TIL1'; F: 3), (N: 'TITTEL'; F: 8));
var
  Ut: TStringList;
  I: Integer;

  procedure K(N: Integer; const V: string);
  begin
    Ut.Add(IntToStr(N));
    Ut.Add(V);
  end;

begin
  Ut := TStringList.Create;
  try
    K(0, 'SECTION'); K(2, 'HEADER');
    K(9, '$ACADVER'); K(1, 'AC1009');
    K(9, '$INSBASE'); K(10, '0'); K(20, '0'); K(30, '0');
    K(9, '$EXTMIN'); K(10, '0'); K(20, '0'); K(30, '0');
    K(9, '$EXTMAX'); K(10, Tall(B)); K(20, Tall(HTot)); K(30, '0');
    K(9, '$LTSCALE'); K(40, '1');
    K(0, 'ENDSEC');
    K(0, 'SECTION'); K(2, 'TABLES');
    K(0, 'TABLE'); K(2, 'LTYPE'); K(70, '2');
    K(0, 'LTYPE'); K(2, 'CONTINUOUS'); K(70, '0'); K(3, 'Solid line'); K(72, '65'); K(73, '0'); K(40, '0');
    K(0, 'LTYPE'); K(2, 'DASHED'); K(70, '0'); K(3, '__ __ __'); K(72, '65'); K(73, '2'); K(40, '10');
    K(49, '6'); K(49, '-4');
    K(0, 'ENDTAB');
    K(0, 'TABLE'); K(2, 'LAYER'); K(70, IntToStr(Length(Lagene)));
    for I := 0 to High(Lagene) do
    begin
      K(0, 'LAYER'); K(2, Lagene[I].N); K(70, '0'); K(62, IntToStr(Lagene[I].F)); K(6, 'CONTINUOUS');
    end;
    K(0, 'ENDTAB');
    K(0, 'TABLE'); K(2, 'STYLE'); K(70, '1');
    K(0, 'STYLE'); K(2, 'STANDARD'); K(70, '0'); K(40, '0'); K(41, '1'); K(50, '0'); K(71, '0');
    K(42, Tall(FontHoyde * 0.7)); K(3, 'txt'); K(4, '');
    K(0, 'ENDTAB');
    K(0, 'ENDSEC');
    K(0, 'SECTION'); K(2, 'ENTITIES');
    Ut.AddStrings(L);
    K(0, 'ENDSEC');
    K(0, 'EOF');
    Ut.SaveToFile(Fil);
  finally
    Ut.Free;
  end;
end;

{ ---------------------------------------------------------------- tegning }

procedure TDiagramVisning.TegnTabell(F: TFlate; T: TDiagTabell);
var
  J: Integer;
  Fe: TDiagFelt;
  RY, Bredde: Double;
  Kant: TColor;
begin
  F.Rekt(T.X + 3, T.Y + 3, T.B, T.H, $E8E8E8, $E8E8E8, 1, '');   { skygge }
  Kant := $909090;
  Bredde := 1;
  if T = FValgt then
  begin
    Kant := $C07830;
    Bredde := 2;
  end;
  F.Rekt(T.X, T.Y, T.B, T.H, clWhite, Kant, Bredde, 'TABELLER');
  F.Rekt(T.X, T.Y, T.B, Diagram.Hode, $F3E2CC, Kant, 1, 'TABELLER');
  F.Tekst(T.X + 8, T.Y + 3, T.Navn, True, clBlack, False, 'TABELLNAVN');
  for J := 0 to T.Felter.Count - 1 do
  begin
    Fe := T.Felt(J);
    RY := T.Y + Diagram.Hode + 3 + J * Diagram.Linje;
    if (J > 0) and T.Felt(J - 1).PK and not Fe.PK then
      F.Linje(T.X + 1, RY - 1, T.X + T.B - 1, RY - 1, $D0D0D0, 1, False, 'TABELLER');
    if Fe.PK then
      F.Tekst(T.X + 5, RY + 1, 'PK', True, $0080B8, False, 'PK')
    else if Fe.FK then
      F.Tekst(T.X + 5, RY + 1, 'FK', True, $B07030, False, 'FK');
    F.Tekst(T.X + Diagram.Merke + 4, RY + 1, Fe.Navn, Fe.PK, clBlack, False, 'FELT');
    F.Tekst(T.X + T.B - 6, RY + 1, Fe.Typ, False, $808080, True, 'TYPER');
  end;
end;

procedure TDiagramVisning.Rute(R: TDiagRel; out X1, Y1, X2, Y2, XM, O1, O2: Double);

var
  Ba, Fo: TDiagTabell;
  H, Kost1, Kost2: Double;
begin
  Ba := R.Fra;
  Fo := R.Til;
  Y1 := Diagram.RadY(Ba, R.FraFelt);
  Y2 := Diagram.RadY(Fo, R.TilFelt);
  if Ba.X + Ba.B + Stump * 2 <= Fo.X then
  begin
    X1 := Ba.X + Ba.B; O1 := 1;
    X2 := Fo.X; O2 := -1;
    XM := (X1 + X2) / 2;
  end
  else if Fo.X + Fo.B + Stump * 2 <= Ba.X then
  begin
    X1 := Ba.X; O1 := -1;
    X2 := Fo.X + Fo.B; O2 := 1;
    XM := (X1 + X2) / 2;
  end
  else
  begin
    { Boksene står over hverandre: gå rundt på den nærmeste siden. }
    H := Max(Ba.X + Ba.B, Fo.X + Fo.B) + Stump;
    Kost1 := 2 * H - (Ba.X + Ba.B) - (Fo.X + Fo.B);
    XM := Min(Ba.X, Fo.X) - Stump;
    Kost2 := Ba.X + Fo.X - 2 * XM;
    if Kost1 <= Kost2 then
    begin
      X1 := Ba.X + Ba.B; O1 := 1;
      X2 := Fo.X + Fo.B; O2 := 1;
      XM := H;
    end
    else
    begin
      X1 := Ba.X; O1 := -1;
      X2 := Fo.X; O2 := -1;
    end;
  end;
end;

procedure TDiagramVisning.TegnRel(F: TFlate; R: TDiagRel);
var
  X1, Y1, X2, Y2, XM, O1, O2, Bredde: Double;
  Farge: TColor;
  Stiplet: Boolean;
  Lag: string;

  procedure Strek(AX, AY, BX, BY: Double; Stipl: Boolean);
  begin
    F.Linje(AX, AY, BX, BY, Farge, Bredde, Stipl, Lag);
  end;

  procedure Kraakefot(EX, EY, O: Double);
  begin
    { Mange-enden: tre streker som sprer seg inn mot boksen. }
    Strek(EX + O * 12, EY, EX, EY - 6, False);
    Strek(EX + O * 12, EY, EX, EY, False);
    Strek(EX + O * 12, EY, EX, EY + 6, False);
  end;

  procedure En(EX, EY, O: Double);
  begin
    Strek(EX + O * 7, EY - 6, EX + O * 7, EY + 6, False);
  end;

begin
  Rute(R, X1, Y1, X2, Y2, XM, O1, O2);
  case R.Art of
    raEkte:
      begin
        Farge := $505050;
        Stiplet := False;
        Lag := 'REL_EKTE';
      end;
    raGjettet:
      begin
        Farge := $C07830;
        Stiplet := True;
        Lag := 'REL_GJETTET';
      end;
  else
    begin
      Farge := $3C8C3C;
      Stiplet := True;
      Lag := 'REL_1TIL1';
    end;
  end;
  { Godkjent eller lagt til av deg: hel strek i samme farge. }
  if R.Bekreftet then
    Stiplet := False;
  Bredde := 1;
  if FValgt <> nil then
  begin
    if (R.Fra = FValgt) or (R.Til = FValgt) then
      Bredde := 2
    else
      Farge := $E0E0E0;
  end;
  Strek(X1, Y1, XM, Y1, Stiplet);
  Strek(XM, Y1, XM, Y2, Stiplet);
  Strek(XM, Y2, X2, Y2, Stiplet);
  if R.Art = raEnTilEn then
    En(X1, Y1, O1)
  else
    Kraakefot(X1, Y1, O1);
  En(X2, Y2, O2);
end;

procedure TDiagramVisning.Tegn(Sender: TObject);
var
  F: TCanvasFlate;
  C: TCanvas;
begin
  C := FBoks.Canvas;
  C.Brush.Color := clWhite;
  C.Brush.Style := bsSolid;
  C.FillRect(0, 0, FBoks.Width, FBoks.Height);
  if Diagram.Tabeller.Count = 0 then
  begin
    SettFont(C, False);
    C.Font.Height := -14;
    C.Font.Color := $808080;
    C.TextOut(20, 20, Tomtekst);
    Exit;
  end;
  F := TCanvasFlate.Create(C, FZoom, 0, 0);
  try
    TegnPaa(F);
  finally
    F.Free;
  end;
end;

function TDiagramVisning.Grunnnavn: string;
begin
  if DbNavn = '' then
    Result := 'diagram'
  else
    Result := DbNavn;
  if Diagram.Utsnitt <> '' then
    Result := Result + '-' + Diagram.Utsnitt;
end;

procedure TDiagramVisning.LagrePng(const Fil: string; Z: Double);
var
  Bilde: TPortableNetworkGraphic;
  B, H: Double;
  ForrigeValgt: TDiagTabell;
  F: TCanvasFlate;
begin
  ForrigeValgt := FValgt;
  FValgt := nil;
  Bilde := TPortableNetworkGraphic.Create;
  try
    Diagram.Grenser(B, H);
    Bilde.SetSize(Max(Round(B * Z), 50), Max(Round(H * Z), 50));
    Bilde.Canvas.Brush.Color := clWhite;
    Bilde.Canvas.FillRect(0, 0, Bilde.Width, Bilde.Height);
    F := TCanvasFlate.Create(Bilde.Canvas, Z, 0, 0);
    try
      TegnPaa(F);
    finally
      F.Free;
    end;
    Bilde.SaveToFile(Fil);
  finally
    Bilde.Free;
    FValgt := ForrigeValgt;
  end;
end;

procedure TDiagramVisning.LagreSvg(const Fil: string);
var
  F: TSvgFlate;
  B, H: Double;
  ForrigeValgt: TDiagTabell;
begin
  ForrigeValgt := FValgt;
  FValgt := nil;
  F := TSvgFlate.Create;
  try
    Diagram.Grenser(B, H);
    TegnPaa(F);
    F.Lagre(Fil, B, H);
  finally
    F.Free;
    FValgt := ForrigeValgt;
  end;
end;

procedure TDiagramVisning.LagreDxf(const Fil: string);
var
  F: TDxfFlate;
  B, H: Double;
  ForrigeValgt: TDiagTabell;
begin
  ForrigeValgt := FValgt;
  FValgt := nil;
  Diagram.Grenser(B, H);
  F := TDxfFlate.Create(H);
  try
    TegnPaa(F);
    F.Lagre(Fil, B);
  finally
    F.Free;
    FValgt := ForrigeValgt;
  end;
end;

function TDiagramVisning.SkrivUtNa(const Tittel: string): string;
var
  B, H, Z, Marg, Topp, PtFont: Double;
  ForrigeValgt: TDiagTabell;
  F: TCanvasFlate;
  C: TCanvas;
begin
  { Hele diagrammet (eller utsnittet) på ett ark, så stort det får plass. }
  Diagram.Grenser(B, H);
  ForrigeValgt := FValgt;
  FValgt := nil;
  Printer.Title := Format(sDGFbverktoy, [Tittel]);
  Printer.BeginDoc;
  try
    C := Printer.Canvas;
    Marg := Printer.XDPI * 10 / 25.4;
    Topp := Printer.YDPI * 10 / 25.4;
    C.Font.Name := 'Sans';
    C.Font.Size := 8;
    C.Font.Style := [];
    C.Font.Color := $808080;
    C.Brush.Style := bsClear;
    C.TextOut(Round(Marg), Round(Topp), Tittel + '   ' + FormatDateTime('d.m.yyyy', Date));
    Topp := Topp + C.TextHeight('Åg') * 1.5;
    Z := Min((Printer.PageWidth - 2 * Marg) / B, (Printer.PageHeight - Topp - Marg) / H);
    F := TCanvasFlate.Create(C, Z, Marg, Topp);
    try
      F.PennSkala := Printer.XDPI / 96;
      TegnPaa(F);
    finally
      F.Free;
    end;
  finally
    Printer.EndDoc;
    FValgt := ForrigeValgt;
  end;
  { Skriftstørrelsen på arket i punkter, så du ser om det er lesbart. }
  PtFont := FontHoyde * Z / Printer.YDPI * 72;
  Result := Format('%.1f', [PtFont]);
end;

procedure TDiagramVisning.TegnPaa(F: TFlate);
var
  I: Integer;
begin
  SjekkPekere;
  if Diagram.Utsnitt <> '' then
    F.Tekst(Marg, 12, Format(sDGUtsnittTittel, [Diagram.Utsnitt]), True, $808080, False, 'TITTEL');
  { Strekene til den valgte boksen tegnes sist, så de ligger øverst. }
  for I := 0 to Diagram.Relasjoner.Count - 1 do
    if Diagram.Vises(Diagram.Rel(I)) and
       ((FValgt = nil) or ((Diagram.Rel(I).Fra <> FValgt) and (Diagram.Rel(I).Til <> FValgt))) then
      TegnRel(F, Diagram.Rel(I));
  if FValgt <> nil then
    for I := 0 to Diagram.Relasjoner.Count - 1 do
      if Diagram.Vises(Diagram.Rel(I)) and
         ((Diagram.Rel(I).Fra = FValgt) or (Diagram.Rel(I).Til = FValgt)) then
        TegnRel(F, Diagram.Rel(I));
  for I := 0 to Diagram.Tabeller.Count - 1 do
    if Diagram.Tabell(I).Synlig then
      TegnTabell(F, Diagram.Tabell(I));
end;

procedure TDiagramVisning.EksportClick(Sender: TObject);
var
  Dialog: TSaveDialog;
  Hva: Integer;
begin
  Hva := TMenuItem(Sender).Tag;
  Dialog := TSaveDialog.Create(Self);
  try
    case Hva of
      1:
        begin
          Dialog.Title := sDGLagreDiagrammetSomBilde;
          Dialog.Filter := sDGPNGBildePngPng;
          Dialog.DefaultExt := 'png';
        end;
      2:
        begin
          Dialog.Title := sDGLagreDiagrammetSomSVG;
          Dialog.Filter := sDGSVGTegningSvgSvg;
          Dialog.DefaultExt := 'svg';
        end;
    else
      begin
        Dialog.Title := sDGLagreDiagrammetSomDXFLibreCADAutoC;
        Dialog.Filter := sDGDXFTegningDxfDxf;
        Dialog.DefaultExt := 'dxf';
      end;
    end;
    if (FMappe = '') or not DirectoryExists(FMappe) then
      FMappe := GetUserDir;
    Dialog.InitialDir := FMappe;
    Dialog.FileName := Grunnnavn + '.' + Dialog.DefaultExt;
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if not Dialog.Execute then
      Exit;
    FMappe := ExtractFilePath(Dialog.FileName);
    try
      case Hva of
        1: LagrePng(Dialog.FileName, 2);
        2: LagreSvg(Dialog.FileName);
      else
        LagreDxf(Dialog.FileName);
      end;
      Melde(Format(sDGLagret, [Dialog.FileName]));
    except
      on E: Exception do
        Melde(Format(sDGKunneIkkeLagre, [E.Message]));
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TDiagramVisning.SkrivUtClick(Sender: TObject);
var
  Dialog: TPrintDialog;
  B, H: Double;
  Pt: string;
begin
  Diagram.Grenser(B, H);
  try
    if B > H then
      Printer.Orientation := poLandscape
    else
      Printer.Orientation := poPortrait;
  except
    { Ingen skriver: dialogen sier fra. }
  end;
  Dialog := TPrintDialog.Create(Self);
  try
    if not Dialog.Execute then
      Exit;
  finally
    Dialog.Free;
  end;
  try
    Pt := SkrivUtNa(Grunnnavn);
    Melde(Format(sDGSkrevetUtPaEttArkTeksten, [Pt]));
  except
    on E: Exception do
      Melde(Format(sDGUtskriftenFeilet, [E.Message]));
  end;
end;

initialization
  Punktum := DefaultFormatSettings;
  Punktum.DecimalSeparator := '.';
  Punktum.ThousandSeparator := #0;
end.
