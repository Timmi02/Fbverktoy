unit hoved;

{ Databasedelen fra ibtool3, skrevet på nytt for Lazarus og Firebird.
  CNC, serieport og FastStrings er ikke med.
  Metadata hentes for ett objekt om gangen.
  Farger i SQL-vinduet følger colorsql.ini. }

{$mode delphi}
{$codepage UTF8}

interface

uses
  Classes, SysUtils, LCLType, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  ComCtrls, Menus, Buttons, Unix, Process, FileUtil, Printers, PrintersDlgs, LazUTF8, DBGrids, DB, Contnrs, BaseUnix, RegExpr, Math,
  SynEdit, SynEditTypes, SynHighlighterSQL,
  IBDatabase, IBQuery, IBSQL, IBExtract, LConvEncoding, LCLIntf, SynEditWrappedView;

type
  TTilkobling = class
    Navn: string;
    Sti: string;
    Bruker: string;
    Passord: string;
    Tegnsett: string;
  end;

  TNodeArt = (naServere, naVert, naDatabase, naGruppe, naObjekt, naMetadata, naDetalj);

  { Hva en node under System gjør. }
  THandling = (hnIngen, hnSystem, hnStatistikk, hnValidering, hnValg, hnBrukere, hnBruker,
    hnSikkerhet, hnBackup, hnRestore, hnRestoreNy);

  TNodeInfo = class
    Art: TNodeArt;
    Handling: THandling;
    Tilkobling: TTilkobling;
    Ikon: Integer;
    Beskrivelse: string;
    Lastet: Boolean;
    Extract: TExtractObjectTypes;
    ListeSQL: string;
    Navn: string;
    HarVerdi: Boolean;
    Verdi: Int64;
    { SQL-definisjonen som vises i metadatavinduet for en detalj under en tabell. }
    Definisjon: string;
  end;

  { Datatypen til et felt eller domene, lest fra rdb$fields. }
  TTypeInfo = record
    Typ, Undertype, Skala, Lengde, Presisjon: Integer;
    Tegnsett, Sortering, Standard, Sjekk, Beregnet: string;
    IkkeNull: Boolean;
  end;

  { THovedForm }

  THovedForm = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  private
    Meny: TPopupMenu;
    MenyNode: TTreeNode;
    MenyTilkobling: TTilkobling;
    MenyVert: string;
    KnappKjor, KnappCommit, KnappRollback: TSpeedButton;
    Ulagret: Boolean;
    Verktoy: TPanel;
    KnappNyFil, KnappApne, KnappLagre, KnappSkrivUt: TSpeedButton;
    KnappKlipp, KnappKopier, KnappLimInn, KnappAngre: TSpeedButton;
    FilNavn: string;
    Tre: TTreeView;
    Bilder: TImageList;
    IkonAntall: Integer;
    { Valgte brytere for gstat og gfix, som ',-d,-i,'. Huskes mens programmet er åpent. }
    StatValg, ValValg: string;
    Aktiv: TTilkobling;
    KoblerFraTre: Boolean;
    Deler: TSplitter;
    Sider: TPageControl;
    SideSQL, SideMeta: TTabSheet;
    KnappEksempler: TSpeedButton;
    EksempelMeny, SqlMeny: TPopupMenu;
    SisteEksempel: string;
    VenterPaK: Boolean;
    DelerSql: TSplitter;
    SqlTekst: TSynEdit;
    Linjal, MetaLinjal: TPaintBox;
    StiFelt: TEdit;
    FraFelt, NavnFelt, MappeFelt, VertFelt: TEdit;
    SisteKopi: string;
    SqlFarge: TSynSQLSyn;
    Rutenett: TDBGrid;
    Kilde: TDataSource;
    MetaTekst: TSynEdit;
    MetaFarge: TSynSQLSyn;
    Status: TStatusBar;
    DB: TIBDatabase;
    TR: TIBTransaction;
    Q: TIBQuery;
    Extract: TIBExtract;
    Tilkoblinger: TObjectList;
    Eksempler: TObjectList;
    procedure ByggVindu;
    procedure KobleTilClick(Sender: TObject);
    procedure KobleFraClick(Sender: TObject);
    procedure NyClick(Sender: TObject);
    procedure EndreClick(Sender: TObject);
    procedure SlettClick(Sender: TObject);
    procedure KjorClick(Sender: TObject);
    procedure CommitClick(Sender: TObject);
    procedure RollbackClick(Sender: TObject);
    procedure HentClick(Sender: TObject);
    procedure LagreSqlClick(Sender: TObject);
    procedure SlettSqlClick(Sender: TObject);
    procedure EksemplerClick(Sender: TObject);
    procedure KommenterLinjer(Fjern: Integer);
    procedure KommenterClick(Sender: TObject);
    procedure BlokkClick(Sender: TObject);
    procedure KjorMenyClick(Sender: TObject);
    procedure LagSqlMeny;
    procedure SqlMenyApnes(Sender: TObject);
    procedure TreExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
    procedure TreChange(Sender: TObject; Node: TTreeNode);
    procedure TreDblClick(Sender: TObject);
    procedure TreDeletion(Sender: TObject; Node: TTreeNode);
    function IniFil: string;
    function EksempelFil: string;
    procedure LesTilkoblinger;
    procedure SkrivTilkoblinger;
    procedure LesEksempler;
    procedure LesEksempelFil;
    procedure LagStandardEksempler;
    procedure LeggEksempel(const Navn, Sql: string);
    procedure SkrivEksempler;
    procedure FyllEksempler;
    procedure KobleTilMedPassord(T: TTilkobling);
    procedure TreMeny(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure OppdaterClick(Sender: TObject);
    procedure VisDataClick(Sender: TObject);
    procedure TreKlikk(Sender: TObject);
    procedure RutenettDblClick(Sender: TObject);
    procedure VisFelt(F: TField);
    procedure TreTast(Sender: TObject; var Key: Char);
    procedure VelgValg(N: TTreeNode);
    function TilkoblingFor(N: TTreeNode): TTilkobling;
    procedure LeggSystem(DbNode: TTreeNode);
    procedure KjorSystem(Node: TTreeNode);
    procedure KjorSystemClick(Sender: TObject);
    procedure KjorSikkerhet(Node: TTreeNode);
    procedure ApneSystemIgjen(Handling: THandling);
    function KjorVerktoy(const Navn, Tittel: string; Koe: TStrings; T: TTilkobling;
      const Merknad: string): Boolean;
    procedure LastBrukere(Node: TTreeNode);
    function BrukerDialog(Ny: Boolean; var Navn, Passord, Fornavn, Mellomnavn,
      Etternavn: string; var Admin, Aktiv: Boolean): Boolean;
    procedure BrukerSql(const Sql: string);
    procedure NyBrukerClick(Sender: TObject);
    procedure EndreBrukerClick(Sender: TObject);
    procedure SlettBrukerClick(Sender: TObject);
    function HaandterUlagret: Boolean;
    procedure NyFilClick(Sender: TObject);
    procedure ApneClick(Sender: TObject);
    procedure LagreClick(Sender: TObject);
    procedure SkrivUtClick(Sender: TObject);
    procedure KlippClick(Sender: TObject);
    procedure KopierClick(Sender: TObject);
    procedure LimInnClick(Sender: TObject);
    procedure AngreClick(Sender: TObject);
    function LagreFil(SomNy: Boolean): Boolean;
    function FilKanForkastes: Boolean;
    function AktivEditor: TSynEdit;
    procedure OppdaterVerktoy;
    procedure SettTittel;
    procedure MetaEndret(Sender: TObject; Changes: TSynStatusChanges);
    procedure SideByttet(Sender: TObject);
    function RedigerTilkobling(T: TTilkobling; const Overskrift: string): Boolean;
    procedure KobleTil(T: TTilkobling);
    procedure KobleFra;
    procedure ByggTre(Vis: TTilkobling = nil);
    procedure LagIkoner;
    function NyNode(Forelder: TTreeNode; const Tekst: string; Art: TNodeArt;
      Ikon: Integer): TTreeNode;
    procedure KobleTilFraTre(Data: PtrInt);
    procedure LeggGruppe(Forelder: TTreeNode; const Tittel, ListeSQL: string;
      ExtractType: TExtractObjectTypes; Ikon: Integer);
    procedure LastGruppe(Node: TTreeNode);
    function Sporring(const Sql: string): TIBSQL;
    function Detalj(Forelder: TTreeNode; const Tekst: string; Ikon: Integer;
      const Beskrivelse: string; const Definisjon: string = ''): TTreeNode;
    function FlerLinjer(Forelder: TTreeNode; const Tekst: string; Ikon: Integer;
      const Beskrivelse: string; const Definisjon: string = ''): TTreeNode;
    procedure LeggTypeDetaljer(Forelder: TTreeNode; const T: TTypeInfo);
    procedure LastDetaljer(Node: TTreeNode);
    procedure LastTabell(Node: TTreeNode; const Tabell: string);
    procedure LastDomene(Node: TTreeNode; const Domene: string);
    function GeneratorVerdi(const Navn: string): Int64;
    procedure VisMetadata(Info: TNodeInfo);
    procedure KjorSQL;
    procedure VisData(const Tabell: string);
    function ForsteOrd(const Sql: string): string;
    procedure SettStatus(const Tekst: string);
    procedure OppdaterPosisjon;
    procedure SqlEndret(Sender: TObject; Changes: TSynStatusChanges);
    procedure LinjalTegn(Sender: TObject);
    procedure VelgDatabaseClick(Sender: TObject);
    procedure VelgKopiClick(Sender: TObject);
    procedure SikkerhetskopiClick(Sender: TObject);
    procedure GjenopprettNyClick(Sender: TObject);
    procedure ErstattClick(Sender: TObject);
    procedure VelgMappeClick(Sender: TObject);
    function TilkoblingPaVert(const Vert: string): TTilkobling;
    function KjorGbak(const Tittel: string; const Arg: array of string;
      T: TTilkobling): Boolean;
    function HarPassord(T: TTilkobling): Boolean;
    function SqlStart: TPoint;
    function FlyttTilFeil(const Melding: string; Start: TPoint): Boolean;
    procedure OppdaterKnapper;
    procedure SettSqlFarger(H: TSynSQLSyn);
    procedure KlareEditor(Ed: TSynEdit);
  end;

var
  HovedForm: THovedForm;

implementation

{$R *.lfm}

type
  TEksempel = class
    Navn: string;
    Sql: string;
  end;

type
  { Viser innholdet i ett felt fra SQL-resultatet: bilde, tekst eller hex. }
  TBlobVisning = (bvBilde, bvTekst, bvHex);

  TBlobVindu = class(TForm)
  private
    Data: TBytes;
    Start: Integer;          { hopper over Delphi-bildehodet }
    Navn, Endelse, Typenavn: string;
    ErTekst, ErBilde, Win1252: Boolean;
    Info, Varsel: TLabel;
    Topp: TPanel;
    Bilde: TImage;
    Tekst: TSynEdit;
    KnappBilde, KnappTekst, KnappHex: TButton;
    BrytValg: TCheckBox;
    Bryting: TLazSynEditLineWrapPlugin;
    Visning: TBlobVisning;
    procedure SettBryting;
    procedure BrytClick(Sender: TObject);
    procedure Finn;
    procedure Vis(Hvordan: TBlobVisning);
    function SomTekst: string;
    function SomHex: string;
    procedure BildeClick(Sender: TObject);
    procedure TekstClick(Sender: TObject);
    procedure HexClick(Sender: TObject);
    procedure LagreClick(Sender: TObject);
    procedure ApneClick(Sender: TObject);
  public
    constructor Lag(Eier: TComponent; const Feltnavn: string; const Bytes: TBytes;
      Memo: Boolean; Skrift: TFont);
  end;

type
  { Vindu som kjører gbak og viser det gbak skriver, linje for linje. }
  TGbakVindu = class(TForm)
  private
    Prosess: TProcess;
    Logg: TMemo;
    Merke: TLabel;
    Knapp: TButton;
    Tid: TTimer;
    Rest: string;
    Startet: Boolean;
    Verktoy: string;
    Koe: TStringList;
    procedure StartNeste;
    procedure Vises(Sender: TObject);
    procedure TidTick(Sender: TObject);
    procedure KnappClick(Sender: TObject);
    procedure Lukkes(Sender: TObject; var CanClose: Boolean);
    procedure LesUt;
    procedure Skriv(const Linje: string);
  public
    Ok: Boolean;
    procedure LeggTilKommando(const Arg: array of string);
    procedure Merknad(const Tekst: string);
    constructor Lag(Eier: TComponent; const Tittel, Fil: string;
      const Arg: array of string; const Bruker, Passord: string);
    destructor Destroy; override;
  end;

constructor TGbakVindu.Lag(Eier: TComponent; const Tittel, Fil: string;
  const Arg: array of string; const Bruker, Passord: string);
var
  Bunn: TPanel;
  I: Integer;
  E: string;
begin
  inherited CreateNew(Eier);
  Caption := Tittel;
  Verktoy := ExtractFileName(Fil);
  Koe := TStringList.Create;
  Position := poScreenCenter;
  Width := 780;
  Height := 480;

  Merke := TLabel.Create(Self);
  Merke.Parent := Self;
  Merke.Align := alTop;
  Merke.BorderSpacing.Around := 8;
  Merke.Caption := 'Kjører ' + Verktoy + ' …';

  Bunn := TPanel.Create(Self);
  Bunn.Parent := Self;
  Bunn.Align := alBottom;
  Bunn.Height := 44;
  Bunn.BevelOuter := bvNone;
  Knapp := TButton.Create(Self);
  Knapp.Parent := Bunn;
  Knapp.Caption := 'Avbryt';
  Knapp.SetBounds(Bunn.Width - 108, 8, 96, 28);
  Knapp.Anchors := [akTop, akRight];
  Knapp.OnClick := KnappClick;

  Logg := TMemo.Create(Self);
  Logg.Parent := Self;
  Logg.Align := alClient;
  Logg.ReadOnly := True;
  Logg.ScrollBars := ssAutoVertical;
  Logg.WordWrap := True;
  Logg.Font.Name := 'Monospace';
  Logg.Font.Size := 9;

  { Passordet går som miljøvariabel, så det ikke synes i prosesslisten. }
  Prosess := TProcess.Create(nil);
  Prosess.Executable := Fil;
  for I := 0 to High(Arg) do
    Prosess.Parameters.Add(Arg[I]);
  Prosess.Options := [poUsePipes, poStderrToOutPut, poNoConsole];
  for I := 1 to GetEnvironmentVariableCount do
  begin
    E := GetEnvironmentString(I);
    if (Pos('ISC_USER=', E) <> 1) and (Pos('ISC_PASSWORD=', E) <> 1) then
      Prosess.Environment.Add(E);
  end;
  Prosess.Environment.Add('ISC_USER=' + Bruker);
  Prosess.Environment.Add('ISC_PASSWORD=' + Passord);

  Tid := TTimer.Create(Self);
  Tid.Enabled := False;
  Tid.Interval := 100;
  Tid.OnTimer := TidTick;
  OnShow := Vises;
  OnCloseQuery := Lukkes;

  E := Fil;
  for I := 0 to High(Arg) do
    E := E + ' ' + Arg[I];
  Skriv(E);
  Skriv('');
end;

destructor TGbakVindu.Destroy;
begin
  if (Prosess <> nil) and Prosess.Running then
    Prosess.Terminate(1);
  Prosess.Free;
  Koe.Free;
  inherited Destroy;
end;

procedure TGbakVindu.LeggTilKommando(const Arg: array of string);
var
  I: Integer;
  Linje: string;
begin
  { Kjøres etter den forrige, hvis den gikk uten feil. Argumentene skilles med tab. }
  Linje := '';
  for I := 0 to High(Arg) do
  begin
    if I > 0 then
      Linje := Linje + #9;
    Linje := Linje + Arg[I];
  end;
  Koe.Add(Linje);
end;

procedure TGbakVindu.Merknad(const Tekst: string);
begin
  Skriv(Tekst);
  Skriv('');
end;

procedure TGbakVindu.StartNeste;
var
  Linje: string;
begin
  Prosess.Parameters.Text := StringReplace(Koe[0], #9, LineEnding, [rfReplaceAll]);
  Linje := Prosess.Executable + ' ' + StringReplace(Koe[0], #9, ' ', [rfReplaceAll]);
  Koe.Delete(0);
  Skriv('');
  Skriv(Linje);
  Skriv('');
  Prosess.Execute;
  Tid.Enabled := True;
end;

procedure TGbakVindu.Skriv(const Linje: string);
begin
  Logg.Lines.Add(Linje);
  Logg.SelStart := Length(Logg.Text);
end;

procedure TGbakVindu.Vises(Sender: TObject);
begin
  if Startet then
    Exit;
  Startet := True;
  try
    Prosess.Execute;
    Tid.Enabled := True;
  except
    on E: Exception do
    begin
      Skriv('Kunne ikke starte ' + Verktoy + ': ' + E.Message);
      Merke.Caption := 'Feilet.';
      Knapp.Caption := 'Lukk';
    end;
  end;
end;

procedure TGbakVindu.LesUt;
var
  Buf: array[0..4095] of Char;
  N, P: Integer;
  S, Linje: string;
begin
  while Prosess.Output.NumBytesAvailable > 0 do
  begin
    N := Prosess.Output.Read(Buf, Min(SizeOf(Buf), Prosess.Output.NumBytesAvailable));
    if N <= 0 then
      Break;
    SetString(S, PChar(@Buf[0]), N);
    Rest := Rest + S;
  end;
  P := Pos(#10, Rest);
  while P > 0 do
  begin
    Linje := Copy(Rest, 1, P - 1);
    Delete(Rest, 1, P);
    if (Linje <> '') and (Linje[Length(Linje)] = #13) then
      SetLength(Linje, Length(Linje) - 1);
    Skriv(Linje);
    P := Pos(#10, Rest);
  end;
end;

procedure TGbakVindu.TidTick(Sender: TObject);
begin
  LesUt;
  if Prosess.Running then
    Exit;
  Tid.Enabled := False;
  LesUt;
  if Rest <> '' then
  begin
    Skriv(Rest);
    Rest := '';
  end;
  Ok := Prosess.ExitCode = 0;
  if Ok and (Koe.Count > 0) then
  begin
    try
      StartNeste;
      Exit;
    except
      on E: Exception do
      begin
        Skriv('Kunne ikke starte ' + Verktoy + ': ' + E.Message);
        Ok := False;
      end;
    end;
  end;
  Skriv('');
  if Ok and (Pos('Summary of validation errors', Logg.Text) > 0) then
  begin
    { gfix avslutter uten feilkode selv om valideringen fant feil. }
    Merke.Caption := 'Ferdig, men valideringen fant feil. Se meldingene under.';
    Skriv('Valideringen fant feil. Se oppsummeringen over.');
  end
  else if Ok then
  begin
    Merke.Caption := 'Ferdig uten feil.';
    Skriv('Ferdig uten feil.');
  end
  else
  begin
    Merke.Caption := Verktoy + ' feilet (kode ' + IntToStr(Prosess.ExitCode) + '). Se meldingene under.';
    Skriv(Verktoy + ' feilet med kode ' + IntToStr(Prosess.ExitCode) + '.');
    if Pos('incompatible with current', Logg.Text) > 0 then
    begin
      Skriv('');
      Skriv('Databasen er åpen i et annet program som har Firebird innebygd, ' +
        'for eksempel Infosystem eller et annet Fbverktoy-vindu. ' +
        'Lukk tilkoblingen der og prøv igjen.');
    end;
  end;
  Knapp.Caption := 'Lukk';
end;

procedure TGbakVindu.KnappClick(Sender: TObject);
var
  Linje: string;
begin
  if Prosess.Running then
  begin
    if Verktoy = 'gbak' then
      Linje := LineEnding + 'Filen den skriver til, blir ufullstendig.'
    else
      Linje := '';
    if MessageDlg('Avbryte ' + Verktoy + '?' + Linje, mtConfirmation,
      [mbYes, mbNo], 0) <> mrYes then
      Exit;
    Koe.Clear;
    Prosess.Terminate(1);
    Tid.Enabled := False;
    LesUt;
    Skriv('');
    if Verktoy = 'gbak' then
      Skriv('Avbrutt. Filen gbak skrev til, er ufullstendig og bør slettes.')
    else
      Skriv('Avbrutt.');
    Merke.Caption := 'Avbrutt.';
    Ok := False;
    Knapp.Caption := 'Lukk';
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TGbakVindu.Lukkes(Sender: TObject; var CanClose: Boolean);
begin
  { Mens programmet kjører, må Avbryt brukes, så det ikke stoppes ved et uhell. }
  CanClose := not Prosess.Running;
end;

{ --------------------------------------------------------------------------
  TBlobVindu: dobbeltklikk på et felt i SQL-resultatet.
  -------------------------------------------------------------------------- }

function StorrelseTekst(Antall: Int64): string;
begin
  if Antall < 1024 then
    Result := IntToStr(Antall) + ' byte'
  else if Antall < 1024 * 1024 then
    Result := FormatFloat('0.0', Antall / 1024) + ' kB'
  else
    Result := FormatFloat('0.0', Antall / (1024 * 1024)) + ' MB';
  if Antall >= 1024 then
    Result := Result + ' (' + IntToStr(Antall) + ' byte)';
end;

constructor TBlobVindu.Lag(Eier: TComponent; const Feltnavn: string; const Bytes: TBytes;
  Memo: Boolean; Skrift: TFont);
var
  Bunn: TPanel;
  function Knapp(const Tittel: string; Venstre, Bredde: Integer; Hendelse: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Bunn;
    Result.Caption := Tittel;
    Result.SetBounds(Venstre, 8, Bredde, 28);
    Result.OnClick := Hendelse;
  end;
begin
  inherited CreateNew(Eier);
  Data := Bytes;
  Navn := Feltnavn;
  ErTekst := Memo;
  Caption := 'Innhold i ' + Feltnavn;
  Position := poOwnerFormCenter;
  Width := 820;
  Height := 620;

  Topp := TPanel.Create(Self);
  Topp.Parent := Self;
  Topp.Align := alTop;
  Topp.BevelOuter := bvNone;
  Topp.Height := 30;
  Info := TLabel.Create(Self);
  Info.Parent := Topp;
  Info.SetBounds(10, 7, 780, 20);
  Info.Font.Style := [fsBold];
  Varsel := TLabel.Create(Self);
  Varsel.Parent := Topp;
  Varsel.SetBounds(10, 29, 780, 20);
  Varsel.Font.Color := $0000A0;
  Varsel.Visible := False;

  Bunn := TPanel.Create(Self);
  Bunn.Parent := Self;
  Bunn.Align := alBottom;
  Bunn.BevelOuter := bvNone;
  Bunn.Height := 44;
  KnappBilde := Knapp('Bilde', 10, 80, BildeClick);
  KnappTekst := Knapp('Tekst', 96, 80, TekstClick);
  KnappHex := Knapp('Hex', 182, 80, HexClick);
  Knapp('Lagre som …', 290, 110, LagreClick);
  Knapp('Åpne i program', 406, 130, ApneClick);
  BrytValg := TCheckBox.Create(Self);
  BrytValg.Parent := Bunn;
  BrytValg.Caption := 'Bryt linjer';
  BrytValg.SetBounds(550, 12, 110, 24);
  BrytValg.Checked := True;
  BrytValg.OnClick := BrytClick;
  with Knapp('Lukk', 0, 88, nil) do
  begin
    Anchors := [akTop, akRight];
    Left := Bunn.ClientWidth - 98;
    ModalResult := mrOk;
    Cancel := True;
  end;

  Bilde := TImage.Create(Self);
  Bilde.Parent := Self;
  Bilde.Align := alClient;
  Bilde.Center := True;
  Bilde.Proportional := True;
  Bilde.Stretch := True;
  Bilde.StretchOutEnabled := False;   { bare forminske store bilder }

  Tekst := TSynEdit.Create(Self);
  Tekst.Parent := Self;
  Tekst.Align := alClient;
  Tekst.ReadOnly := True;
  Tekst.Font.Assign(Skrift);
  Tekst.Color := clWhite;
  Tekst.Options := Tekst.Options + [eoHideRightMargin];
  Tekst.Gutter.Visible := True;
  Tekst.ScrollBars := ssAutoBoth;

  Finn;
  if ErBilde then
    Vis(bvBilde)
  else if ErTekst then
    Vis(bvTekst)
  else
    Vis(bvHex);
end;

procedure TBlobVindu.Finn;
var
  N, I, Kontroll: Integer;
  S: RawByteString;
  M: TMemoryStream;
  function Starter(const Magi: RawByteString; Fra: Integer = 0): Boolean;
  var
    J: Integer;
  begin
    Result := N >= Fra + Length(Magi);
    if Result then
      for J := 1 to Length(Magi) do
        if Data[Fra + J - 1] <> Ord(Magi[J]) then
          Exit(False);
  end;
begin
  N := Length(Data);
  Start := 0;
  Endelse := '.bin';
  Typenavn := 'Binærdata';
  { Delphi TGraphicField (Paradox og gamle Delphi-program): 8 byte hode foran
    bildet: Count=1 og HType=$0100 som Word (01 00 00 01), så størrelsen. }
  if (N > 10) and (Starter(#1#0#0#1) or Starter(#1#0#1#0)) and
     (Data[4] or (Data[5] shl 8) or (Data[6] shl 16) or (Data[7] shl 24) = N - 8) then
    Start := 8;
  if Starter(#$89'PNG', Start) then
  begin Typenavn := 'PNG-bilde'; Endelse := '.png'; ErBilde := True; end
  else if Starter(#$FF#$D8#$FF, Start) then
  begin Typenavn := 'JPEG-bilde'; Endelse := '.jpg'; ErBilde := True; end
  else if Starter('GIF8', Start) then
  begin Typenavn := 'GIF-bilde'; Endelse := '.gif'; ErBilde := True; end
  else if Starter('BM', Start) and (N - Start > 54) then
  begin Typenavn := 'BMP-bilde'; Endelse := '.bmp'; ErBilde := True; end
  else if Starter('II*'#0, Start) or Starter('MM'#0'*', Start) then
  begin Typenavn := 'TIFF-bilde'; Endelse := '.tif'; ErBilde := True; end
  else if Starter(#0#0#1#0, Start) and (N > 22) then
  begin Typenavn := 'Ikon'; Endelse := '.ico'; ErBilde := True; end
  else if Starter('%PDF') then
  begin Typenavn := 'PDF-dokument'; Endelse := '.pdf'; end
  else if Starter('PK'#3#4) then
  begin Typenavn := 'ZIP-fil (også docx, xlsx, odt)'; Endelse := '.zip'; end
  else if Starter(#$1F#$8B) then
  begin Typenavn := 'gzip-komprimert'; Endelse := '.gz'; end
  else if Starter('MZ') then
  begin Typenavn := 'Windows-program eller DLL'; Endelse := '.exe'; end
  else if Starter('RIFF') and Starter('WEBP', 8) then
  begin Typenavn := 'WebP-bilde (kan ikke vises her)'; Endelse := '.webp'; end
  else if Starter(#$D0#$CF#$11#$E0) then
  begin Typenavn := 'Gammelt Office-dokument (doc, xls)'; Endelse := '.doc'; end;

  if ErBilde then
  begin
    { Prøv å lese bildet. Går det ikke, vises det som hex. }
    M := TMemoryStream.Create;
    try
      M.WriteBuffer(Data[Start], N - Start);
      M.Position := 0;
      try
        Bilde.Picture.LoadFromStream(M);
        Typenavn := Typenavn + ', ' + IntToStr(Bilde.Picture.Width) + ' × ' +
          IntToStr(Bilde.Picture.Height) + ' punkter';
        if Start > 0 then
          Typenavn := Typenavn + ' (med Delphi-bildehode)';
      except
        on E: Exception do
        begin
          ErBilde := False;
          Typenavn := Typenavn + ' som ikke kan leses (' + E.Message + ')';
        end;
      end;
    finally
      M.Free;
    end;
  end
  else if Typenavn = 'Binærdata' then
  begin
    { Tekst? Ingen nullbyte og nesten ingen kontrolltegn. }
    SetLength(S, N);
    if N > 0 then
      Move(Data[0], S[1], N);
    Kontroll := 0;
    for I := 1 to N do
      if (S[I] < #32) and not (S[I] in [#9, #10, #12, #13]) then
        Inc(Kontroll);
    if (N > 0) and (Pos(#0, TrimRight(S)) = 0) and (Kontroll * 100 <= N) then
      ErTekst := True;
    if ErTekst then
    begin
      Win1252 := FindInvalidUTF8Codepoint(PChar(S), N) >= 0;
      if Copy(S, 1, 5) = '{\rtf' then
      begin
        Typenavn := 'RTF-tekst';
        Endelse := '.rtf';
      end
      else
      begin
        Typenavn := 'Tekst';
        Endelse := '.txt';
      end;
    end;
  end;

  Info.Caption := Navn + ':  ' + Typenavn + ', ' + StorrelseTekst(N);
  if ErTekst then
  begin
    if Win1252 then
      Varsel.Caption := 'Teksten er ikke gyldig UTF-8 og er lest som Windows-1252 (ANSI).'
    else
      Varsel.Caption := '';
  end
  else if not ErBilde then
    Varsel.Caption := 'Binærdata som Fbverktoy ikke kan vise, derfor hex. ' +
      'Bruk «Åpne i program» for å se det.';
  Varsel.Visible := Varsel.Caption <> '';
  if Varsel.Visible then
    Topp.Height := 54;
  KnappBilde.Enabled := ErBilde;
  KnappTekst.Enabled := N > 0;
end;

function TBlobVindu.SomTekst: string;
var
  S: RawByteString;
begin
  SetLength(S, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], S[1], Length(Data));
  if Win1252 or (FindInvalidUTF8Codepoint(PChar(S), Length(S)) >= 0) then
    Result := CP1252ToUTF8(S)
  else
    Result := S;
  { Nullbyte og andre kontrolltegn vises som punktum, så editoren ikke kutter teksten. }
  Result := StringReplace(Result, #0, '.', [rfReplaceAll]);
end;

function TBlobVindu.SomHex: string;
const
  Maks = 1024 * 1024;
var
  Linjer: TStringList;
  I, J, N: Integer;
  Hex, Asc: string;
begin
  N := Length(Data);
  if N > Maks then
    N := Maks;
  Linjer := TStringList.Create;
  try
    I := 0;
    while I < N do
    begin
      Hex := '';
      Asc := '';
      for J := I to I + 15 do
      begin
        if J < N then
        begin
          Hex := Hex + IntToHex(Data[J], 2) + ' ';
          if (Data[J] >= 32) and (Data[J] < 127) then
            Asc := Asc + Chr(Data[J])
          else
            Asc := Asc + '.';
        end
        else
          Hex := Hex + '   ';
        if J = I + 7 then
          Hex := Hex + ' ';
      end;
      Linjer.Add(IntToHex(I, 8) + '  ' + Hex + ' ' + Asc);
      Inc(I, 16);
    end;
    if Length(Data) > Maks then
      Linjer.Add('… bare den første megabyten vises. Bruk «Lagre som …» for resten.');
    Result := Linjer.Text;
  finally
    Linjer.Free;
  end;
end;

procedure TBlobVindu.SettBryting;
begin
  { Linjebryting bare for tekst. Hex har faste linjer på 16 byte. }
  BrytValg.Enabled := Visning = bvTekst;
  if (Visning = bvTekst) and BrytValg.Checked then
  begin
    if Bryting = nil then
      Bryting := TLazSynEditLineWrapPlugin.Create(Tekst);
  end
  else
    FreeAndNil(Bryting);
end;

procedure TBlobVindu.BrytClick(Sender: TObject);
begin
  SettBryting;
end;

procedure TBlobVindu.Vis(Hvordan: TBlobVisning);
begin
  Visning := Hvordan;
  Bilde.Visible := Hvordan = bvBilde;
  Tekst.Visible := Hvordan <> bvBilde;
  if Hvordan = bvTekst then
  begin
    Tekst.Text := SomTekst;
    Tekst.Options := Tekst.Options - [eoScrollPastEol];
  end
  else if Hvordan = bvHex then
    Tekst.Text := SomHex;
  KnappBilde.Font.Style := [];
  KnappTekst.Font.Style := [];
  KnappHex.Font.Style := [];
  case Hvordan of
    bvBilde: KnappBilde.Font.Style := [fsBold];
    bvTekst: KnappTekst.Font.Style := [fsBold];
    bvHex: KnappHex.Font.Style := [fsBold];
  end;
  SettBryting;
end;

procedure TBlobVindu.BildeClick(Sender: TObject);
begin
  Vis(bvBilde);
end;

procedure TBlobVindu.TekstClick(Sender: TObject);
begin
  Vis(bvTekst);
end;

procedure TBlobVindu.HexClick(Sender: TObject);
begin
  Vis(bvHex);
end;

procedure SkrivBytes(const Fil: string; const Bytes: TBytes; Fra: Integer);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Fil, fmCreate);
  try
    if Length(Bytes) > Fra then
      F.WriteBuffer(Bytes[Fra], Length(Bytes) - Fra);
  finally
    F.Free;
  end;
end;

procedure TBlobVindu.LagreClick(Sender: TObject);
var
  Dialog: TSaveDialog;
begin
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Title := 'Lagre innholdet i ' + Navn;
    Dialog.FileName := LowerCase(Navn) + Endelse;
    Dialog.InitialDir := GetUserDir;
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if Dialog.Execute then
    begin
      { Bildet lagres uten Delphi-hodet, så det kan åpnes i vanlige program. }
      SkrivBytes(Dialog.FileName, Data, Start);
      Info.Caption := Navn + ':  lagret i ' + Dialog.FileName;
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TBlobVindu.ApneClick(Sender: TObject);
var
  Fil: string;
begin
  { Skrives til en midlertidig fil og åpnes med programmet som er valgt for filtypen. }
  Fil := GetTempFileName(GetTempDir(False), 'fbverktoy_') + Endelse;
  SkrivBytes(Fil, Data, Start);
  if not OpenDocument(Fil) then
    ShowMessage('Fant ikke noe program som kan åpne ' + Endelse + '-filer.' + LineEnding +
      'Filen ligger i ' + Fil);
end;



const
  { Rekkefølgen her er rekkefølgen LagIkoner tegner i. }
  ikServere = 0;
  ikVert = 1;
  ikDatabase = 2;
  ikDatabaseInne = 3;
  ikDomene = 4;
  ikTabell = 5;
  ikView = 6;
  ikProsedyre = 7;
  ikFunksjon = 8;
  ikEkstern = 9;
  ikPakke = 10;
  ikGenerator = 11;
  ikUnntak = 12;
  ikTrigger = 13;
  ikIndeks = 14;
  ikRolle = 15;
  ikMetadata = 16;
  ikBokstav = 17;
  { Typebokstaver på domener, som i ibtool. Ett ikon per bokstav fra ikBokstav. }
  Bokstaver = 'CNEFDTSLB?';
  { Knappene for Kjør, Commit og Rollback kommer etter bokstavene. }
  ikKjor = ikBokstav + Length(Bokstaver);
  ikCommit = ikKjor + 1;
  ikRollback = ikKjor + 2;
  { Verktøylinjen øverst, som i ibtool. }
  ikNyFil = ikKjor + 3;
  ikApne = ikKjor + 4;
  ikLagre = ikKjor + 5;
  ikSkrivUt = ikKjor + 6;
  ikKlipp = ikKjor + 7;
  ikKopier = ikKjor + 8;
  ikLimInn = ikKjor + 9;
  ikAngre = ikKjor + 10;
  ikEksempler = ikKjor + 11;
  ikVertInne = ikKjor + 12;
  { Undertreet under tabeller og domener. Ikonene er pikslene fra ibtool. }
  ikIkkeNull = ikKjor + 13;
  ikBeregnet = ikIkkeNull + 1;
  ikSjekk = ikIkkeNull + 2;
  ikStandard = ikIkkeNull + 3;
  ikReferanse = ikIkkeNull + 4;
  ikType = ikIkkeNull + 5;
  ikTegnsett = ikIkkeNull + 6;
  ikSortering = ikIkkeNull + 7;
  ikFelter = ikIkkeNull + 8;
  ikPrimaerGruppe = ikIkkeNull + 9;
  ikUnikGruppe = ikIkkeNull + 10;
  ikFremmedGruppe = ikIkkeNull + 11;
  ikSjekkGruppe = ikIkkeNull + 12;
  ikIndeksStig = ikIkkeNull + 13;
  ikIndeksSynk = ikIkkeNull + 14;
  ikIndeksUnik = ikIkkeNull + 15;
  ikIndeksUnikSynk = ikIkkeNull + 16;
  { Seks triggerikoner: før insert, update, delete, så etter insert, update, delete. }
  ikTriggerFor = ikIkkeNull + 17;
  { Felt: typebokstav med merke, seks per bokstav (se Merke*). }
  ikFelt = ikTriggerFor + 6;
  { Merkene foran typebokstaven, som i ibtool: blå primærnøkkel, grønn unik,
    gul fremmednøkkel, og to firkanter når feltet er begge deler. }
  MerkeIngen = 0;
  MerkeFremmed = 1;
  MerkePrimaer = 2;
  MerkePrimaerFremmed = 3;
  MerkeUnik = 4;
  MerkeUnikFremmed = 5;
  { Etter feltikonene: System-noden under databasen (del 2 i lag_piksler.py). }
  ikSystem = ikFelt + Length(Bokstaver) * 6;
  ikStatistikk = ikSystem + 1;
  ikValgPa = ikSystem + 2;
  ikValgAv = ikSystem + 3;
  ikBrukere = ikSystem + 4;
  ikBruker = ikSystem + 5;
  ikSikkerhet = ikSystem + 6;

function TypeBokstav(FeltType, Skala: Integer): Char;
begin
  case FeltType of
    7, 8, 9, 16, 26:
      if Skala < 0 then
        Result := 'N'
      else
        Result := 'E';
    24, 25: Result := 'N';
    10, 11, 27: Result := 'F';
    12: Result := 'D';
    13, 28: Result := 'T';
    29, 35: Result := 'S';
    14, 37, 40: Result := 'C';
    23: Result := 'L';
    261: Result := 'B';
  else
    Result := '?';
  end;
end;

function BokstavNavn(B: Char): string;
begin
  case B of
    'C': Result := 'tekst';
    'N': Result := 'desimaltall';
    'E': Result := 'heltall';
    'F': Result := 'flyttall';
    'D': Result := 'dato';
    'T': Result := 'tid';
    'S': Result := 'tidsstempel';
    'L': Result := 'boolsk';
    'B': Result := 'blob';
  else
    Result := 'ukjent type';
  end;
end;

function SqlNavn(const Navn: string): string;
var
  I: Integer;
  Enkel: Boolean;
begin
  { Navn som ikke trenger anførselstegn, skrives uten. }
  Enkel := (Navn <> '') and (Navn[1] in ['A'..'Z']);
  for I := 1 to Length(Navn) do
    if not (Navn[I] in ['A'..'Z', '0'..'9', '_', '$']) then
      Enkel := False;
  if Enkel then
    Result := Navn
  else
    Result := '"' + StringReplace(Navn, '"', '""', [rfReplaceAll]) + '"';
end;

function SqlStreng(const S: string): string;
begin
  Result := '''' + StringReplace(S, '''', '''''', [rfReplaceAll]) + '''';
end;

function EnLinje(const S: string): string;
var
  I: Integer;
begin
  { Linjeskift og tabulatorer blir mellomrom, og doble mellomrom fjernes. }
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in [#9, #10, #13] then
      Result[I] := ' ';
  while Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  Result := Trim(Result);
end;

function UtenOrd(const Kilde, Nokkelord: string): string;
begin
  { Fjerner et ledende nøkkelord, for eksempel DEFAULT eller CHECK. }
  Result := Trim(Kilde);
  if SameText(Copy(Result, 1, Length(Nokkelord)), Nokkelord) and
     ((Length(Result) = Length(Nokkelord)) or
      (Result[Length(Nokkelord) + 1] in [' ', #9, #10, #13, '('])) then
    Result := Trim(Copy(Result, Length(Nokkelord) + 1, MaxInt));
end;

function TypeTekst(const T: TTypeInfo): string;
  function Tall(const Navn: string; StdPresisjon: Integer): string;
  var
    P: Integer;
  begin
    if (T.Undertype in [1, 2]) or (T.Skala < 0) then
    begin
      P := T.Presisjon;
      if P = 0 then
        P := StdPresisjon;
      if T.Undertype = 2 then
        Result := 'DECIMAL'
      else
        Result := 'NUMERIC';
      Result := Result + '(' + IntToStr(P) + ', ' + IntToStr(-T.Skala) + ')';
    end
    else
      Result := Navn;
  end;
begin
  case T.Typ of
    7: Result := Tall('SMALLINT', 4);
    8: Result := Tall('INTEGER', 9);
    16: Result := Tall('BIGINT', 18);
    26: Result := Tall('INT128', 38);
    9: Result := 'QUAD';
    10: Result := 'FLOAT';
    11, 27: Result := Tall('DOUBLE PRECISION', 15);
    12: Result := 'DATE';
    13: Result := 'TIME';
    28: Result := 'TIME WITH TIME ZONE';
    35: Result := 'TIMESTAMP';
    29: Result := 'TIMESTAMP WITH TIME ZONE';
    14: Result := 'CHAR(' + IntToStr(T.Lengde) + ')';
    37: Result := 'VARCHAR(' + IntToStr(T.Lengde) + ')';
    40: Result := 'CSTRING(' + IntToStr(T.Lengde) + ')';
    23: Result := 'BOOLEAN';
    24: Result := 'DECFLOAT(16)';
    25: Result := 'DECFLOAT(34)';
    261:
      case T.Undertype of
        0: Result := 'BLOB SUB_TYPE BINARY';
        1: Result := 'BLOB SUB_TYPE TEXT';
      else
        Result := 'BLOB SUB_TYPE ' + IntToStr(T.Undertype);
      end;
  else
    Result := 'ukjent type ' + IntToStr(T.Typ);
  end;
end;

function HarTegnsett(const T: TTypeInfo): Boolean;
begin
  Result := (T.Typ in [14, 37, 40]) or ((T.Typ = 261) and (T.Undertype = 1));
end;

procedure DelSti(const Sti: string; out Vert, Fil: string);
var
  P: Integer;
begin
  { vert:/sti, vert/port:/sti, inet://vert/sti, eller bare /sti (lokal). }
  P := Pos('://', Sti);
  if P > 0 then
  begin
    Fil := Copy(Sti, P + 3, MaxInt);
    P := Pos('/', Fil);
    if P > 0 then
    begin
      Vert := Copy(Fil, 1, P - 1);
      Fil := Copy(Fil, P, MaxInt);
    end
    else
      Vert := 'Lokal';
    Exit;
  end;
  P := Pos(':', Sti);
  if P > 2 then
  begin
    Vert := Copy(Sti, 1, P - 1);
    Fil := Copy(Sti, P + 1, MaxInt);
  end
  else
  begin
    Vert := 'Lokal';
    Fil := Sti;
  end;
end;

function DatabaseTekst(T: TTilkobling): string;
var
  Vert, Fil, Navn: string;
begin
  DelSti(T.Sti, Vert, Fil);
  Navn := ExtractFileName(Fil);
  if Navn = '' then
    Navn := Fil;
  if SameText(T.Navn, Navn) or SameText(T.Navn, ChangeFileExt(Navn, '')) then
    Result := Navn
  else
    Result := T.Navn + '  (' + Navn + ')';
end;

function Sitat(const Navn: string): string;
begin
  Result := '"' + StringReplace(Navn, '"', '""', [rfReplaceAll]) + '"';
end;

function DelLinje(const Linje: string; out Nokkel, Verdi: string): Boolean;
var
  P: Integer;
begin
  P := Pos(':', Linje);
  Result := P > 0;
  if not Result then
    Exit;
  Nokkel := LowerCase(Trim(Copy(Linje, 1, P - 1)));
  Verdi := Trim(Copy(Linje, P + 1, MaxInt));
end;

procedure THovedForm.FormCreate(Sender: TObject);
begin
  KeyPreview := True;
  Caption := 'Fbverktoy';
  Tilkoblinger := TObjectList.Create(True);
  Eksempler := TObjectList.Create(True);
  { Standardvalg under System: vanlig statistikk, og validering som bare leser. }
  StatValg := ',-d,-i,';
  ValValg := ',-v,-full,-n,';
  DB := TIBDatabase.Create(Self);
  TR := TIBTransaction.Create(Self);
  Q := TIBQuery.Create(Self);
  Extract := TIBExtract.Create(Self);
  DB.LoginPrompt := False;
  DB.SQLDialect := 3;
  DB.DefaultTransaction := TR;
  TR.DefaultDatabase := DB;
  TR.Params.Add('read_committed');
  TR.Params.Add('rec_version');
  TR.Params.Add('nowait');
  Q.Database := DB;
  Q.Transaction := TR;
  { Teksten sendes slik den står. Med ParamCheck bytter IBX :navn ut med ?,
    og da stemmer ikke kolonnene Firebird rapporterer med teksten i vinduet. }
  Q.ParamCheck := False;
  Extract.Database := DB;
  Extract.Transaction := TR;
  Extract.ShowSystem := False;
  OnResize := FormResize;
  OnCloseQuery := FormCloseQuery;
  ByggVindu;
  LesTilkoblinger;
  LesEksempler;
  ByggTre;
  OppdaterKnapper;
  SettStatus('Ingen tilkobling');
  OppdaterPosisjon;
  OppdaterVerktoy;
  FormResize(nil);
end;

procedure THovedForm.FormResize(Sender: TObject);
var
  Bredde: Integer;
begin
  if (Status = nil) or (Status.Panels.Count < 2) then
    Exit;
  Bredde := Status.ClientWidth - Status.Panels[1].Width;
  if Bredde < 80 then
    Bredde := 80;
  Status.Panels[0].Width := Bredde;
end;

procedure THovedForm.FormDestroy(Sender: TObject);
begin
  Application.RemoveAsyncCalls(Self);
  KobleFra;
  Eksempler.Free;
  Tilkoblinger.Free;
end;

procedure THovedForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { Ctrl+K Ctrl+C og Ctrl+K Ctrl+U som i Visual Studio. }
  if VenterPaK then
  begin
    VenterPaK := False;
    if (ssCtrl in Shift) and (Key in [Ord('C'), Ord('U')]) and SqlTekst.Focused then
    begin
      if Key = Ord('C') then
        KommenterLinjer(-1)
      else
        KommenterLinjer(1);
      Key := 0;
      Exit;
    end;
  end;
  if (Key = 120) and KnappKjor.Enabled then
  begin
    KjorSQL;
    Key := 0;
  end
  else if SqlTekst.Focused and (ssCtrl in Shift) and not (ssAlt in Shift) and
    ((Key = VK_DIVIDE) or ((Key = VK_OEM_2) and not (ssShift in Shift)) or
     ((Key = Ord('7')) and (ssShift in Shift))) then
  begin
    { Ctrl+/ slår -- av og på. På norsk tastatur er / Shift+7, altså Ctrl+Shift+7.
      / på talltastaturet virker også. }
    KommenterLinjer(0);
    Key := 0;
  end
  else if SqlTekst.Focused and (Shift = [ssShift, ssAlt]) and (Key = Ord('A')) then
  begin
    BlokkClick(nil);
    Key := 0;
  end
  else if SqlTekst.Focused and (Shift = [ssCtrl]) and (Key = Ord('K')) then
  begin
    VenterPaK := True;
    Key := 0;
  end
  else if Shift = [ssCtrl] then
    case Key of
      Ord('S'):
        begin
          LagreClick(nil);
          Key := 0;
        end;
      Ord('O'):
        begin
          ApneClick(nil);
          Key := 0;
        end;
      Ord('P'):
        begin
          SkrivUtClick(nil);
          Key := 0;
        end;
    end;
end;

procedure THovedForm.SettSqlFarger(H: TSynSQLSyn);
begin
  { colorsql.ini: rem grønn, tekst blå, funksjoner lime, nøkkelord røde, typer lilla.
    sqlInterbase6 er listen som skiller de tre ordgruppene, med GEN_ID som funksjon. }
  H.SQLDialect := sqlInterbase6;
  H.CommentAttri.Foreground := clGreen;
  H.CommentAttri.Style := [fsBold];
  H.StringAttri.Foreground := clBlue;
  H.StringAttri.Style := [fsBold];
  H.FunctionAttri.Foreground := clLime;
  H.FunctionAttri.Style := [fsBold];
  H.KeyAttri.Foreground := clRed;
  H.KeyAttri.Style := [];
  H.DataTypeAttri.Foreground := clFuchsia;
  H.DataTypeAttri.Style := [];
  H.IdentifierAttri.Foreground := clBlack;
end;

procedure THovedForm.KlareEditor(Ed: TSynEdit);
begin
  Ed.Font.Name := 'Monospace';
  Ed.Font.Size := 10;
  Ed.Font.Color := clBlack;
  Ed.Color := clWhite;
  Ed.Options := Ed.Options + [eoHideRightMargin, eoScrollPastEol];
  Ed.TabWidth := 2;
end;

procedure THovedForm.ByggVindu;
  function VerktoyKnapp(Ikon, Venstre: Integer; const Tips: string;
    Hendelse: TNotifyEvent): TSpeedButton;
  begin
    Result := TSpeedButton.Create(Self);
    Result.Parent := Verktoy;
    Result.SetBounds(Venstre, 2, 30, 28);
    Result.Flat := True;
    Result.Images := Bilder;
    Result.ImageIndex := Ikon;
    Result.DisabledImageIndex := Ikon + IkonAntall;
    Result.Hint := Tips;
    Result.ShowHint := True;
    Result.OnClick := Hendelse;
  end;
  procedure Skille(Venstre: Integer);
  begin
    with TBevel.Create(Self) do
    begin
      Parent := Verktoy;
      Shape := bsLeftLine;
      SetBounds(Venstre, 4, 2, 24);
    end;
  end;
begin
  LagIkoner;

  { Verktøylinjen som i ibtool: fil, utskrift og redigering. }
  Verktoy := TPanel.Create(Self);
  Verktoy.Parent := Self;
  Verktoy.Align := alTop;
  Verktoy.Height := 32;
  Verktoy.BevelOuter := bvNone;
  KnappNyFil := VerktoyKnapp(ikNyFil, 4, 'Nytt SQL-vindu', NyFilClick);
  KnappApne := VerktoyKnapp(ikApne, 34, 'Åpne SQL-fil (Ctrl+O)', ApneClick);
  KnappLagre := VerktoyKnapp(ikLagre, 64, 'Lagre SQL-fil (Ctrl+S)', LagreClick);
  KnappSkrivUt := VerktoyKnapp(ikSkrivUt, 94, 'Skriv ut (Ctrl+P)', SkrivUtClick);
  Skille(128);
  KnappKlipp := VerktoyKnapp(ikKlipp, 134, 'Klipp ut (Ctrl+X)', KlippClick);
  KnappKopier := VerktoyKnapp(ikKopier, 164, 'Kopier (Ctrl+C)', KopierClick);
  KnappLimInn := VerktoyKnapp(ikLimInn, 194, 'Lim inn (Ctrl+V)', LimInnClick);
  KnappAngre := VerktoyKnapp(ikAngre, 224, 'Angre (Ctrl+Z)', AngreClick);
  Skille(258);
  KnappKjor := VerktoyKnapp(ikKjor, 264, 'Kjør SQL (F9)', KjorClick);
  KnappCommit := VerktoyKnapp(ikCommit, 294, 'Commit', CommitClick);
  KnappRollback := VerktoyKnapp(ikRollback, 324, 'Rollback', RollbackClick);
  Skille(358);
  KnappEksempler := VerktoyKnapp(ikEksempler, 364, 'SQL-eksempler', EksemplerClick);
  EksempelMeny := TPopupMenu.Create(Self);

  Status := TStatusBar.Create(Self);
  Status.Parent := Self;
  Status.Align := alBottom;
  Status.SimplePanel := False;
  with Status.Panels.Add do
    Width := 900;
  with Status.Panels.Add do
  begin
    Width := 240;
    Alignment := taRightJustify;
  end;

  Tre := TTreeView.Create(Self);
  Tre.Parent := Self;
  Tre.Align := alLeft;
  Tre.Width := 280;
  Tre.ReadOnly := True;
  Tre.Options := Tre.Options + [tvoNoDoubleClickExpand];
  Tre.Images := Bilder;
  Tre.OnExpanding := TreExpanding;
  Tre.OnChange := TreChange;
  Tre.OnDblClick := TreDblClick;
  Tre.OnClick := TreKlikk;
  Tre.OnKeyPress := TreTast;
  Tre.OnDeletion := TreDeletion;
  Tre.OnContextPopup := TreMeny;
  Meny := TPopupMenu.Create(Self);

  Deler := TSplitter.Create(Self);
  Deler.Parent := Self;
  Deler.Align := alLeft;
  Deler.Left := 280;
  Deler.Width := 6;

  Sider := TPageControl.Create(Self);
  Sider.Parent := Self;
  Sider.Align := alClient;
  Sider.OnChange := SideByttet;

  SideSQL := TTabSheet.Create(Self);
  SideSQL.PageControl := Sider;
  SideSQL.Caption := 'SQL';
  SideMeta := TTabSheet.Create(Self);
  SideMeta.PageControl := Sider;
  SideMeta.Caption := 'Metadata';

  SqlFarge := TSynSQLSyn.Create(Self);
  SettSqlFarger(SqlFarge);
  SqlTekst := TSynEdit.Create(Self);
  SqlTekst.Parent := SideSQL;
  SqlTekst.Align := alTop;
  SqlTekst.Height := 220;
  SqlTekst.Top := 40;
  KlareEditor(SqlTekst);
  SqlTekst.Highlighter := SqlFarge;
  SqlTekst.OnStatusChange := SqlEndret;
  LagSqlMeny;

  { Delelinjen mellom SQL-vinduet og resultatet kan dras opp og ned. }
  DelerSql := TSplitter.Create(Self);
  DelerSql.Parent := SideSQL;
  DelerSql.Align := alTop;
  DelerSql.Top := 300;
  DelerSql.Height := 6;
  DelerSql.MinSize := 60;

  { Linjalen fra ibtool: kolonnetall over SQL-vinduet og en svart blokk
    der markøren står. Ligger øverst i SQL-fanen. }
  Linjal := TPaintBox.Create(Self);
  Linjal.Parent := SideSQL;
  Linjal.Align := alTop;
  Linjal.Top := 0;
  Linjal.Font.Assign(SqlTekst.Font);
  Linjal.Height := SqlTekst.LineHeight + 4;
  Linjal.OnPaint := LinjalTegn;

  Rutenett := TDBGrid.Create(Self);
  Rutenett.Parent := SideSQL;
  Rutenett.Align := alClient;
  Rutenett.ReadOnly := True;
  Rutenett.Options := Rutenett.Options + [dgRowSelect, dgAlwaysShowSelection, dgTitles];
  Kilde := TDataSource.Create(Self);
  Kilde.DataSet := Q;
  Rutenett.DataSource := Kilde;
  Rutenett.OnDblClick := RutenettDblClick;
  Rutenett.Hint := 'Dobbeltklikk på et felt for å se hele innholdet (tekst, bilde eller binærdata)';
  Rutenett.ShowHint := True;

  MetaFarge := TSynSQLSyn.Create(Self);
  SettSqlFarger(MetaFarge);
  MetaLinjal := TPaintBox.Create(Self);
  MetaLinjal.Parent := SideMeta;
  MetaLinjal.Align := alTop;
  MetaLinjal.OnPaint := LinjalTegn;
  MetaTekst := TSynEdit.Create(Self);
  MetaTekst.Parent := SideMeta;
  MetaTekst.Align := alClient;
  MetaTekst.ReadOnly := True;
  KlareEditor(MetaTekst);
  MetaTekst.Highlighter := MetaFarge;
  MetaTekst.OnStatusChange := MetaEndret;
  MetaLinjal.Font.Assign(MetaTekst.Font);
  MetaLinjal.Height := MetaTekst.LineHeight + 4;
end;

function THovedForm.IniFil: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'fbverktoy.ini';
end;

function THovedForm.EksempelFil: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'eksempler.sql';
end;

procedure THovedForm.LesTilkoblinger;
var
  Fil: TStringList;
  I: Integer;
  Linje, Nokkel, Verdi: string;
  T: TTilkobling;
begin
  Tilkoblinger.Clear;
  { Tilkoblingene (maskiner, stier og passord) ligger bare i fbverktoy.ini.
    Uten den starter treet tomt: høyreklikk på Servere og velg Ny database. }
  if not FileExists(IniFil) then
    Exit;
  Fil := TStringList.Create;
  T := nil;
  try
    Fil.LoadFromFile(IniFil);
    for I := 0 to Fil.Count - 1 do
    begin
      Linje := Trim(Fil[I]);
      if Linje = '' then
        Continue;
      if Linje[1] = '#' then
        Continue;
      if not DelLinje(Linje, Nokkel, Verdi) then
        Continue;
      if Nokkel = 'navn' then
      begin
        if T <> nil then
          Tilkoblinger.Add(T);
        T := TTilkobling.Create;
        T.Navn := Verdi;
        T.Tegnsett := 'UTF8';
      end
      else if T = nil then
        Continue
      else if Nokkel = 'sti' then
        T.Sti := Verdi
      else if Nokkel = 'bruker' then
        T.Bruker := Verdi
      else if Nokkel = 'passord' then
        T.Passord := Verdi
      else if Nokkel = 'tegnsett' then
        T.Tegnsett := Verdi;
    end;
    if T <> nil then
      Tilkoblinger.Add(T);
  finally
    Fil.Free;
  end;
end;

procedure THovedForm.SkrivTilkoblinger;
var
  Fil: TStringList;
  I: Integer;
  T: TTilkobling;
begin
  Fil := TStringList.Create;
  try
    Fil.Add('# Tilkoblinger for Fbverktoy. Passordet ligger i denne filen.');
    for I := 0 to Tilkoblinger.Count - 1 do
    begin
      T := TTilkobling(Tilkoblinger[I]);
      if I > 0 then
        Fil.Add('');
      Fil.Add('navn : ' + T.Navn);
      Fil.Add('sti : ' + T.Sti);
      Fil.Add('bruker : ' + T.Bruker);
      Fil.Add('passord : ' + T.Passord);
      Fil.Add('tegnsett : ' + T.Tegnsett);
    end;
    Fil.SaveToFile(IniFil);
    fpchmod(IniFil, &600);
  finally
    Fil.Free;
  end;
end;

procedure THovedForm.LeggEksempel(const Navn, Sql: string);
var
  E: TEksempel;
begin
  E := TEksempel.Create;
  E.Navn := Navn;
  E.Sql := Sql;
  Eksempler.Add(E);
end;

procedure THovedForm.LagStandardEksempler;
begin
  Eksempler.Clear;
  LeggEksempel('Siste generatorverdi',
    'select gen_id("GENERATORNAVN", 0) from rdb$database');
  LeggEksempel('Tabeller',
    'select trim(rdb$relation_name) as tabell' + LineEnding +
    'from rdb$relations' + LineEnding +
    'where coalesce(rdb$system_flag, 0) = 0' + LineEnding +
    '  and rdb$view_blr is null' + LineEnding +
    'order by 1');
  LeggEksempel('Views',
    'select trim(rdb$relation_name) as visning' + LineEnding +
    'from rdb$relations' + LineEnding +
    'where coalesce(rdb$system_flag, 0) = 0' + LineEnding +
    '  and rdb$view_blr is not null' + LineEnding +
    'order by 1');
  LeggEksempel('Felter i en tabell',
    'select trim(rdb$field_name) as felt, rdb$field_position as posisjon' + LineEnding +
    'from rdb$relation_fields' + LineEnding +
    'where rdb$relation_name = ''TABELL''' + LineEnding +
    'order by rdb$field_position');
  LeggEksempel('Indekser på en tabell',
    'select trim(rdb$index_name) as indeks, rdb$unique_flag as unik' + LineEnding +
    'from rdb$indices' + LineEnding +
    'where rdb$relation_name = ''TABELL''' + LineEnding +
    'order by 1');
  LeggEksempel('Triggere på en tabell',
    'select trim(rdb$trigger_name) as triggernavn, rdb$trigger_type' + LineEnding +
    'from rdb$triggers' + LineEnding +
    'where rdb$relation_name = ''TABELL''' + LineEnding +
    'order by rdb$trigger_sequence, 1');
  LeggEksempel('Brukere',
    'select distinct trim(rdb$user) as bruker' + LineEnding +
    'from rdb$user_privileges' + LineEnding +
    'order by 1');
  SkrivEksempler;
end;

procedure THovedForm.LesEksempelFil;
var
  Fil, SQL: TStringList;
  I: Integer;
  Linje, Rent, Nokkel, Verdi: string;
  E: TEksempel;
  IBlokk: Boolean;
  procedure TaVare;
  var
    Tekst: string;
  begin
    Tekst := Trim(SQL.Text);
    if (E <> nil) and (Tekst <> '') then
    begin
      E.Sql := Tekst;
      Eksempler.Add(E);
      E := nil;
    end
    else
      FreeAndNil(E);
    SQL.Clear;
    IBlokk := False;
  end;
begin
  Eksempler.Clear;
  Fil := TStringList.Create;
  SQL := TStringList.Create;
  E := nil;
  IBlokk := False;
  try
    Fil.LoadFromFile(EksempelFil);
    for I := 0 to Fil.Count - 1 do
    begin
      Linje := Fil[I];
      Rent := Trim(Linje);
      if IBlokk then
      begin
        if Rent = '>>>' then
          TaVare
        else
          SQL.Add(Linje);
      end
      else if Rent = '' then
        Continue
      else if Rent[1] = '#' then
        Continue
      else if Rent = '<<<' then
      begin
        IBlokk := True;
        SQL.Clear;
      end
      else if DelLinje(Rent, Nokkel, Verdi) and (Nokkel = 'navn') then
      begin
        FreeAndNil(E);
        E := TEksempel.Create;
        E.Navn := Verdi;
      end;
    end;
    if IBlokk then
      TaVare
    else
      FreeAndNil(E);
  finally
    SQL.Free;
    Fil.Free;
  end;
end;

procedure THovedForm.LesEksempler;
begin
  if not FileExists(EksempelFil) then
    LagStandardEksempler
  else
    LesEksempelFil;
  FyllEksempler;
end;

procedure THovedForm.SkrivEksempler;
var
  Fil, Del: TStringList;
  I, J: Integer;
  E: TEksempel;
begin
  Fil := TStringList.Create;
  Del := TStringList.Create;
  try
    Fil.Add('# Eksempler for Fbverktoy.');
    Fil.Add('# navn :, deretter SQL mellom <<< og >>>.');
    for I := 0 to Eksempler.Count - 1 do
    begin
      E := TEksempel(Eksempler[I]);
      Fil.Add('');
      Fil.Add('navn : ' + E.Navn);
      Fil.Add('<<<');
      Del.Text := E.Sql;
      while (Del.Count > 0) and (Del[Del.Count - 1] = '') do
        Del.Delete(Del.Count - 1);
      for J := 0 to Del.Count - 1 do
        Fil.Add(Del[J]);
      Fil.Add('>>>');
    end;
    Fil.SaveToFile(EksempelFil);
  finally
    Del.Free;
    Fil.Free;
  end;
end;

procedure THovedForm.FyllEksempler;
var
  I: Integer;
  M, Slett: TMenuItem;
begin
  { Menyen under bokikonet: eksemplene, så lagre og slett. }
  EksempelMeny.Items.Clear;
  for I := 0 to Eksempler.Count - 1 do
  begin
    M := TMenuItem.Create(EksempelMeny);
    M.Caption := TEksempel(Eksempler[I]).Navn;
    M.Tag := I;
    M.OnClick := HentClick;
    EksempelMeny.Items.Add(M);
  end;
  if Eksempler.Count > 0 then
  begin
    M := TMenuItem.Create(EksempelMeny);
    M.Caption := '-';
    EksempelMeny.Items.Add(M);
  end;
  M := TMenuItem.Create(EksempelMeny);
  M.Caption := 'Lagre SQL som eksempel …';
  M.OnClick := LagreSqlClick;
  EksempelMeny.Items.Add(M);
  if Eksempler.Count > 0 then
  begin
    Slett := TMenuItem.Create(EksempelMeny);
    Slett.Caption := 'Slett eksempel';
    EksempelMeny.Items.Add(Slett);
    for I := 0 to Eksempler.Count - 1 do
    begin
      M := TMenuItem.Create(EksempelMeny);
      M.Caption := TEksempel(Eksempler[I]).Navn;
      M.Tag := I;
      M.OnClick := SlettSqlClick;
      Slett.Add(M);
    end;
  end;
end;

procedure THovedForm.EksemplerClick(Sender: TObject);
var
  P: TPoint;
begin
  P := KnappEksempler.ClientToScreen(Point(0, KnappEksempler.Height));
  EksempelMeny.PopUp(P.X, P.Y);
end;

function VerktoyProgram(const Navn: string): string;
begin
  { Firebird 5 i /opt/firebird først, ellers den som ligger i PATH. }
  Result := '/opt/firebird/bin/' + Navn;
  if not FileExists(Result) then
    Result := FindDefaultExecutablePath(Navn);
end;

function GbakProgram: string;
begin
  Result := VerktoyProgram('gbak');
end;

function THovedForm.KjorGbak(const Tittel: string; const Arg: array of string;
  T: TTilkobling): Boolean;
var
  Fil: string;
  Vindu: TGbakVindu;
begin
  Result := False;
  Fil := GbakProgram;
  if Fil = '' then
  begin
    ShowMessage('Fant ikke gbak. Installer Firebird-verktøyene, eller legg gbak i PATH.');
    Exit;
  end;
  Vindu := TGbakVindu.Lag(Self, Tittel, Fil, Arg, T.Bruker, T.Passord);
  try
    Vindu.ShowModal;
    Result := Vindu.Ok;
  finally
    Vindu.Free;
  end;
end;

function THovedForm.HarPassord(T: TTilkobling): Boolean;
begin
  Result := T.Passord <> '';
  if Result then
    Exit;
  Result := RedigerTilkobling(T, 'Passord for ' + T.Navn);
  if Result then
    SkrivTilkoblinger;
end;

procedure THovedForm.SikkerhetskopiClick(Sender: TObject);
var
  T: TTilkobling;
  Dialog: TSaveDialog;
  Vert, DbFil, Fil: string;
  Gjenkoble: Boolean;
begin
  { gbak kjøres på denne maskinen, så kopien havner her, også når databasen
    ligger på en annen server. }
  T := MenyTilkobling;
  if (T = nil) or not HarPassord(T) then
    Exit;
  DelSti(T.Sti, Vert, DbFil);
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Title := 'Sikkerhetskopi av ' + T.Navn;
    Dialog.Filter := 'Firebird-sikkerhetskopi (*.fbk)|*.fbk|Alle filer|*';
    Dialog.DefaultExt := 'fbk';
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    Dialog.FileName := ChangeFileExt(ExtractFileName(DbFil), '') + '_' +
      FormatDateTime('yyyy-mm-dd_hhnn', Now) + '.fbk';
    if (SisteKopi <> '') and DirectoryExists(ExtractFilePath(SisteKopi)) then
      Dialog.InitialDir := ExtractFilePath(SisteKopi)
    else
      Dialog.InitialDir := GetUserDir;
    if not Dialog.Execute then
      Exit;
    Fil := Dialog.FileName;
  finally
    Dialog.Free;
  end;
  { Lokal fil uten vertsnavn: Fbverktoy har Firebird innebygd og låser filen,
    så gbak slipper ikke inn. Vi kobler fra mens gbak kjører, og til igjen etterpå. }
  Gjenkoble := (T = Aktiv) and DB.Connected and SameText(Vert, 'Lokal');
  if Gjenkoble then
  begin
    if not HaandterUlagret then
      Exit;
    KobleFra;
  end
  else if (T = Aktiv) and Ulagret then
    ShowMessage('Endringer som ikke er lagret med commit, kommer ikke med i kopien.');
  if KjorGbak('Sikkerhetskopi av ' + T.Navn, ['-b', '-v', T.Sti, Fil], T) then
  begin
    SisteKopi := Fil;
    SettStatus('Sikkerhetskopi lagret: ' + Fil);
  end
  else
    SettStatus('Sikkerhetskopien feilet');
  if Gjenkoble then
    KobleTil(T);
end;

function ErDenneMaskinen(const Vert: string): Boolean;
var
  V: string;
begin
  V := LowerCase(Vert);
  Result := (V = 'lokal') or (V = 'localhost') or (V = '127.0.0.1') or
    (V = '::1') or (V = LowerCase(GetHostName));
end;

function NavnFraKopi(const Kopi: string): string;
var
  R: TRegExpr;
begin
  { infosystem4_2026-12-15_1028.fbk -> infosystem4.fdb. Tidsstempelet fra
    Sikkerhetskopi, og det som står etter det, tas bort. }
  Result := ChangeFileExt(ExtractFileName(Kopi), '');
  R := TRegExpr.Create('_\d{4}-\d{2}-\d{2}_\d{4}.*$');
  try
    Result := R.Replace(Result, '', False);
  finally
    R.Free;
  end;
  if Result = '' then
    Result := 'database';
  Result := Result + '.fdb';
end;

function THovedForm.TilkoblingPaVert(const Vert: string): TTilkobling;
var
  I: Integer;
  V, Fil: string;
begin
  Result := nil;
  for I := 0 to Tilkoblinger.Count - 1 do
  begin
    DelSti(TTilkobling(Tilkoblinger[I]).Sti, V, Fil);
    if SameText(V, Vert) then
      Exit(TTilkobling(Tilkoblinger[I]));
  end;
end;

procedure THovedForm.VelgKopiClick(Sender: TObject);
var
  Dialog: TOpenDialog;
begin
  if FraFelt = nil then
    Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := 'Velg sikkerhetskopi';
    Dialog.Filter := 'Firebird-sikkerhetskopi (*.fbk;*.gbk)|*.fbk;*.FBK;*.gbk;*.GBK|Alle filer|*';
    if FraFelt.Text <> '' then
      Dialog.InitialDir := ExtractFilePath(FraFelt.Text)
    else
      Dialog.InitialDir := GetUserDir;
    if Dialog.Execute then
    begin
      FraFelt.Text := Dialog.FileName;
      if NavnFelt <> nil then
        NavnFelt.Text := NavnFraKopi(Dialog.FileName);
      if (MappeFelt <> nil) and (VertFelt <> nil) and (MappeFelt.Text = '') and
         SameText(Trim(VertFelt.Text), 'Lokal') then
        MappeFelt.Text := ExtractFilePath(Dialog.FileName);
    end;
  finally
    Dialog.Free;
  end;
end;

procedure THovedForm.VelgMappeClick(Sender: TObject);
var
  Dialog: TSelectDirectoryDialog;
begin
  if (MappeFelt = nil) or (VertFelt = nil) then
    Exit;
  if not ErDenneMaskinen(Trim(VertFelt.Text)) then
  begin
    MessageDlg('Firebird kan ikke vise mappene på ' + Trim(VertFelt.Text) + '.' +
      LineEnding + LineEnding + 'Skriv mappen slik serveren ser den, for eksempel ' +
      '/var/lib/firebird/data', mtInformation, [mbOK], 0);
    Exit;
  end;
  Dialog := TSelectDirectoryDialog.Create(Self);
  try
    Dialog.Title := 'Mappe for den gjenopprettede databasen';
    if DirectoryExists(MappeFelt.Text) then
      Dialog.InitialDir := MappeFelt.Text
    else
      Dialog.InitialDir := GetUserDir;
    if Dialog.Execute then
      MappeFelt.Text := IncludeTrailingPathDelimiter(Dialog.FileName);
  finally
    Dialog.Free;
  end;
end;

procedure THovedForm.GjenopprettNyClick(Sender: TObject);
var
  Dialog: TForm;
  Vert, Kopi, Mappe, Navn, Bruker, Passord: TEdit;
  Mal, T: TTilkobling;
  Etikett: TLabel;
  V, Fil, KopiFil, TilSti, Skille, Tilkoblingsnavn: string;
  I, Nr: Integer;
  function Felt(const Tittel: string; Rad, Bredde: Integer; const Tips: string): TEdit;
  begin
    Etikett := TLabel.Create(Dialog);
    Etikett.Parent := Dialog;
    Etikett.Caption := Tittel;
    Etikett.SetBounds(12, Rad + 2, 120, 22);
    Result := TEdit.Create(Dialog);
    Result.Parent := Dialog;
    Result.SetBounds(136, Rad, Bredde, 26);
    Result.Hint := Tips;
    Result.ShowHint := True;
  end;
  procedure Knapp(Rad: Integer; const Tips: string; Hendelse: TNotifyEvent);
  begin
    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := '…';
      Hint := Tips;
      ShowHint := True;
      SetBounds(556, Rad - 1, 32, 28);
      OnClick := Hendelse;
    end;
  end;
begin
  { Ny database fra en sikkerhetskopi, på maskinen det er klikket på.
    Navnet kommer fra kopien, og tilkoblingen får samme navn. gbak lager
    en ny fil og stopper hvis den finnes, så ingenting overskrives. }
  V := MenyVert;
  if V = '' then
    V := 'Lokal';
  Mal := TilkoblingPaVert(V);
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := 'Gjenopprett database';
    Dialog.Position := poScreenCenter;
    Dialog.BorderStyle := bsDialog;
    Dialog.ClientWidth := 600;
    Dialog.ClientHeight := 268;

    Vert := Felt('Maskin', 14, 452,
      'Lokal betyr at filen åpnes direkte på denne maskinen');
    Vert.Text := V;
    Kopi := Felt('Sikkerhetskopi', 48, 414, 'Kopifilen på denne maskinen');
    Kopi.Text := SisteKopi;
    Knapp(48, 'Finn sikkerhetskopien', VelgKopiClick);
    Mappe := Felt('Mappe', 82, 414, 'Mappen slik serveren ser den');
    Knapp(82, 'Velg mappe på denne maskinen', VelgMappeClick);
    Navn := Felt('Databasenavn', 116, 452, 'Tilkoblingen får samme navn');
    Bruker := Felt('Bruker', 150, 200, '');
    Passord := Felt('Passord', 184, 200, '');
    Passord.PasswordChar := '*';
    if Mal <> nil then
    begin
      DelSti(Mal.Sti, V, Fil);
      Mappe.Text := ExtractFilePath(Fil);
      Bruker.Text := Mal.Bruker;
      Passord.Text := Mal.Passord;
    end
    else
      Bruker.Text := 'SYSDBA';
    if (Mappe.Text = '') and SameText(Vert.Text, 'Lokal') and (SisteKopi <> '') then
      Mappe.Text := ExtractFilePath(SisteKopi);
    if SisteKopi <> '' then
      Navn.Text := NavnFraKopi(SisteKopi);

    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := 'Gjenopprett';
      ModalResult := mrOk;
      Default := True;
      SetBounds(392, 226, 100, 28);
    end;
    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := 'Avbryt';
      ModalResult := mrCancel;
      Cancel := True;
      SetBounds(500, 226, 88, 28);
    end;

    FraFelt := Kopi;
    NavnFelt := Navn;
    MappeFelt := Mappe;
    VertFelt := Vert;
    if Dialog.ShowModal <> mrOk then
      Exit;

    V := Trim(Vert.Text);
    KopiFil := Trim(Kopi.Text);
    Fil := Trim(Navn.Text);
    if (V = '') or (KopiFil = '') or (Trim(Mappe.Text) = '') or (Fil = '') then
    begin
      ShowMessage('Maskin, sikkerhetskopi, mappe og databasenavn må fylles ut');
      Exit;
    end;
    if not FileExists(KopiFil) then
    begin
      ShowMessage('Finner ikke ' + KopiFil);
      Exit;
    end;
    if ExtractFileExt(Fil) = '' then
      Fil := Fil + '.fdb';
    { Mappen kan være en Windows-sti på serveren. }
    Skille := '/';
    if (Pos('\', Mappe.Text) > 0) and (Pos('/', Mappe.Text) = 0) then
      Skille := '\';
    TilSti := Trim(Mappe.Text);
    if TilSti[Length(TilSti)] <> Skille then
      TilSti := TilSti + Skille;
    TilSti := TilSti + Fil;
    if not SameText(V, 'Lokal') then
      TilSti := V + ':' + TilSti;

    T := TTilkobling.Create;
    T.Sti := TilSti;
    T.Bruker := Trim(Bruker.Text);
    T.Passord := Passord.Text;
    if Mal <> nil then
      T.Tegnsett := Mal.Tegnsett
    else
      T.Tegnsett := 'UTF8';
  finally
    FraFelt := nil;
    NavnFelt := nil;
    MappeFelt := nil;
    VertFelt := nil;
    Dialog.Free;
  end;

  if not KjorGbak('Gjenoppretter ' + TilSti, ['-c', '-v', KopiFil, TilSti], T) then
  begin
    T.Free;
    SettStatus('Gjenopprettingen feilet');
    Exit;
  end;

  { Tilkobling med databasens navn. Finnes navnet, får den et nummer. }
  Tilkoblingsnavn := ChangeFileExt(Fil, '');
  Nr := 1;
  repeat
    T.Navn := Tilkoblingsnavn;
    if Nr > 1 then
      T.Navn := Tilkoblingsnavn + ' (' + IntToStr(Nr) + ')';
    I := Tilkoblinger.Count - 1;
    while (I >= 0) and not SameText(TTilkobling(Tilkoblinger[I]).Navn, T.Navn) do
      Dec(I);
    Inc(Nr);
  until I < 0;
  Tilkoblinger.Add(T);
  SkrivTilkoblinger;
  SisteKopi := KopiFil;
  SettStatus('Gjenopprettet ' + TilSti);
  ByggTre(T);
  KobleTilMedPassord(T);
end;

procedure THovedForm.ErstattClick(Sender: TObject);
var
  T: TTilkobling;
  Dialog: TOpenDialog;
  KopiFil: string;
  Gjenkoble: Boolean;
begin
  { Går tilbake til en sikkerhetskopi: databasen beholder navn og sti,
    men innholdet byttes ut med kopien. }
  T := MenyTilkobling;
  if (T = nil) or not HarPassord(T) then
    Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := 'Erstatt ' + T.Navn + ' med sikkerhetskopi';
    Dialog.Filter := 'Firebird-sikkerhetskopi (*.fbk;*.gbk)|*.fbk;*.FBK;*.gbk;*.GBK|Alle filer|*';
    if SisteKopi <> '' then
      Dialog.InitialDir := ExtractFilePath(SisteKopi)
    else
      Dialog.InitialDir := GetUserDir;
    if not Dialog.Execute then
      Exit;
    KopiFil := Dialog.FileName;
  finally
    Dialog.Free;
  end;
  if QuestionDlg('Erstatte ' + T.Navn + '?',
    'Databasen ' + T.Navn + LineEnding + T.Sti + LineEnding + LineEnding +
    'erstattes med innholdet i' + LineEnding + KopiFil + LineEnding + LineEnding +
    'Alt som er endret etter at kopien ble tatt, går tapt.' + LineEnding +
    'gbak sletter databasen før den bygges opp igjen. Stopper gbak underveis, ' +
    'kan databasen være borte, så ta gjerne en sikkerhetskopi først.',
    mtWarning, [mrYes, 'Erstatt', mrCancel, 'Avbryt', 'IsDefault'], 0) <> mrYes then
    Exit;
  { Databasen kan ikke erstattes mens vi selv er koblet til den. }
  Gjenkoble := (T = Aktiv) and DB.Connected;
  if Gjenkoble then
  begin
    if not HaandterUlagret then
      Exit;
    KobleFra;
  end;
  if KjorGbak('Erstatter ' + T.Navn, ['-rep', '-v', KopiFil, T.Sti], T) then
  begin
    SisteKopi := KopiFil;
    SettStatus(T.Navn + ' er erstattet med ' + ExtractFileName(KopiFil));
  end
  else
    SettStatus('Erstatningen feilet. Se meldingene fra gbak: ' + T.Navn +
      ' kan være uendret eller ufullstendig.');
  if Gjenkoble then
    KobleTil(T);
end;

procedure THovedForm.VelgDatabaseClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Vert, Fil, Mappe: string;
begin
  { Firebird kan ikke vise filene på en annen server, så bare lokale filer
    kan velges. Kan vi ikke skrive til filen selv, går forbindelsen via
    serveren med localhost: foran stien. }
  if StiFelt = nil then
    Exit;
  DelSti(Trim(StiFelt.Text), Vert, Fil);
  if not ErDenneMaskinen(Vert) then
  begin
    MessageDlg('Databasen ligger på ' + Vert + '.' + LineEnding + LineEnding +
      'Firebird kan ikke vise filene på en annen server, så stien må skrives ' +
      'eller limes inn slik serveren ser den, for eksempel' + LineEnding +
      Vert + ':/var/lib/firebird/data/navn.fdb', mtInformation, [mbOK], 0);
    Exit;
  end;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := 'Velg databasefil';
    Dialog.Filter := 'Firebird-databaser (*.fdb;*.gdb)|*.fdb;*.FDB;*.gdb;*.GDB|Alle filer|*';
    Mappe := ExtractFilePath(Fil);
    if (Mappe = '') or not DirectoryExists(Mappe) then
      if DirectoryExists('/var/lib/firebird/data') then
        Mappe := '/var/lib/firebird/data'
      else if DirectoryExists('/var/lib/firebird') then
        Mappe := '/var/lib/firebird'
      else
        Mappe := GetUserDir;
    Dialog.InitialDir := Mappe;
    if not Dialog.Execute then
      Exit;
    Fil := Dialog.FileName;
  finally
    Dialog.Free;
  end;
  if (LowerCase(Vert) <> 'lokal') or (fpAccess(PChar(Fil), W_OK) <> 0) then
  begin
    if LowerCase(Vert) = 'lokal' then
      Vert := 'localhost';
    StiFelt.Text := Vert + ':' + Fil;
  end
  else
    StiFelt.Text := Fil;
end;

function THovedForm.RedigerTilkobling(T: TTilkobling; const Overskrift: string): Boolean;
var
  Dialog: TForm;
  Navn, Sti, Bruker, Passord, Tegnsett: TEdit;
  Etikett: TLabel;
  Ok, Avbryt: TButton;
  procedure Felt(const Tittel: string; Rad: Integer; Ut: TEdit; Hemmelig: Boolean);
  begin
    Etikett := TLabel.Create(Dialog);
    Etikett.Parent := Dialog;
    Etikett.Caption := Tittel;
    Etikett.SetBounds(12, Rad, 80, 22);
    Ut.Parent := Dialog;
    Ut.SetBounds(96, Rad - 2, 360, 26);
    if Hemmelig then
      Ut.PasswordChar := '*';
  end;
begin
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := Overskrift;
    Dialog.Position := poScreenCenter;
    Dialog.BorderStyle := bsDialog;
    Dialog.ClientWidth := 472;
    Dialog.ClientHeight := 230;
    Navn := TEdit.Create(Dialog);
    Sti := TEdit.Create(Dialog);
    Bruker := TEdit.Create(Dialog);
    Passord := TEdit.Create(Dialog);
    Tegnsett := TEdit.Create(Dialog);
    Felt('Navn', 16, Navn, False);
    Felt('Sti', 50, Sti, False);
    { Bla fram til en lokal databasefil. }
    Sti.Width := 322;
    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := '…';
      Hint := 'Finn en databasefil på denne maskinen';
      ShowHint := True;
      SetBounds(424, 47, 32, 28);
      OnClick := VelgDatabaseClick;
    end;
    StiFelt := Sti;
    Felt('Bruker', 84, Bruker, False);
    Felt('Passord', 118, Passord, True);
    Felt('Tegnsett', 152, Tegnsett, False);
    Navn.Text := T.Navn;
    Sti.Text := T.Sti;
    Bruker.Text := T.Bruker;
    Passord.Text := T.Passord;
    Tegnsett.Text := T.Tegnsett;
    Ok := TButton.Create(Dialog);
    Ok.Parent := Dialog;
    Ok.Caption := 'OK';
    Ok.ModalResult := mrOk;
    Ok.Default := True;
    Ok.SetBounds(276, 190, 88, 28);
    Avbryt := TButton.Create(Dialog);
    Avbryt.Parent := Dialog;
    Avbryt.Caption := 'Avbryt';
    Avbryt.ModalResult := mrCancel;
    Avbryt.Cancel := True;
    Avbryt.SetBounds(372, 190, 88, 28);
    Result := Dialog.ShowModal = mrOk;
    if Result then
    begin
      T.Navn := Trim(Navn.Text);
      T.Sti := Trim(Sti.Text);
      T.Bruker := Trim(Bruker.Text);
      T.Passord := Passord.Text;
      T.Tegnsett := Trim(Tegnsett.Text);
      if T.Tegnsett = '' then
        T.Tegnsett := 'UTF8';
      if (T.Navn = '') or (T.Sti = '') or (T.Bruker = '') then
      begin
        ShowMessage('Navn, sti og bruker må være fylt ut');
        Result := False;
      end;
    end;
  finally
    StiFelt := nil;
    Dialog.Free;
  end;
end;

procedure THovedForm.KobleTilMedPassord(T: TTilkobling);
begin
  if T = nil then
    Exit;
  if (Aktiv <> nil) and (T <> Aktiv) and not HaandterUlagret then
    Exit;
  if T.Passord = '' then
  begin
    if not RedigerTilkobling(T, 'Passord for ' + T.Navn) then
      Exit;
    SkrivTilkoblinger;
  end;
  KobleTil(T);
  { Feilet tilkoblingen, skal databasen likevel synes i treet. }
  if not DB.Connected then
    ByggTre(T);
end;

procedure THovedForm.KobleTilClick(Sender: TObject);
begin
  KobleTilMedPassord(MenyTilkobling);
end;

procedure THovedForm.KobleFraClick(Sender: TObject);
begin
  if not HaandterUlagret then
    Exit;
  KobleFra;
  SettStatus('Ingen tilkobling');
end;

procedure THovedForm.NyClick(Sender: TObject);
var
  T: TTilkobling;
begin
  { En ny database kobles til med en gang. Fra en vertsmaskin er navnet fylt inn. }
  T := TTilkobling.Create;
  T.Tegnsett := 'UTF8';
  T.Bruker := 'SYSDBA';
  if (MenyVert <> '') and (MenyVert <> 'Lokal') then
    T.Sti := MenyVert + ':';
  if not RedigerTilkobling(T, 'Ny database') then
  begin
    T.Free;
    Exit;
  end;
  Tilkoblinger.Add(T);
  SkrivTilkoblinger;
  ByggTre(T);
  KobleTilMedPassord(T);
end;

procedure THovedForm.EndreClick(Sender: TObject);
var
  T: TTilkobling;
begin
  T := MenyTilkobling;
  if T = nil then
    Exit;
  if T = Aktiv then
  begin
    if not HaandterUlagret then
      Exit;
    KobleFra;
  end;
  if RedigerTilkobling(T, 'Endre ' + T.Navn) then
    SkrivTilkoblinger;
  ByggTre(T);
end;

procedure THovedForm.SlettClick(Sender: TObject);
var
  T: TTilkobling;
begin
  T := MenyTilkobling;
  if T = nil then
    Exit;
  if MessageDlg('Fjerne ' + T.Navn + ' fra listen?' + LineEnding +
    'Selve databasen blir ikke rørt.', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  if T = Aktiv then
  begin
    if not HaandterUlagret then
      Exit;
    KobleFra;
  end;
  MenyTilkobling := nil;
  Tilkoblinger.Remove(T);
  SkrivTilkoblinger;
  ByggTre;
end;

procedure THovedForm.VisDataClick(Sender: TObject);
begin
  if (MenyNode <> nil) and (MenyNode.Data <> nil) then
    VisData(TNodeInfo(MenyNode.Data).Navn);
end;

procedure THovedForm.OppdaterClick(Sender: TObject);
var
  Info: TNodeInfo;
begin
  { Leser gruppen på nytt, for eksempel etter create table eller nye generatorverdier. }
  if (MenyNode = nil) or (MenyNode.Data = nil) then
    Exit;
  Info := TNodeInfo(MenyNode.Data);
  if not ((Info.Art = naGruppe) or (Info.Handling = hnBrukere) or
    ((Info.Art = naObjekt) and (Info.Extract in [eoTable, eoView, eoDomain]))) then
    Exit;
  Info.Lastet := False;
  MenyNode.Collapse(False);
  MenyNode.DeleteChildren;
  Tre.Items.AddChild(MenyNode, '...');
  MenyNode.Expand(False);
end;

procedure THovedForm.TreMeny(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  Node, N: TTreeNode;
  Art: TNodeArt;
  Fil: string;
  Inne: Boolean;
  procedure Punkt(const Tittel: string; Hendelse: TNotifyEvent);
  var
    M: TMenuItem;
  begin
    M := TMenuItem.Create(Meny);
    M.Caption := Tittel;
    M.OnClick := Hendelse;
    Meny.Items.Add(M);
  end;
begin
  { Høyreklikk i treet. Menyen bygges etter hva det er klikket på.
    Klikk utenfor nodene gir samme meny som Servere. }
  Handled := True;
  if (MousePos.X < 0) and (MousePos.Y < 0) then
    Node := Tre.Selected
  else
    Node := Tre.GetNodeAt(MousePos.X, MousePos.Y);
  if Node <> nil then
    Node.Selected := True;
  MenyNode := Node;
  MenyTilkobling := nil;
  MenyVert := '';
  Art := naServere;
  if (Node <> nil) and (Node.Data <> nil) then
    Art := TNodeInfo(Node.Data).Art;
  N := Node;
  while (N <> nil) and (MenyTilkobling = nil) do
  begin
    if N.Data <> nil then
      MenyTilkobling := TNodeInfo(N.Data).Tilkobling;
    N := N.Parent;
  end;
  if Art = naVert then
    MenyVert := Node.Text
  else if MenyTilkobling <> nil then
    DelSti(MenyTilkobling.Sti, MenyVert, Fil);
  Inne := (MenyTilkobling <> nil) and (MenyTilkobling = Aktiv) and DB.Connected;

  Meny.Items.Clear;
  case Art of
    naServere:
      begin
        Punkt('Ny database …', NyClick);
        Punkt('Gjenopprett database …', GjenopprettNyClick);
      end;
    naVert:
      begin
        Punkt('Ny database på ' + MenyVert + ' …', NyClick);
        Punkt('Gjenopprett database på ' + MenyVert + ' …', GjenopprettNyClick);
      end;
    naDatabase:
      begin
        if Inne then
          Punkt('Koble fra', KobleFraClick)
        else
          Punkt('Koble til', KobleTilClick);
        Punkt('Endre …', EndreClick);
        Punkt('Slett', SlettClick);
        Punkt('-', nil);
        Punkt('Sikkerhetskopi …', SikkerhetskopiClick);
        Punkt('Erstatt med sikkerhetskopi …', ErstattClick);
      end;
    naGruppe:
      Punkt('Oppdater', OppdaterClick);
    naObjekt:
      if TNodeInfo(Node.Data).Extract in [eoTable, eoView, eoDomain] then
      begin
        if TNodeInfo(Node.Data).Extract in [eoTable, eoView] then
          Punkt('Vis data', VisDataClick);
        Punkt('Oppdater', OppdaterClick);
      end;
    naDetalj:
      case TNodeInfo(Node.Data).Handling of
        hnStatistikk, hnValidering, hnBackup, hnRestore, hnRestoreNy:
          Punkt('Kjør', KjorSystemClick);
        hnBrukere:
          begin
            Punkt('Ny bruker …', NyBrukerClick);
            Punkt('Oppdater', OppdaterClick);
          end;
        hnBruker:
          begin
            Punkt('Endre …', EndreBrukerClick);
            Punkt('Slett …', SlettBrukerClick);
            Punkt('-', nil);
            Punkt('Ny bruker …', NyBrukerClick);
          end;
      end;
  end;
  if Meny.Items.Count > 0 then
    Meny.PopUp;
end;

procedure THovedForm.KjorClick(Sender: TObject);
begin
  KjorSQL;
end;

procedure THovedForm.CommitClick(Sender: TObject);
begin
  try
    Q.Close;
    if TR.Active then
      TR.Commit;
    Ulagret := False;
    SettStatus('Commit');
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
  OppdaterKnapper;
end;

procedure THovedForm.RollbackClick(Sender: TObject);
begin
  try
    Q.Close;
    if TR.Active then
      TR.Rollback;
    Ulagret := False;
    SettStatus('Rollback');
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
  OppdaterKnapper;
end;

procedure THovedForm.HentClick(Sender: TObject);
var
  E: TEksempel;
  I: Integer;
begin
  I := TMenuItem(Sender).Tag;
  if (I < 0) or (I >= Eksempler.Count) then
    Exit;
  E := TEksempel(Eksempler[I]);
  SqlTekst.Text := E.Sql;
  SisteEksempel := E.Navn;
  Sider.ActivePage := SideSQL;
  SqlTekst.SetFocus;
  SettStatus(E.Navn);
end;

procedure THovedForm.LagreSqlClick(Sender: TObject);
var
  Navn, Sql: string;
  I: Integer;
  E: TEksempel;
begin
  Sql := Trim(SqlTekst.Text);
  if Sql = '' then
  begin
    ShowMessage('SQL-vinduet er tomt');
    Exit;
  end;
  { Forslaget er eksempelet som sist ble hentet, så det er lett å lagre en rettelse. }
  Navn := SisteEksempel;
  if not InputQuery('Lagre SQL som eksempel',
    'Navn på eksempelet (samme navn erstatter det gamle)', Navn) then
    Exit;
  Navn := Trim(Navn);
  if Navn = '' then
    Exit;
  E := nil;
  for I := 0 to Eksempler.Count - 1 do
    if SameText(TEksempel(Eksempler[I]).Navn, Navn) then
    begin
      E := TEksempel(Eksempler[I]);
      Break;
    end;
  if E = nil then
  begin
    E := TEksempel.Create;
    Eksempler.Add(E);
  end;
  E.Navn := Navn;
  E.Sql := Sql;
  SisteEksempel := Navn;
  SkrivEksempler;
  FyllEksempler;
  SettStatus('Lagret eksempelet ' + Navn);
end;

procedure THovedForm.SlettSqlClick(Sender: TObject);
var
  E: TEksempel;
  I: Integer;
begin
  I := TMenuItem(Sender).Tag;
  if (I < 0) or (I >= Eksempler.Count) then
    Exit;
  E := TEksempel(Eksempler[I]);
  if MessageDlg('Slette eksempelet ' + E.Navn + '?', mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then
    Exit;
  if SameText(SisteEksempel, E.Navn) then
    SisteEksempel := '';
  Eksempler.Delete(I);
  SkrivEksempler;
  FyllEksempler;
  SettStatus('Eksempelet er slettet');
end;

procedure THovedForm.KommenterLinjer(Fjern: Integer);
var
  Fra, Til, Y, Inn, MinInn, N, Delta: Integer;
  Linje: string;
  HarMerke, AlleKommentert, BareBlanke, Fjerne: Boolean;
  P: TPoint;
  function Innrykk(const L: string): Integer;
  begin
    Result := 0;
    while (Result < Length(L)) and (L[Result + 1] in [' ', #9]) do
      Inc(Result);
  end;
begin
  { -- foran linjene markøren står på eller som er merket.
    Fjern: 0 slår av og på, -1 kommenterer, 1 fjerner kommentaren.
    -- settes på laveste innrykk, så teksten står like pent etterpå. }
  HarMerke := SqlTekst.SelAvail;
  P := SqlTekst.LogicalCaretXY;
  if HarMerke then
  begin
    Fra := SqlTekst.BlockBegin.Y;
    Til := SqlTekst.BlockEnd.Y;
    if (SqlTekst.BlockEnd.X = 1) and (Til > Fra) then
      Dec(Til);
  end
  else
  begin
    Fra := P.Y;
    Til := P.Y;
  end;
  if (Fra < 1) or (Til > SqlTekst.Lines.Count) then
    Exit;

  AlleKommentert := True;
  BareBlanke := True;
  MinInn := MaxInt;
  for Y := Fra to Til do
  begin
    Linje := SqlTekst.Lines[Y - 1];
    Inn := Innrykk(Linje);
    if Inn = Length(Linje) then
      Continue;
    BareBlanke := False;
    if Inn < MinInn then
      MinInn := Inn;
    if Copy(Linje, Inn + 1, 2) <> '--' then
      AlleKommentert := False;
  end;
  if BareBlanke then
  begin
    MinInn := 0;
    AlleKommentert := False;
  end;
  Fjerne := (Fjern = 1) or ((Fjern = 0) and AlleKommentert);

  Delta := 0;
  SqlTekst.BeginUndoBlock;
  try
    for Y := Fra to Til do
    begin
      Linje := SqlTekst.Lines[Y - 1];
      Inn := Innrykk(Linje);
      if Fjerne then
      begin
        if (Inn < Length(Linje)) and (Copy(Linje, Inn + 1, 2) = '--') then
        begin
          N := 2;
          if Copy(Linje, Inn + 3, 1) = ' ' then
            N := 3;
          SqlTekst.TextBetweenPoints[Point(Inn + 1, Y), Point(Inn + 1 + N, Y)] := '';
          if (Y = P.Y) and (P.X > Inn + 1) then
            Delta := -Min(N, P.X - Inn - 1);
        end;
      end
      else
      begin
        if (Inn = Length(Linje)) and not BareBlanke then
          Continue;
        SqlTekst.TextBetweenPoints[Point(MinInn + 1, Y), Point(MinInn + 1, Y)] := '-- ';
        if (Y = P.Y) and (P.X > MinInn) then
          Delta := 3;
      end;
    end;
  finally
    SqlTekst.EndUndoBlock;
  end;

  if HarMerke then
  begin
    SqlTekst.BlockBegin := Point(1, Fra);
    SqlTekst.BlockEnd := Point(Length(SqlTekst.Lines[Til - 1]) + 1, Til);
  end
  else
    SqlTekst.LogicalCaretXY := Point(Max(1, P.X + Delta), P.Y);
end;

procedure THovedForm.KommenterClick(Sender: TObject);
begin
  Sider.ActivePage := SideSQL;
  KommenterLinjer(0);
  SqlTekst.SetFocus;
end;

procedure THovedForm.BlokkClick(Sender: TObject);
var
  S, Foran, Bak, Kjerne: string;
  I, J: Integer;
  P: TPoint;
begin
  { /* */ rundt det som er merket, eller fjernet hvis det allerede er der.
    Uten merking settes /*  */ inn med markøren i midten. }
  Sider.ActivePage := SideSQL;
  if not SqlTekst.SelAvail then
  begin
    P := SqlTekst.LogicalCaretXY;
    SqlTekst.InsertTextAtCaret('/*  */');
    SqlTekst.LogicalCaretXY := Point(P.X + 3, P.Y);
    SqlTekst.SetFocus;
    Exit;
  end;
  S := SqlTekst.SelText;
  I := 1;
  while (I <= Length(S)) and (S[I] <= ' ') do
    Inc(I);
  J := Length(S);
  while (J >= I) and (S[J] <= ' ') do
    Dec(J);
  Foran := Copy(S, 1, I - 1);
  Bak := Copy(S, J + 1, MaxInt);
  Kjerne := Copy(S, I, J - I + 1);
  if (Length(Kjerne) >= 4) and (Copy(Kjerne, 1, 2) = '/*') and
     (Copy(Kjerne, Length(Kjerne) - 1, 2) = '*/') then
  begin
    Kjerne := Copy(Kjerne, 3, Length(Kjerne) - 4);
    if Copy(Kjerne, 1, Length(LineEnding)) = LineEnding then
      Delete(Kjerne, 1, Length(LineEnding))
    else if Copy(Kjerne, 1, 1) = ' ' then
      Delete(Kjerne, 1, 1);
    if Copy(Kjerne, Length(Kjerne) - Length(LineEnding) + 1, MaxInt) = LineEnding then
      SetLength(Kjerne, Length(Kjerne) - Length(LineEnding))
    else if Copy(Kjerne, Length(Kjerne), 1) = ' ' then
      SetLength(Kjerne, Length(Kjerne) - 1);
  end
  else if (Pos(#10, Kjerne) > 0) or (Pos(#13, Kjerne) > 0) then
    Kjerne := '/*' + LineEnding + Kjerne + LineEnding + '*/'
  else
    Kjerne := '/* ' + Kjerne + ' */';
  SqlTekst.SelText := Foran + Kjerne + Bak;
  SqlTekst.SetFocus;
end;

procedure THovedForm.KjorMenyClick(Sender: TObject);
begin
  if KnappKjor.Enabled then
    KjorSQL;
end;

procedure THovedForm.SqlMenyApnes(Sender: TObject);
begin
  SqlMeny.Items[0].Enabled := SqlTekst.SelAvail;
  SqlMeny.Items[1].Enabled := SqlTekst.SelAvail;
  SqlMeny.Items[7].Enabled := KnappKjor.Enabled;
end;

procedure THovedForm.LagSqlMeny;
  procedure Punkt(const Tittel: string; Hendelse: TNotifyEvent);
  var
    M: TMenuItem;
  begin
    M := TMenuItem.Create(SqlMeny);
    M.Caption := Tittel;
    M.OnClick := Hendelse;
    SqlMeny.Items.Add(M);
  end;
begin
  { Høyreklikk i SQL-vinduet. Hurtigtastene står i teksten, så de er lette å
    finne. Rekkefølgen brukes i SqlMenyApnes. }
  SqlMeny := TPopupMenu.Create(Self);
  Punkt('Klipp ut   (Ctrl+X)', KlippClick);
  Punkt('Kopier   (Ctrl+C)', KopierClick);
  Punkt('Lim inn   (Ctrl+V)', LimInnClick);
  Punkt('-', nil);
  Punkt('Kommenter av/på   (Ctrl+/)', KommenterClick);
  Punkt('Blokkommentar   (Shift+Alt+A)', BlokkClick);
  Punkt('-', nil);
  Punkt('Kjør SQL   (F9)', KjorMenyClick);
  SqlMeny.OnPopup := SqlMenyApnes;
  SqlTekst.PopupMenu := SqlMeny;
end;

procedure THovedForm.KobleTil(T: TTilkobling);
begin
  KobleFra;
  DB.DatabaseName := T.Sti;
  DB.Params.Clear;
  DB.Params.Add('user_name=' + T.Bruker);
  DB.Params.Add('password=' + T.Passord);
  DB.Params.Add('lc_ctype=' + T.Tegnsett);
  try
    DB.Connected := True;
    Aktiv := T;
    ByggTre;
    SettStatus('Koblet til ' + T.Sti);
  except
    on E: Exception do
    begin
      KobleFra;
      ShowMessage(E.Message);
      SettStatus('Tilkoblingen feilet');
    end;
  end;
  OppdaterKnapper;
end;

procedure THovedForm.KobleFra;
begin
  try
    Q.Close;
  except
  end;
  try
    if TR.Active then
      TR.Rollback;
  except
  end;
  try
    if DB.Connected then
      DB.Connected := False;
  except
  end;
  Aktiv := nil;
  MetaTekst.Clear;
  { Gruppene under databasen hører til tilkoblingen og må bort. }
  if not (csDestroying in ComponentState) then
    ByggTre;
  OppdaterKnapper;
end;

procedure THovedForm.LagIkoner;
var
  S: Integer;
  Bmp: TBitmap;
  C: TCanvas;
  Bleke: TObjectList;
const
  { Farger hentet fra ikonene i ibtool og de klassiske Delphi-ikonene. }
  Marine = TColor($800000);      // mørk blå
  Blaa = TColor($C04000);        // blå
  Turkis = TColor($C0C000);      // cyan/turkis
  MorkTurkis = TColor($808000);
  Gul = TColor($00DCFF);
  MorkGul = TColor($008080);     // oliven
  Gronn = TColor($009600);
  MorkRod = TColor($000080);
  Rod = TColor($0000C8);
  Brun = TColor($286EA0);
  LysBrun = TColor($5A9BCD);
  Solv = TColor($C0C0C0);
  Graa = TColor($808080);
  MorkGraa = TColor($404040);
  Hud = TColor($96C8FF);
  function K(V: Integer): Integer;
  begin
    Result := Round(V * S / 16);
  end;
  procedure Ny;
  begin
    Bmp := TBitmap.Create;
    Bmp.SetSize(S, S);
    C := Bmp.Canvas;
    C.Brush.Style := bsSolid;
    C.Brush.Color := clFuchsia;
    C.FillRect(0, 0, S, S);
    C.Pen.Color := clBlack;
    C.Pen.Width := 1;
    C.Pen.Style := psSolid;
    C.Brush.Color := clWhite;
  end;
  procedure Ferdig;
  var
    X, Y, L: Integer;
    Farge: TColor;
  begin
    Bilder.AddMasked(Bmp, clFuchsia);
    { Blek variant for knapper som ikke kan brukes: lys grå, som i Windows. }
    for Y := 0 to S - 1 do
      for X := 0 to S - 1 do
      begin
        Farge := ColorToRGB(C.Pixels[X, Y]);
        if Farge = clFuchsia then
          Continue;
        L := (Red(Farge) * 30 + Green(Farge) * 59 + Blue(Farge) * 11) div 100;
        L := 150 + L * 95 div 255;
        C.Pixels[X, Y] := RGBToColor(L, L, L);
      end;
    Bleke.Add(Bmp);
  end;
  procedure Penn(Farge: TColor; Bredde: Integer = 1);
  begin
    C.Pen.Color := Farge;
    C.Pen.Width := Bredde;
  end;
  procedure Rekt(X1, Y1, X2, Y2: Integer; Fyll: TColor);
  begin
    C.Brush.Color := Fyll;
    C.FillRect(K(X1), K(Y1), K(X2), K(Y2));
  end;
  procedure Boks(X1, Y1, X2, Y2: Integer; Kant, Fyll: TColor);
  begin
    C.Brush.Color := Fyll;
    Penn(Kant);
    C.Rectangle(K(X1), K(Y1), K(X2), K(Y2));
  end;
  procedure Strek(X1, Y1, X2, Y2: Integer);
  begin
    C.Line(K(X1), K(Y1), K(X2), K(Y2));
  end;
  procedure Mangekant(const P: array of TPoint; Kant, Fyll: TColor);
  var
    Q: array of TPoint;
    I: Integer;
  begin
    SetLength(Q, Length(P));
    for I := 0 to High(P) do
      Q[I] := Point(K(P[I].X), K(P[I].Y));
    C.Brush.Color := Fyll;
    Penn(Kant);
    C.Polygon(Q);
  end;
  procedure Tekst(const T: string; Hoyde: Integer; Farge: TColor; Kursiv: Boolean;
    X0: Integer = -1; Y0: Integer = -1);
  var
    M: TBitmap;
    X, Y, PX, PY: Integer;
  begin
    { Skriften tegnes svart på et eget hvitt ark og kopieres over i én farge.
      Da blir det ingen glattede kanter mot den gjennomsiktige bakgrunnen. }
    M := TBitmap.Create;
    try
      M.SetSize(S, S);
      M.Canvas.Brush.Color := clWhite;
      M.Canvas.FillRect(0, 0, S, S);
      M.Canvas.Font.Name := 'Sans';
      M.Canvas.Font.Color := clBlack;
      M.Canvas.Font.Height := -K(Hoyde);
      if Kursiv then
        M.Canvas.Font.Style := [fsBold, fsItalic]
      else
        M.Canvas.Font.Style := [fsBold];
      if X0 < 0 then
        PX := (S - M.Canvas.TextWidth(T)) div 2
      else
        PX := K(X0);
      if Y0 < 0 then
        PY := (S - M.Canvas.TextHeight(T)) div 2
      else
        PY := K(Y0);
      M.Canvas.TextOut(PX, PY, T);
      for Y := 0 to S - 1 do
        for X := 0 to S - 1 do
          if Red(ColorToRGB(M.Canvas.Pixels[X, Y])) < 110 then
            C.Pixels[X, Y] := Farge;
    finally
      M.Free;
    end;
  end;
  procedure Hake(X, Y: Integer);
  begin
    { Grønn hake øverst til venstre, som på tilkoblet server og database i ibtool. }
    Penn(clWhite, Max(3, K(4)));
    Strek(X, Y + 3, X + 2, Y + 6);
    Strek(X + 2, Y + 6, X + 7, Y);
    Penn(Gronn, Max(2, K(2)));
    Strek(X, Y + 3, X + 2, Y + 6);
    Strek(X + 2, Y + 6, X + 7, Y);
    Penn(clBlack);
  end;
  procedure Server(X: Integer);
  begin
    Boks(X, 1, X + 8, 16, MorkGraa, Solv);
    Rekt(X + 2, 3, X + 6, 4, MorkGraa);
    Rekt(X + 2, 5, X + 6, 6, MorkGraa);
    Rekt(X + 2, 8, X + 4, 10, Rod);
    Penn(clWhite);
    Strek(X + 1, 2, X + 1, 15);
  end;
  procedure Database;
  begin
    Penn(MorkTurkis);
    C.Brush.Color := MorkTurkis;
    C.Ellipse(K(3), K(11), K(15), K(16));
    C.Brush.Color := Turkis;
    C.Pen.Style := psClear;
    C.Rectangle(K(3) + 1, K(4), K(15), K(14));
    C.Pen.Style := psSolid;
    Strek(3, 4, 3, 14);
    C.Line(K(15) - 1, K(4), K(15) - 1, K(14));
    C.Brush.Color := TColor($FFFF80);
    C.Ellipse(K(3), K(2), K(15), K(7));
  end;
  procedure Tabell(X1, Y1, X2, Y2: Integer);
  var
    B: Integer;
  begin
    { Mørk blå ramme og topp, turkise celler, som Tables i ibtool. }
    Boks(X1, Y1, X2, Y2, Marine, Turkis);
    Rekt(X1, Y1, X2, Y1 + 3, Marine);
    Penn(Marine);
    B := (X2 - X1) div 3;
    Strek(X1 + B, Y1, X1 + B, Y2);
    Strek(X1 + 2 * B, Y1, X1 + 2 * B, Y2);
    Penn(clWhite);
    Strek(X1 + 1, Y1 + 4, X1 + 1, Y2 - 1);
    Strek(X1 + B + 1, Y1 + 4, X1 + B + 1, Y2 - 1);
    Strek(X1 + 2 * B + 1, Y1 + 4, X1 + 2 * B + 1, Y2 - 1);
    Penn(clBlack);
  end;
  procedure Lyn(Dx, Dy: Integer);
  begin
    Mangekant([Point(Dx + 9, Dy + 0), Point(Dx + 3, Dy + 8), Point(Dx + 7, Dy + 8),
      Point(Dx + 4, Dy + 16), Point(Dx + 13, Dy + 6), Point(Dx + 9, Dy + 6),
      Point(Dx + 12, Dy + 0)], TColor($0080C0), Gul);
  end;
  procedure Piksler(const Rader: array of string; const Farger: array of TColor);
  var
    X, Y: Integer;
    Tegn: Char;
  begin
    { Pikselkart fra ibtool, 16 x 16. '.' er gjennomsiktig, 'a' er første farge osv.
      Hver piksel blir et kvadrat, så ikonet skaleres med skjermen. }
    Ny;
    for Y := 0 to High(Rader) do
      for X := 1 to Length(Rader[Y]) do
      begin
        Tegn := Rader[Y][X];
        if Tegn = '.' then
          Continue;
        C.Brush.Color := Farger[Ord(Tegn) - Ord('a')];
        C.FillRect(K(X - 1), K(Y), K(X), K(Y + 1));
      end;
    Ferdig;
  end;
  procedure Merke(Y1: Integer; Farge: TColor);
  begin
    { Liten firkant med svart kant foran typebokstaven, som i ibtool. }
    Boks(0, Y1, 6, Y1 + 6, clBlack, Farge);
  end;
  procedure Ark(X1, Y1, X2, Y2: Integer);
  begin
    Mangekant([Point(X1, Y1), Point(X2 - 3, Y1), Point(X2, Y1 + 3),
      Point(X2, Y2), Point(X1, Y2)], MorkGraa, clWhite);
    Penn(MorkGraa);
    C.PolyLine([Point(K(X2 - 3), K(Y1)), Point(K(X2 - 3), K(Y1 + 3)),
      Point(K(X2), K(Y1 + 3))]);
  end;
var
  I, J: Integer;
const
  { Fargene på merkene, hentet fra ibtool. }
  MerkeBlaa = TColor($CE1B03);
  MerkeGronn = TColor($03CE1D);
  MerkeGul = TColor($00FFFF);
begin
  S := Scale96ToForm(16);
  Bleke := TObjectList.Create(True);
  Bilder := TImageList.Create(Self);
  Bilder.Width := S;
  Bilder.Height := S;

  { ikServere: to grå maskiner, som Servers i ibtool }
  Ny;
  Server(7);
  Server(1);
  Ferdig;

  { ikVert }
  Ny;
  Server(4);
  Ferdig;

  { ikDatabase: turkis sylinder }
  Ny;
  Database;
  Ferdig;

  { ikDatabaseInne: med grønn hake }
  Ny;
  Database;
  Hake(0, 0);
  Ferdig;

  { ikDomene: gul DOM-boks }
  Ny;
  Boks(0, 3, 16, 13, MorkGul, Gul);
  Tekst('DOM', 7, clBlack, False);
  Ferdig;

  { ikTabell }
  Ny;
  Tabell(1, 2, 16, 14);
  Ferdig;

  { ikView: tabell med lupe }
  Ny;
  Tabell(0, 1, 13, 12);
  Penn(MorkGraa, Max(2, K(2)));
  C.Brush.Color := TColor($FFFFE0);
  C.Ellipse(K(6), K(6), K(13), K(13));
  Penn(Brun, Max(2, K(3)));
  Strek(12, 12, 15, 15);
  Penn(clBlack);
  Ferdig;

  { ikProsedyre: SQL over en liten database, som Stored Procedures i ibtool }
  Ny;
  Tekst('SQL', 7, clBlack, False, 0, 0);
  Penn(MorkTurkis);
  C.Brush.Color := Turkis;
  C.Rectangle(K(8), K(8), K(15), K(15));
  C.Brush.Color := TColor($FFFF80);
  C.Ellipse(K(8), K(6), K(15), K(10));
  Penn(clBlack, Max(1, K(1)));
  Strek(2, 8, 2, 13);
  Strek(2, 13, 6, 13);
  Mangekant([Point(5, 11), Point(8, 13), Point(5, 15)], clBlack, clBlack);
  Ferdig;

  { ikFunksjon: fx i blått }
  Ny;
  Tekst('fx', 14, Marine, True);
  Ferdig;

  { ikEkstern: fx i mørk rødt, som External Functions i ibtool }
  Ny;
  Tekst('fx', 14, MorkRod, True);
  Ferdig;

  { ikPakke: brun eske med teip }
  Ny;
  Mangekant([Point(1, 5), Point(8, 2), Point(15, 5), Point(15, 13), Point(8, 16),
    Point(1, 13)], Brun, LysBrun);
  Penn(Brun);
  Strek(1, 5, 8, 8);
  Strek(8, 8, 15, 5);
  Strek(8, 8, 8, 16);
  Ferdig;

  { ikGenerator: +1 }
  Ny;
  Boks(0, 1, 16, 15, Marine, clWhite);
  Tekst('+1', 10, Gronn, False);
  Ferdig;

  { ikUnntak: gul varseltrekant }
  Ny;
  Mangekant([Point(8, 0), Point(16, 15), Point(0, 15)], clBlack, Gul);
  Penn(clBlack, Max(2, K(2)));
  Strek(8, 5, 8, 10);
  Penn(clBlack);
  Rekt(7, 12, 9, 14, clBlack);
  Ferdig;

  { ikTrigger: tabell med lyn }
  Ny;
  Tabell(0, 4, 12, 15);
  Lyn(4, 0);
  Ferdig;

  { ikIndeks: nøkkel }
  Ny;
  Penn(TColor($006090));
  C.Brush.Color := TColor($30C0F0);
  C.Ellipse(K(0), K(4), K(8), K(12));
  C.Brush.Color := clFuchsia;
  C.Ellipse(K(2), K(6), K(5), K(9));
  Rekt(7, 7, 16, 10, TColor($30C0F0));
  Penn(TColor($006090));
  Strek(7, 7, 15, 7);
  Strek(7, 9, 15, 9);
  Rekt(11, 9, 13, 13, TColor($30C0F0));
  Rekt(14, 9, 16, 12, TColor($30C0F0));
  Ferdig;

  { ikRolle: person }
  Ny;
  Penn(Marine);
  C.Brush.Color := Blaa;
  C.Ellipse(K(2), K(8), K(14), K(22));
  Penn(Brun);
  C.Brush.Color := Hud;
  C.Ellipse(K(5), K(1), K(11), K(8));
  Ferdig;

  { ikMetadata: SQL med et lite ark, som Metadata i ibtool }
  Ny;
  Boks(2, 0, 11, 8, Gronn, Gul);
  Penn(Gronn);
  Strek(4, 3, 9, 3);
  Strek(4, 5, 9, 5);
  Tekst('SQL', 7, MorkGul, False, 0, 8);
  Ferdig;

  { ikBokstav og videre: typebokstavene for domener, svarte som i ibtool }
  for I := 1 to Length(Bokstaver) do
  begin
    Ny;
    Tekst(Bokstaver[I], 15, clBlack, False);
    Ferdig;
  end;

  { ikKjor: gult lyn, som Execute i IBConsole }
  Ny;
  Lyn(1, 0);
  Ferdig;

  { ikCommit: grønn hake }
  Ny;
  Penn(Gronn, Max(3, K(3)));
  Strek(2, 8, 6, 13);
  Strek(6, 13, 14, 3);
  Penn(clBlack);
  Ferdig;

  { ikRollback: rød pil tilbake }
  Ny;
  Penn(Rod, Max(2, K(2)));
  C.Brush.Style := bsClear;
  C.Arc(K(3), K(3), K(15), K(15), K(4), K(14), K(4), K(5));
  C.Brush.Style := bsSolid;
  Mangekant([Point(0, 4), Point(8, 4), Point(4, 10)], Rod, Rod);
  Ferdig;

  { ikNyFil: hvitt ark }
  Ny;
  Ark(3, 1, 13, 15);
  Ferdig;

  { ikApne: gul mappe med grønn pil }
  Ny;
  Mangekant([Point(0, 4), Point(5, 4), Point(6, 6), Point(12, 6), Point(12, 15),
    Point(0, 15)], MorkGul, Gul);
  Mangekant([Point(0, 15), Point(3, 9), Point(15, 9), Point(12, 15)], MorkGul,
    TColor($80F0FF));
  Penn(Gronn, Max(2, K(2)));
  C.Brush.Style := bsClear;
  C.Arc(K(7), K(1), K(15), K(9), K(15), K(5), K(8), K(3));
  C.Brush.Style := bsSolid;
  Mangekant([Point(12, 5), Point(16, 5), Point(14, 8)], Gronn, Gronn);
  Ferdig;

  { ikLagre: mørk diskett }
  Ny;
  Boks(1, 1, 15, 15, clBlack, TColor($205050));
  Rekt(4, 2, 12, 7, clWhite);
  Rekt(5, 10, 11, 15, Solv);
  Rekt(9, 11, 10, 14, clBlack);
  Ferdig;

  { ikSkrivUt: grå skriver med ark }
  Ny;
  Boks(4, 1, 12, 6, MorkGraa, clWhite);
  Boks(0, 6, 16, 12, MorkGraa, Solv);
  Rekt(12, 8, 14, 9, Gronn);
  Boks(3, 10, 13, 15, MorkGraa, clWhite);
  Penn(Graa);
  Strek(5, 12, 11, 12);
  Ferdig;

  { ikKlipp: blå saks }
  Ny;
  Penn(MorkGraa, Max(2, K(2)));
  Strek(5, 10, 11, 0);
  Strek(11, 10, 5, 0);
  Penn(Marine, Max(2, K(2)));
  C.Brush.Style := bsClear;
  C.Ellipse(K(1), K(9), K(7), K(15));
  C.Ellipse(K(9), K(9), K(15), K(15));
  C.Brush.Style := bsSolid;
  Penn(clBlack);
  Ferdig;

  { ikKopier: to ark med blå linjer }
  Ny;
  Ark(0, 0, 9, 11);
  Penn(Marine);
  Strek(2, 5, 6, 5);
  Strek(2, 7, 6, 7);
  Ark(6, 4, 15, 15);
  Penn(Marine);
  Strek(8, 9, 13, 9);
  Strek(8, 11, 13, 11);
  Strek(8, 13, 12, 13);
  Ferdig;

  { ikLimInn: brun utklippstavle med ark }
  Ny;
  Boks(0, 2, 12, 15, Brun, LysBrun);
  Boks(3, 0, 9, 4, MorkGraa, Solv);
  Ark(6, 6, 16, 16);
  Penn(Marine);
  Strek(8, 10, 13, 10);
  Strek(8, 12, 13, 12);
  Ferdig;

  { ikAngre: blå pil som bøyer tilbake }
  Ny;
  Penn(Marine, Max(2, K(2)));
  C.Brush.Style := bsClear;
  C.Arc(K(3), K(4), K(15), K(15), K(14), K(10), K(4), K(6));
  C.Brush.Style := bsSolid;
  Mangekant([Point(0, 5), Point(7, 3), Point(4, 10)], Marine, Marine);
  Ferdig;

  { ikEksempler: bok med blått omslag }
  Ny;
  Boks(3, 1, 15, 15, Marine, clWhite);
  Boks(1, 0, 13, 14, Marine, Blaa);
  Rekt(1, 0, 3, 14, Marine);
  Rekt(5, 3, 11, 6, clWhite);
  Ferdig;

  { ikVertInne: maskin med grønn hake, når en database på den er tilkoblet }
  Ny;
  Server(6);
  Hake(0, 0);
  Ferdig;

  { ikIkkeNull til og med de seks triggerikonene: pikslene fra ibtool,
    laget med lag_piksler.py fra BMP-filene i Delphi/ibtool3/icons. }
  { ikIkkeNull: 0? : NOT NULL (111allow_nulls.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.aaaa.....aaa...',
    'aaaaaa...aa.aa..',
    'aa..aa...a...a..',
    'aa..aa......aa..',
    'aa..aa....aaa...',
    'aa..aa...aa.....',
    'aa..aa...a...a..',
    'aa..aa...aa.aa..',
    'aa..aa....aaa...',
    'aa..aa..........',
    'aaaaaa.....aa...',
    '.aaaa......aa...',
    '................'],
    [TColor($031310)]);
  { ikBeregnet: Calc: beregnet felt (112calculated.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.aaaaa..........',
    'aaaaaa..........',
    'aa..............',
    'aa..............',
    'aa..............',
    'aa....aaa.a...aa',
    'aa....a.a.a..a..',
    'aa....a.a.a..a..',
    'aa....aaa.a..a..',
    'aa....a.a.a..a..',
    'aaaaa.a.a.a..a..',
    '.aaaa.a.a.aaa.aa',
    '................'],
    [TColor($031310)]);
  { ikSjekk: Chk: check (113check_value.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.aaaa...........',
    'aaaaaa..........',
    'aa..............',
    'aa..............',
    'aa..............',
    'aa.....a..a.a..a',
    'aa.....a..a.a.a.',
    'aa.....a..a.a.a.',
    'aa.....aaaa.aa..',
    'aa.....a..a.a.a.',
    'aaaaaa.a..a.a.aa',
    '.aaaa..a..a.a..a',
    '................'],
    [TColor($031310)]);
  { ikStandard: Def.: standardverdi (114default_value.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    'aaaaa...........',
    'aaaaaa..........',
    'aa..aa..........',
    'aa..aa..........',
    'aa..aa..........',
    'aa..aa.aaaa.aaaa',
    'aa..aa.a....a...',
    'aa..aa.a....aaa.',
    'aa..aa.aaa..a...',
    'aa..aa.a....a...',
    'aaaaaa.a....a...',
    'aaaaa..aaaa.a..a',
    '................'],
    [TColor($031310)]);
  { ikReferanse: Ref.: fremmednøkkel (115references.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    'aaaaa...........',
    'aaaaaa..........',
    'aa..aa..........',
    'aa..aa..........',
    'aa..aa..........',
    'aaaaaa.aaaa.aaaa',
    'aaaaa..a....a...',
    'aaaa...a....aaa.',
    'aa.aa..aaa..a...',
    'aa.aa..a....a...',
    'aa..aa.a....a...',
    'aa..aa.aaaa.a..a',
    '................'],
    [TColor($031310)]);
  { ikType: Type: datatype (116type.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    'aaaaaaa.........',
    'aaaaaaa.........',
    '..aa............',
    '..aa............',
    '..aa............',
    '..aa.a...aaaa.aa',
    '..aa..a.a.a..aa.',
    '..aa...a..a..aa.',
    '..aa...a..aaa.aa',
    '..aa...a..a...a.',
    '..aa...a..a...a.',
    '..aa...a..a...aa',
    '................'],
    [TColor($031310)]);
  { ikTegnsett: ChSet: tegnsett (211character_set.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.aaaaa..........',
    'aaaaaa..........',
    'aa..............',
    'aa..............',
    'aa..............',
    'aa...a.a..aaaaaa',
    'aa...a.a.a..a..a',
    'aa...a.a.a..a..a',
    'aa...aaa..a.aa.a',
    'aa...a.a...aa..a',
    'aaaaaa.a...aa..a',
    '.aaaaa.a.aa.aa.a',
    '................'],
    [TColor($031310)]);
  { ikSortering: Collat: sortering (212collate.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.aaaaa..........',
    'aaaaaa..........',
    'aa..............',
    'aa..............',
    'aa..............',
    'aa...aaa.a.aaaaa',
    'aa...a.a.a.a.a.a',
    'aa...a.a.a.a.a.a',
    'aa...a.a.a.aaa.a',
    'aa...a.a.a.a.a.a',
    'aaaaaa.a.a.a.a.a',
    '.aaaaaaaaaaa.a.a',
    '................'],
    [TColor($031310)]);
  { ikFelter: Felter (Columns) (541columns.bmp) }
  Piksler([
    '................',
    'aaaaaaaaaaaaaaaa',
    'abbbbbbbbbbbbbba',
    'aaaaaaaaaaaaaaaa',
    'ac.c.addddac.c.e',
    'e.c.cadddda.c.ca',
    'ac.c.addddac.c.e',
    'e.c.cadddda.c.ca',
    'ac.c.addddac.c.e',
    'e.c.cadddda.c.ca',
    'aeaeaeaeaeaeaeae',
    'eeeeeeeaaaeeeeee',
    '......aaaaae....',
    '........ae......',
    '........aeeeeee.',
    '........aaaaaaa.'],
    [TColor($000000), TColor($FF0000), TColor($FFFF00), TColor($00FFFF), TColor($848484)]);
  { ikPrimaerGruppe: Primærnøkkel (411primary_constraints.bmp) }
  Piksler([
    '....aaaaaa......',
    '....abbbbaa.....',
    '....abbbbaa.....',
    '....abbbbaa.....',
    '....abbbbaa.....',
    '....aaaaaaa.....',
    '.....aacaaa.....',
    '...ccccccccc....',
    '...caaaaaaaca...',
    'cccccc...cccccc.',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cccccca..cccccca',
    '.aaaaaa...aaaaaa'],
    [TColor($000000), TColor($CE1B03), TColor($848484), TColor($00FFFF)]);
  { ikUnikGruppe: Unike nøkler (412unique_constraints.bmp) }
  Piksler([
    '....aaaaaa......',
    '....abbbbaa.....',
    '....abbbbaa.....',
    '....abbbbaa.....',
    '....abbbbaa.....',
    '....aaaaaaa.....',
    '.....aacaaa.....',
    '...ccccccccc....',
    '...caaaaaaaca...',
    'cccccc...cccccc.',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cccccca..cccccca',
    '.aaaaaa...aaaaaa'],
    [TColor($000000), TColor($00FF00), TColor($848484), TColor($00FFFF)]);
  { ikFremmedGruppe: Fremmednøkler (413referential_constraints.bmp) }
  Piksler([
    '....aaaaaa......',
    '....abbbbac.....',
    '....abbbbac.....',
    '....abbbbac.....',
    '....abbbbac.....',
    '....aaaaaac.....',
    '.....ccaccc.....',
    '...aaaaaaaaa....',
    '...acccccccac...',
    'aaaaaa...aaaaaa.',
    'abbbbac..abbbbac',
    'abbbbac..abbbbac',
    'abbbbac..abbbbac',
    'abbbbac..abbbbac',
    'aaaaaac..aaaaaac',
    '.cccccc...cccccc'],
    [TColor($848484), TColor($00FFFF), TColor($000000)]);
  { ikSjekkGruppe: Checks (414check_constraints.bmp) }
  Piksler([
    '....aaaaaa......',
    '....abbbbaa..a..',
    '....abbbbaa.aa..',
    '....abbbbaaaaaaa',
    '....abbbbaa.aa..',
    '....aaaaaaa..a..',
    '.....aacaaa.....',
    '...ccccccccc....',
    '...caaaaaaaca...',
    'cccccc...cccccc.',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cddddca..cddddca',
    'cccccca..cccccca',
    '.aaaaaa...aaaaaa'],
    [TColor($000000), TColor($0000FF), TColor($848484), TColor($00FFFF)]);
  { ikIndeksStig: Indeks (531index.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '......aaa...aa..',
    '......a.a...aa..',
    '......aaa...aa..',
    '......a.a...aa..',
    '......a.ab..aa..',
    '............aa..',
    '............aa..',
    '......aaa...aa..',
    '........a...aa..',
    '.......a..a.aa.a',
    '......a....aaaa.',
    '......aaa...aa..',
    '................'],
    [TColor($000000), TColor($F3F3F3)]);
  { ikIndeksSynk: Synkende indeks (532index_descending.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '......aaa...aa..',
    '........a..aaaa.',
    '.......a..a.aa.a',
    '......a.....aa..',
    '......aaab..aa..',
    '............aa..',
    '............aa..',
    '......aaa...aa..',
    '......a.a...aa..',
    '......aaa...aa..',
    '......a.a...aa..',
    '......a.a...aa..',
    '................'],
    [TColor($000000), TColor($F3F3F3)]);
  { ikIndeksUnik: Unik indeks (533index_unique.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.......aaa...aa.',
    '.......a.a...aa.',
    '.......aaa...aa.',
    'abbba..a.a...aa.',
    'babab..a.ac..aa.',
    'bbabb........aa.',
    'babab........aa.',
    'abbba..aaa...aa.',
    '.........a...aa.',
    '........a..a.aa.',
    '.......a....aaaa',
    '.......aaa...aa.',
    '................'],
    [TColor($000000), TColor($03CE1D), TColor($F3F3F3)]);
  { ikIndeksUnikSynk: Unik synkende indeks (534index_descending_unique.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.......aaa...aa.',
    '.........a..aaaa',
    '........a..a.aa.',
    'abbba..a.....aa.',
    'babab..aaac..aa.',
    'bbabb........aa.',
    'babab........aa.',
    'abbba..aaa...aa.',
    '.......a.a...aa.',
    '.......aaa...aa.',
    '.......a.a...aa.',
    '.......a.a...aa.',
    '................'],
    [TColor($000000), TColor($03CE1D), TColor($F3F3F3)]);
  { ikTriggerFor: Trigger before insert (511trigger_before_insert.bmp) }
  Piksler([
    '..aa............',
    '..aa............',
    '..aa.bbbbbbb....',
    '..aa.bbbbbbb....',
    '..aa............',
    '..aa.....a......',
    '..aa......a.....',
    '..aaaaaaaaaa....',
    '..aaaaaaaaaa....',
    '..........a.....',
    '.........a......',
    '................',
    '.....bbbbbbb....',
    '.....bbbbbbb....',
    '................',
    '................'],
    [TColor($0019CD), TColor($000000)]);
  { (fortsatt): Trigger before update (512trigger_before_update.bmp) }
  Piksler([
    '................',
    '................',
    '.....aaaaaaa....',
    '.....aaaaaaa....',
    '................',
    '.b..............',
    '..b.............',
    'bbbb.bbbbbbb....',
    'bbbb.bbbbbbb....',
    '..b.............',
    '.b..............',
    '................',
    '.....aaaaaaa....',
    '.....aaaaaaa....',
    '................',
    '................'],
    [TColor($000000), TColor($0019CD)]);
  { (fortsatt): Trigger before delete (513trigger_before_delete.bmp) }
  Piksler([
    '................',
    '.....aaaaaaa....',
    '.....aaaaaaa....',
    '................',
    '................',
    '................',
    '..bbbbbbbbbb....',
    '..bbbbbbbbbb....',
    '..bb............',
    '..bb............',
    '..bb............',
    '..bb.aaaaaaa....',
    '..bb.aaaaaaa....',
    'b.bb.b..........',
    '.bbbb...........',
    '..bb............'],
    [TColor($000000), TColor($0019CD)]);
  { (fortsatt): Trigger after insert (514trigger_after_insert.bmp) }
  Piksler([
    '.............aa.',
    '.............aa.',
    '.....bbbbbbb.aa.',
    '.....bbbbbbb.aa.',
    '.............aa.',
    '.......a.....aa.',
    '......a......aa.',
    '.....aaaaaaaaaa.',
    '.....aaaaaaaaaa.',
    '......a.........',
    '.......a........',
    '................',
    '.....bbbbbbb....',
    '.....bbbbbbb....',
    '................',
    '................'],
    [TColor($F70000), TColor($000000)]);
  { (fortsatt): Trigger after update (515trigger_after_update.bmp) }
  Piksler([
    '................',
    '................',
    '....aaaaaaa.....',
    '....aaaaaaa.....',
    '................',
    '.............b..',
    '..............b.',
    '....bbbbbbb.bbbb',
    '....bbbbbbb.bbbb',
    '..............b.',
    '.............b..',
    '................',
    '....aaaaaaa.....',
    '....aaaaaaa.....',
    '................',
    '................'],
    [TColor($000000), TColor($F70000)]);
  { (fortsatt): Trigger after delete (516trigger_after_delete.bmp) }
  Piksler([
    '................',
    '....aaaaaaa.....',
    '....aaaaaaa.....',
    '................',
    '................',
    '................',
    '....bbbbbbbbbb..',
    '....bbbbbbbbbb..',
    '............bb..',
    '............bb..',
    '............bb..',
    '....aaaaaaa.bb..',
    '....aaaaaaa.bb..',
    '..........b.bb.b',
    '...........bbbb.',
    '............bb..'],
    [TColor($000000), TColor($F70000)]);


  { ikFelt og videre: typebokstav med merke for nøkkel, seks per bokstav. }
  for I := 1 to Length(Bokstaver) do
    for J := MerkeIngen to MerkeUnikFremmed do
    begin
      Ny;
      if J = MerkeIngen then
        Tekst(Bokstaver[I], 15, clBlack, False)
      else
      begin
        Tekst(Bokstaver[I], 14, clBlack, False, 7);
        case J of
          MerkeFremmed: Merke(5, MerkeGul);
          MerkePrimaer: Merke(5, MerkeBlaa);
          MerkeUnik: Merke(5, MerkeGronn);
          MerkePrimaerFremmed:
            begin
              Merke(3, MerkeBlaa);
              Merke(9, MerkeGul);
            end;
          MerkeUnikFremmed:
            begin
              Merke(3, MerkeGronn);
              Merke(9, MerkeGul);
            end;
        end;
      end;
      Ferdig;
    end;

  { ikSystem og videre: System, Statistikk, valg på/av og brukere, fra ibtool. }
  { ikSystem: Syst.: System (99908system.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '.aaaaa..........',
    'aaaaaa..........',
    'aaa.............',
    'aa..............',
    'aaa.............',
    '.aaa.a...a.aaaaa',
    '..aaa.a.a.a...a.',
    '...aaa.a..a...a.',
    '....aa.a...a..a.',
    '...aaa.a....a.a.',
    'aaaaaa.a....a.a.',
    'aaaaa..a..aa..a.',
    '................'],
    [TColor($031310)]);
  { ikStatistikk: Statistikk (99910statistic.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    'aaaaaaaaaaaaaaaa',
    'a...a...a...a...',
    'abcbabcbabcbabcb',
    'acbcacdcacbcacdc',
    'abcbabdbabcbadcd',
    'acbccdbdccbccdbc',
    'abebdbcbdbcbdbcb',
    'acbdccbccdbcdcbc',
    'cbdbabcbabddcbcb',
    'ddbcacbcacbdacbc',
    'cdcbabcbabcbabcb',
    'acbcacbcacbcacbc',
    'ffffffffffffffff'],
    [TColor($A0A0A0), TColor($FFFF00), TColor($00FF00), TColor($800000), TColor($F0F0F0), TColor($000000)]);
  { ikValgPa: Valg på (og Validering) (99906check_on.bmp) }
  Piksler([
    '................',
    '..............aa',
    '............aabc',
    '...........adefa',
    'ggggggggggadefa.',
    'gh.h.h.h.ijefa..',
    'g.h.h.h.ijejf...',
    'ghiiii.hiejcg...',
    'g.cjejiiejecg...',
    'ghcejeiijecig...',
    'g.icejejejc.g...',
    'gh.icejejechg...',
    'g.h.icejeci.g...',
    'gh.h.iccci.hg...',
    'g.h.h.h.h.h.g...',
    'ggggggggggggg...'],
    [TColor($EDEDED), TColor($FFFF20), TColor($000000), TColor($20FF20), TColor($FFFF00), TColor($2E2E2E), TColor($972E2E), TColor($F0F0F0), TColor($A0A0A0), TColor($00FF00)]);
  { ikValgAv: Valg av (99907check_off.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '................',
    '.aaaaaaaaaaaaa..',
    '.ab.b.b.b.b.ba..',
    '.a.b.b.b.b.b.a..',
    '.ab.b.b.b.b.ba..',
    '.a.b.b.b.b.b.a..',
    '.ab.b.b.b.b.ba..',
    '.a.b.b.b.b.b.a..',
    '.ab.b.b.b.b.ba..',
    '.a.b.b.b.b.b.a..',
    '.ab.b.b.b.b.ba..',
    '.a.b.b.b.b.b.a..',
    '.aaaaaaaaaaaaa..'],
    [TColor($972E2E), TColor($F0F0F0)]);
  { ikBrukere: Brukere (418users.bmp) }
  Piksler([
    '..aaaaaaa.......',
    '.abbbbbbac......',
    'a......aac......',
    'abbbbbccccccccc.',
    'abbbddcccccccccc',
    'abbbdccccccccccc',
    'accccccccc....c.',
    'acccccccccc..cc.',
    'ccccccccccc..c.c',
    'cccc.....c......',
    'ccccc...cc.....c',
    'cccccc..c.c...cc',
    'ccccc......c...c',
    'acccc.....ccccc.',
    '.cccc....cc..c..',
    '..ccc.....c.....'],
    [TColor($848484), TColor($C6C6C6), TColor($000000), TColor($0000FF)]);
  { ikBruker: Bruker (99902user.bmp) }
  Piksler([
    '................',
    '................',
    '................',
    '................',
    '...aaaaaaaaa....',
    '...aaaaaaaaaa...',
    '..aaaaaaaaaaa...',
    '..aaaa.....a....',
    '..aaaaa...aa....',
    '..aaaaaa..a.a...',
    '..aaaaa......a..',
    '...aaaa.....aa..',
    '...aaaa....aa...',
    '....aaa.....a...',
    '....aa..aaaa....',
    '................'],
    [TColor($000000)]);


  { ikSikkerhet: backup-ikonet fra ibtool (del 3 i lag_piksler.py). }
  { ikSikkerhet: Backup og restore (417backup.bmp) }
  Piksler([
    '................',
    '................',
    '...aaaaaaaaaaaaa',
    '..a..bcccaacccb.',
    '..abbaaabccbaaab',
    '..abab..acbab..a',
    '.aaaaaaaaaaaaaa.',
    'a..bcccaacccb..a',
    'abbaaabccbaaabca',
    'abab..acbab..aba',
    'aba.a.acca.a.aba',
    'abab.baccab.baba',
    'abbaaabbbbaaaaba',
    'abcccccc.cbbbbca',
    'abcaa.aaaa.aabba',
    'aaaaaabaabaaaaaa'],
    [TColor($000000), TColor($848484), TColor($C6C6C6)]);


  { De bleke variantene ligger etter alle ikonene: ikon + IkonAntall. }
  IkonAntall := Bilder.Count;
  for I := 0 to Bleke.Count - 1 do
    Bilder.AddMasked(TBitmap(Bleke[I]), clFuchsia);
  Bleke.Free;
end;

function THovedForm.NyNode(Forelder: TTreeNode; const Tekst: string;
  Art: TNodeArt; Ikon: Integer): TTreeNode;
var
  Info: TNodeInfo;
begin
  Info := TNodeInfo.Create;
  Info.Art := Art;
  Info.Ikon := Ikon;
  Info.Navn := Tekst;
  Result := Tre.Items.AddChildObject(Forelder, Tekst, Info);
  Result.ImageIndex := Ikon;
  Result.SelectedIndex := Ikon;
end;

procedure THovedForm.LeggGruppe(Forelder: TTreeNode; const Tittel, ListeSQL: string;
  ExtractType: TExtractObjectTypes; Ikon: Integer);
var
  Node: TTreeNode;
  Info: TNodeInfo;
begin
  Node := NyNode(Forelder, Tittel, naGruppe, Ikon);
  Info := TNodeInfo(Node.Data);
  Info.Extract := ExtractType;
  Info.ListeSQL := ListeSQL;
  Tre.Items.AddChild(Node, '...');
end;

procedure THovedForm.ByggTre(Vis: TTilkobling);
const
  BrukerObjekter =
    'coalesce(rdb$system_flag, 0) = 0';
var
  Rot, Vert, DbNode: TTreeNode;
  I, J: Integer;
  T: TTilkobling;
  VertNavn, Fil: string;
begin
  { Som i ibtool: Servere, vertsmaskin, database, og under en tilkoblet
    database gruppene med objekter. Andre databaser kobles til ved å åpne dem. }
  Tre.Items.BeginUpdate;
  try
    Tre.Items.Clear;
    Rot := NyNode(nil, 'Servere', naServere, ikServere);
    for I := 0 to Tilkoblinger.Count - 1 do
    begin
      T := TTilkobling(Tilkoblinger[I]);
      DelSti(T.Sti, VertNavn, Fil);
      Vert := nil;
      for J := 0 to Rot.Count - 1 do
        if SameText(Rot.Items[J].Text, VertNavn) then
          Vert := Rot.Items[J];
      if Vert = nil then
        Vert := NyNode(Rot, VertNavn, naVert, ikVert);
      if (T = Aktiv) and DB.Connected then
      begin
        DbNode := NyNode(Vert, DatabaseTekst(T), naDatabase, ikDatabaseInne);
        TNodeInfo(DbNode.Data).Tilkobling := T;
        LeggGruppe(DbNode, 'Domener',
          'select trim(rdb$field_name), rdb$field_type, coalesce(rdb$field_scale, 0) ' +
          'from rdb$fields ' +
          'where ' + BrukerObjekter + ' and rdb$field_name not starting with ''RDB$'' ' +
          'order by 1', eoDomain, ikDomene);
        LeggGruppe(DbNode, 'Tabeller',
          'select trim(rdb$relation_name) from rdb$relations ' +
          'where ' + BrukerObjekter + ' and rdb$view_blr is null ' +
          'order by 1', eoTable, ikTabell);
        LeggGruppe(DbNode, 'Views',
          'select trim(rdb$relation_name) from rdb$relations ' +
          'where ' + BrukerObjekter + ' and rdb$view_blr is not null ' +
          'order by 1', eoView, ikView);
        LeggGruppe(DbNode, 'Prosedyrer',
          'select trim(rdb$procedure_name) from rdb$procedures ' +
          'where ' + BrukerObjekter + ' and rdb$package_name is null ' +
          'order by 1', eoProcedure, ikProsedyre);
        LeggGruppe(DbNode, 'Funksjoner',
          'select trim(rdb$function_name) from rdb$functions ' +
          'where ' + BrukerObjekter + ' and rdb$package_name is null ' +
          'and rdb$legacy_flag is not null and rdb$legacy_flag = 0 ' +
          'order by 1', eoProcedure, ikFunksjon);
        LeggGruppe(DbNode, 'Eksterne funksjoner',
          'select trim(rdb$function_name) from rdb$functions ' +
          'where ' + BrukerObjekter + ' and rdb$package_name is null ' +
          'and rdb$legacy_flag = 1 ' +
          'order by 1', eoFunction, ikEkstern);
        LeggGruppe(DbNode, 'Pakker',
          'select trim(rdb$package_name) from rdb$packages ' +
          'where ' + BrukerObjekter + ' order by 1', eoPackage, ikPakke);
        LeggGruppe(DbNode, 'Generatorer',
          'select trim(rdb$generator_name) from rdb$generators ' +
          'where ' + BrukerObjekter + ' order by 1', eoGenerator, ikGenerator);
        LeggGruppe(DbNode, 'Unntak',
          'select trim(rdb$exception_name) from rdb$exceptions ' +
          'where ' + BrukerObjekter + ' order by 1', eoException, ikUnntak);
        LeggGruppe(DbNode, 'Triggere',
          'select trim(rdb$trigger_name) from rdb$triggers ' +
          'where ' + BrukerObjekter + ' order by 1', eoTrigger, ikTrigger);
        LeggGruppe(DbNode, 'Indekser',
          'select trim(rdb$index_name) from rdb$indices ' +
          'where ' + BrukerObjekter + ' order by 1', eoIndexes, ikIndeks);
        LeggGruppe(DbNode, 'Roller',
          'select trim(rdb$role_name) from rdb$roles ' +
          'where ' + BrukerObjekter + ' or rdb$role_name = ''RDB$ADMIN'' ' +
          'order by 1', eoRole, ikRolle);
        LeggSystem(DbNode);
        Vert.Expanded := True;
        Vert.ImageIndex := ikVertInne;
        Vert.SelectedIndex := ikVertInne;
        DbNode.Expanded := True;
      end
      else
      begin
        DbNode := NyNode(Vert, DatabaseTekst(T), naDatabase, ikDatabase);
        TNodeInfo(DbNode.Data).Tilkobling := T;
        Tre.Items.AddChild(DbNode, '...');
        if T = Vis then
        begin
          Vert.Expanded := True;
          DbNode.Selected := True;
        end;
      end;
    end;
    { Uten tilkobling vises bare Servere. Pilen viser databasene. }
    if ((Aktiv <> nil) and DB.Connected) or (Vis <> nil) then
      Rot.Expanded := True;
  finally
    Tre.Items.EndUpdate;
  end;
end;

procedure THovedForm.KobleTilFraTre(Data: PtrInt);
var
  Indeks: Integer;
begin
  KoblerFraTre := False;
  Indeks := Tilkoblinger.IndexOf(TObject(Data));
  if Indeks < 0 then
    Exit;
  KobleTilMedPassord(TTilkobling(Tilkoblinger[Indeks]));
end;

function THovedForm.GeneratorVerdi(const Navn: string): Int64;
var
  Sporring: TIBSQL;
begin
  { gen_id med 0 leser verdien og lar generatoren stå. }
  Sporring := TIBSQL.Create(Self);
  try
    if not TR.Active then
      TR.StartTransaction;
    Sporring.Database := DB;
    Sporring.Transaction := TR;
    Sporring.ParamCheck := False;
    Sporring.SQL.Text := 'select gen_id(' + Sitat(Navn) + ', 0) from rdb$database';
    Sporring.ExecQuery;
    Result := Sporring.Fields[0].AsInt64;
    Sporring.Close;
  finally
    Sporring.Free;
  end;
end;

procedure THovedForm.LastGruppe(Node: TTreeNode);
var
  Info, Barn: TNodeInfo;
  BarnNode, MetaNode: TTreeNode;
  Sporring: TIBSQL;
  Navn, Tekst, Feil: string;
  B: Char;
  Ikon: Integer;
begin
  if (Node = nil) or (Node.Data = nil) then
    Exit;
  Info := TNodeInfo(Node.Data);
  if (Info.Art <> naGruppe) or Info.Lastet then
    Exit;
  Node.DeleteChildren;
  Feil := '';
  Sporring := TIBSQL.Create(Self);
  try
    if not TR.Active then
      TR.StartTransaction;
    Sporring.Database := DB;
    Sporring.Transaction := TR;
    Sporring.SQL.Text := Info.ListeSQL;
    Sporring.ExecQuery;
    while not Sporring.Eof do
    begin
      Navn := Trim(Sporring.Fields[0].AsString);
      if Navn <> '' then
      begin
        Tekst := Navn;
        Ikon := Info.Ikon;
        B := #0;
        if Info.Extract = eoDomain then
        begin
          B := TypeBokstav(Sporring.Fields[1].AsInteger, Sporring.Fields[2].AsInteger);
          Ikon := ikBokstav + Pos(B, Bokstaver) - 1;
        end;
        BarnNode := NyNode(Node, Tekst, naObjekt, Ikon);
        Barn := TNodeInfo(BarnNode.Data);
        Barn.Extract := Info.Extract;
        Barn.Navn := Navn;
        if B <> #0 then
          Barn.Beskrivelse := B + ': ' + BokstavNavn(B);
        { Tabeller, views og domener får en pil; innholdet hentes når den åpnes. }
        if Info.Extract in [eoTable, eoView, eoDomain] then
          Tre.Items.AddChild(BarnNode, '...');
        if Info.Extract = eoGenerator then
        begin
          try
            Barn.Verdi := GeneratorVerdi(Navn);
            Barn.HarVerdi := True;
            BarnNode.Text := Navn + ' = ' + IntToStr(Barn.Verdi);
          except
            on E: Exception do
              if Feil = '' then
                Feil := E.Message;
          end;
        end;
      end;
      Sporring.Next;
    end;
    Info.Lastet := True;
    if Node.Count = 0 then
      Tre.Items.AddChild(Node, '(ingen)')
    else
    begin
      { Som i ibtool: Metadata nederst viser hele gruppen. }
      MetaNode := NyNode(Node, 'Metadata', naMetadata, ikMetadata);
      TNodeInfo(MetaNode.Data).Extract := Info.Extract;
      TNodeInfo(MetaNode.Data).Navn := Info.Navn;
    end;
    if Feil <> '' then
      ShowMessage(Feil);
  except
    on E: Exception do
    begin
      Info.Lastet := False;
      ShowMessage(E.Message);
    end;
  end;
  Sporring.Free;
end;

function THovedForm.Sporring(const Sql: string): TIBSQL;
begin
  if not TR.Active then
    TR.StartTransaction;
  Result := TIBSQL.Create(Self);
  try
    Result.Database := DB;
    Result.Transaction := TR;
    Result.ParamCheck := False;
    Result.SQL.Text := Sql;
    Result.ExecQuery;
  except
    Result.Free;
    raise;
  end;
end;

function THovedForm.Detalj(Forelder: TTreeNode; const Tekst: string; Ikon: Integer;
  const Beskrivelse: string; const Definisjon: string): TTreeNode;
var
  Info: TNodeInfo;
begin
  Result := NyNode(Forelder, Tekst, naDetalj, Ikon);
  Info := TNodeInfo(Result.Data);
  Info.Beskrivelse := Beskrivelse;
  Info.Definisjon := Definisjon;
end;

function THovedForm.FlerLinjer(Forelder: TTreeNode; const Tekst: string; Ikon: Integer;
  const Beskrivelse: string; const Definisjon: string): TTreeNode;
var
  Linjer: TStringList;
  I: Integer;
  Linje: string;
  Def: string;
begin
  { Som i ibtool: første linje på noden, resten som linjer under den. }
  Def := Definisjon;
  if Def = '' then
    Def := Tekst;
  Linjer := TStringList.Create;
  try
    Linjer.Text := Trim(Tekst);
    Result := nil;
    for I := 0 to Linjer.Count - 1 do
    begin
      Linje := TrimRight(StringReplace(Linjer[I], #9, '    ', [rfReplaceAll]));
      if Result = nil then
      begin
        if Trim(Linje) = '' then
          Continue;
        Result := Detalj(Forelder, Trim(Linje), Ikon, Beskrivelse, Def);
      end
      else if Trim(Linje) <> '' then
        Detalj(Result, Linje, -1, Beskrivelse, Def);
    end;
    if Result = nil then
      Result := Detalj(Forelder, '', Ikon, Beskrivelse, Def);
  finally
    Linjer.Free;
  end;
end;

const
  { Kolonnene som LesType trenger, fra rdb$fields f med tegnsett og sortering. }
  TypeFelter =
    'f.rdb$field_type typ, coalesce(f.rdb$field_sub_type, 0) undertype, ' +
    'coalesce(f.rdb$field_scale, 0) skala, ' +
    'coalesce(f.rdb$character_length, f.rdb$field_length, 0) lengde, ' +
    'coalesce(f.rdb$field_precision, 0) presisjon, ' +
    'trim(cs.rdb$character_set_name) tegnsett, trim(co.rdb$collation_name) sortering, ' +
    'f.rdb$default_source standard, f.rdb$validation_source sjekk, ' +
    'f.rdb$computed_source beregnet, coalesce(f.rdb$null_flag, 0) ikkenull ';
  TypeKobling =
    'left join rdb$character_sets cs on cs.rdb$character_set_id = f.rdb$character_set_id ' +
    'left join rdb$collations co on co.rdb$character_set_id = f.rdb$character_set_id ' +
    'and co.rdb$collation_id = f.rdb$collation_id ';

function LesType(Q: TIBSQL): TTypeInfo;
begin
  Result.Typ := Q.FieldByName('TYP').AsInteger;
  Result.Undertype := Q.FieldByName('UNDERTYPE').AsInteger;
  Result.Skala := Q.FieldByName('SKALA').AsInteger;
  Result.Lengde := Q.FieldByName('LENGDE').AsInteger;
  Result.Presisjon := Q.FieldByName('PRESISJON').AsInteger;
  Result.Tegnsett := Trim(Q.FieldByName('TEGNSETT').AsString);
  Result.Sortering := Trim(Q.FieldByName('SORTERING').AsString);
  Result.Standard := Trim(Q.FieldByName('STANDARD').AsString);
  Result.Sjekk := Trim(Q.FieldByName('SJEKK').AsString);
  Result.Beregnet := Trim(Q.FieldByName('BEREGNET').AsString);
  Result.IkkeNull := Q.FieldByName('IKKENULL').AsInteger = 1;
end;

procedure THovedForm.LeggTypeDetaljer(Forelder: TTreeNode; const T: TTypeInfo);
var
  Typ: string;
begin
  Typ := TypeTekst(T);
  Detalj(Forelder, Typ, ikType, 'Datatype', Typ);
  if HarTegnsett(T) and (T.Tegnsett <> '') then
    Detalj(Forelder, T.Tegnsett, ikTegnsett, 'Tegnsett (character set)',
      'CHARACTER SET ' + T.Tegnsett);
  if HarTegnsett(T) and (T.Sortering <> '') and (T.Sortering <> T.Tegnsett) then
    Detalj(Forelder, T.Sortering, ikSortering, 'Sortering (collate)', 'COLLATE ' + T.Sortering);
  if T.Standard <> '' then
    Detalj(Forelder, UtenOrd(EnLinje(T.Standard), 'DEFAULT'), ikStandard, 'Standardverdi',
      EnLinje(T.Standard));
  if T.IkkeNull then
    Detalj(Forelder, 'NOT NULL', ikIkkeNull, 'Kan ikke være tom', 'NOT NULL');
  if T.Sjekk <> '' then
    FlerLinjer(Forelder, UtenOrd(T.Sjekk, 'CHECK'), ikSjekk, 'Check', T.Sjekk);
  if T.Beregnet <> '' then
    FlerLinjer(Forelder, T.Beregnet, ikBeregnet, 'Beregnet felt (computed by)',
      'COMPUTED BY ' + T.Beregnet);
end;

procedure THovedForm.LastDomene(Node: TTreeNode; const Domene: string);
var
  Q: TIBSQL;
begin
  Q := Sporring('select ' + TypeFelter + 'from rdb$fields f ' + TypeKobling +
    'where f.rdb$field_name = ' + SqlStreng(Domene));
  try
    if not Q.Eof then
      LeggTypeDetaljer(Node, LesType(Q));
  finally
    Q.Free;
  end;
end;

procedure THovedForm.LastTabell(Node: TTreeNode; const Tabell: string);
{ Som addchildstable i ibtool:
    Felter         hvert felt med type/domene, standardverdi, NOT NULL, check,
                   beregning og referanse; ikonet viser typen og nøkkelmerket
    Primærnøkkel   constraint med felter
    Unike nøkler   constraint med felter
    Fremmednøkler  constraint: felt -> tabell.felt, og regler ved update/delete
    Checks         constraint med betingelsen
    Triggere       med før/etter og insert/update/delete på ikonet
    Indekser       med felter eller uttrykk }
var
  Q: TIBSQL;
  T, Navn, Forrige, Felt, Art, Kilde, Def, Mot, Regel, Beskr, Tekst: string;
  Felter, Gruppe, CNode, FNode, N: TTreeNode;
  PrimFelt, UnikFelt, FremFelt, FeltIkon: TStringList;
  FeltNoder: TList;
  Merke, Nr, I, Typ, Verdi, Handling: Integer;
  Etter: Boolean;
  B: Char;
  TI: TTypeInfo;
  Feltliste: string;

  function Grupp(var G: TTreeNode; const Tittel: string; Ikon: Integer;
    const Beskrivelse: string): TTreeNode;
  begin
    if G = nil then
      G := Detalj(Node, Tittel, Ikon, Beskrivelse);
    Result := G;
  end;

  procedure FeltUnder(Forelder: TTreeNode; const F, Beskrivelse: string);
  begin
    { Feltnavn under en nøkkel eller indeks. Ikonet settes når feltene er lest. }
    FeltNoder.Add(Detalj(Forelder, F, -1, Beskrivelse));
  end;

  procedure FullforNokkel;
  begin
    { Definisjonen til forrige constraint, når alle feltene er lest. }
    if CNode = nil then
      Exit;
    TNodeInfo(CNode.Data).Definisjon := 'ALTER TABLE ' + SqlNavn(Tabell) +
      ' ADD CONSTRAINT ' + SqlNavn(TNodeInfo(CNode.Data).Navn) + ' ' + Def + ' (' +
      Feltliste + ')' + Mot + ';';
    CNode := nil;
  end;

var
  PrimGruppe, UnikGruppe, FremGruppe, SjekkGruppe, TrigGruppe, IndGruppe: TTreeNode;
begin
  T := SqlStreng(Tabell);
  PrimFelt := TStringList.Create;
  UnikFelt := TStringList.Create;
  FremFelt := TStringList.Create;
  FeltIkon := TStringList.Create;
  FeltNoder := TList.Create;
  PrimGruppe := nil;
  UnikGruppe := nil;
  FremGruppe := nil;
  SjekkGruppe := nil;
  TrigGruppe := nil;
  IndGruppe := nil;
  try
    Felter := Detalj(Node, 'Felter', ikFelter, 'Feltene i ' + Tabell);

    { Primærnøkkel og unike nøkler }
    CNode := nil;
    Q := Sporring('select trim(rc.rdb$constraint_name) navn, trim(rc.rdb$constraint_type) art, ' +
      'trim(s.rdb$field_name) felt from rdb$relation_constraints rc ' +
      'join rdb$index_segments s on s.rdb$index_name = rc.rdb$index_name ' +
      'where rc.rdb$relation_name = ' + T +
      ' and rc.rdb$constraint_type in (''PRIMARY KEY'', ''UNIQUE'') ' +
      'order by 2, 1, s.rdb$field_position');
    try
      Forrige := '';
      Mot := '';
      while not Q.Eof do
      begin
        Navn := Q.FieldByName('NAVN').AsString;
        Art := Q.FieldByName('ART').AsString;
        Felt := Q.FieldByName('FELT').AsString;
        if Navn <> Forrige then
        begin
          FullforNokkel;
          Def := Art;
          Feltliste := '';
          if Art = 'PRIMARY KEY' then
            CNode := Detalj(Grupp(PrimGruppe, 'Primærnøkkel', ikPrimaerGruppe,
              'Primærnøkkel (primary key)'), Navn, ikIndeks, 'Primærnøkkel')
          else
            CNode := Detalj(Grupp(UnikGruppe, 'Unike nøkler', ikUnikGruppe,
              'Unike nøkler (unique)'), Navn, ikIndeks, 'Unik nøkkel');
          TNodeInfo(CNode.Data).Navn := Navn;
          Forrige := Navn;
        end;
        if Art = 'PRIMARY KEY' then
          PrimFelt.Add(Felt)
        else
          UnikFelt.Add(Felt);
        if Feltliste <> '' then
          Feltliste := Feltliste + ', ';
        Feltliste := Feltliste + SqlNavn(Felt);
        FeltUnder(CNode, Felt, LowerCase(Art));
        Q.Next;
      end;
      FullforNokkel;
    finally
      Q.Free;
    end;

    { Fremmednøkler: felt -> tabell.felt, segment for segment }
    Q := Sporring('select trim(rc.rdb$constraint_name) navn, trim(s.rdb$field_name) felt, ' +
      'trim(rc2.rdb$relation_name) tabell, trim(s2.rdb$field_name) mot, ' +
      'trim(r.rdb$update_rule) oppdater, trim(r.rdb$delete_rule) slett ' +
      'from rdb$relation_constraints rc ' +
      'join rdb$ref_constraints r on r.rdb$constraint_name = rc.rdb$constraint_name ' +
      'join rdb$relation_constraints rc2 on rc2.rdb$constraint_name = r.rdb$const_name_uq ' +
      'join rdb$index_segments s on s.rdb$index_name = rc.rdb$index_name ' +
      'join rdb$index_segments s2 on s2.rdb$index_name = rc2.rdb$index_name ' +
      'and s2.rdb$field_position = s.rdb$field_position ' +
      'where rc.rdb$relation_name = ' + T + ' and rc.rdb$constraint_type = ''FOREIGN KEY'' ' +
      'order by 1, s.rdb$field_position');
    try
      Forrige := '';
      Kilde := '';
      while not Q.Eof do
      begin
        Navn := Q.FieldByName('NAVN').AsString;
        Felt := Q.FieldByName('FELT').AsString;
        if Navn <> Forrige then
        begin
          FullforNokkel;
          Def := 'FOREIGN KEY';
          Feltliste := '';
          Kilde := '';
          CNode := Detalj(Grupp(FremGruppe, 'Fremmednøkler', ikFremmedGruppe,
            'Fremmednøkler (foreign key)'), Navn, ikReferanse, 'Fremmednøkkel');
          TNodeInfo(CNode.Data).Navn := Navn;
          Forrige := Navn;
          { Reglene legges under constraint-navnet når de ikke er standard. }
          Regel := '';
          if Q.FieldByName('OPPDATER').AsString <> 'RESTRICT' then
            Regel := Regel + ' ON UPDATE ' + Q.FieldByName('OPPDATER').AsString;
          if Q.FieldByName('SLETT').AsString <> 'RESTRICT' then
            Regel := Regel + ' ON DELETE ' + Q.FieldByName('SLETT').AsString;
        end;
        if Feltliste <> '' then
        begin
          Feltliste := Feltliste + ', ';
          Kilde := Kilde + ', ';
        end;
        Feltliste := Feltliste + SqlNavn(Felt);
        Kilde := Kilde + SqlNavn(Q.FieldByName('MOT').AsString);
        Mot := ' REFERENCES ' + SqlNavn(Q.FieldByName('TABELL').AsString) + ' (' + Kilde + ')' + Regel;
        Tekst := Q.FieldByName('TABELL').AsString + '.' + Q.FieldByName('MOT').AsString;
        FremFelt.Values[Felt] := Tekst;
        FeltUnder(CNode, Felt, 'fremmednøkkel til ' + Tekst);
        Detalj(TTreeNode(FeltNoder[FeltNoder.Count - 1]), '→ ' + Tekst, ikReferanse,
          'Peker til ' + Tekst);
        Q.Next;
        if Q.Eof or (Q.FieldByName('NAVN').AsString <> Navn) then
        begin
          if Pos('ON UPDATE', Regel) > 0 then
            Detalj(CNode, Copy(Regel, Pos('ON UPDATE', Regel),
              Pos(' ON DELETE', Regel + ' ON DELETE') - Pos('ON UPDATE', Regel)), -1,
              'Hva som skjer når nøkkelen endres');
          if Pos('ON DELETE', Regel) > 0 then
            Detalj(CNode, Copy(Regel, Pos('ON DELETE', Regel), MaxInt), -1,
              'Hva som skjer når raden det pekes til, slettes');
        end;
      end;
      FullforNokkel;
      Mot := '';
    finally
      Q.Free;
    end;

    { Checks på tabellen }
    Q := Sporring('select trim(cc.rdb$constraint_name) navn, t.rdb$trigger_source kilde ' +
      'from rdb$relation_constraints rc ' +
      'join rdb$check_constraints cc on cc.rdb$constraint_name = rc.rdb$constraint_name ' +
      'join rdb$triggers t on t.rdb$trigger_name = cc.rdb$trigger_name and t.rdb$trigger_type = 1 ' +
      'where rc.rdb$relation_name = ' + T + ' and rc.rdb$constraint_type = ''CHECK'' order by 1');
    try
      while not Q.Eof do
      begin
        Navn := Q.FieldByName('NAVN').AsString;
        Kilde := Trim(Q.FieldByName('KILDE').AsString);
        CNode := Detalj(Grupp(SjekkGruppe, 'Checks', ikSjekkGruppe, 'Check-betingelser'),
          Navn, ikSjekk, 'Check',
          'ALTER TABLE ' + SqlNavn(Tabell) + ' ADD CONSTRAINT ' + SqlNavn(Navn) + ' ' + Kilde + ';');
        FlerLinjer(CNode, UtenOrd(Kilde, 'CHECK'), -1, 'Check', TNodeInfo(CNode.Data).Definisjon);
        CNode := nil;
        Q.Next;
      end;
    finally
      Q.Free;
    end;

    { Feltene, i rekkefølgen i tabellen }
    Q := Sporring('select trim(rf.rdb$field_name) felt, trim(rf.rdb$field_source) kilde, ' +
      TypeFelter + ', rf.rdb$default_source k_standard, coalesce(rf.rdb$null_flag, 0) k_ikkenull, ' +
      'trim(kco.rdb$collation_name) k_sortering, rf.rdb$identity_type identitet ' +
      'from rdb$relation_fields rf join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' +
      TypeKobling +
      'left join rdb$collations kco on kco.rdb$character_set_id = f.rdb$character_set_id ' +
      'and kco.rdb$collation_id = rf.rdb$collation_id ' +
      'where rf.rdb$relation_name = ' + T + ' order by rf.rdb$field_position');
    try
      while not Q.Eof do
      begin
        Felt := Q.FieldByName('FELT').AsString;
        Kilde := Q.FieldByName('KILDE').AsString;
        TI := LesType(Q);
        B := TypeBokstav(TI.Typ, TI.Skala);
        Merke := MerkeIngen;
        Beskr := BokstavNavn(B);
        if PrimFelt.IndexOf(Felt) >= 0 then
        begin
          Merke := MerkePrimaer;
          Beskr := Beskr + ', primærnøkkel';
        end
        else if UnikFelt.IndexOf(Felt) >= 0 then
        begin
          Merke := MerkeUnik;
          Beskr := Beskr + ', unik';
        end;
        if FremFelt.IndexOfName(Felt) >= 0 then
        begin
          Inc(Merke);
          Beskr := Beskr + ', fremmednøkkel til ' + FremFelt.Values[Felt];
        end;
        Nr := ikFelt + (Pos(B, Bokstaver) - 1) * 6 + Merke;
        FeltIkon.AddObject(Felt, TObject(PtrInt(Nr)));

        { Definisjonen, som i create table }
        if Pos('RDB$', Kilde) = 1 then
        begin
          if TI.Beregnet <> '' then
            Def := SqlNavn(Felt) + ' COMPUTED BY ' + TI.Beregnet
          else
          begin
            Def := SqlNavn(Felt) + ' ' + TypeTekst(TI);
            if HarTegnsett(TI) and (TI.Tegnsett <> '') then
              Def := Def + ' CHARACTER SET ' + TI.Tegnsett;
          end;
        end
        else
          Def := SqlNavn(Felt) + ' ' + SqlNavn(Kilde);
        if not Q.FieldByName('IDENTITET').IsNull then
        begin
          if Q.FieldByName('IDENTITET').AsInteger = 0 then
            Def := Def + ' GENERATED ALWAYS AS IDENTITY'
          else
            Def := Def + ' GENERATED BY DEFAULT AS IDENTITY';
        end;
        if Trim(Q.FieldByName('K_STANDARD').AsString) <> '' then
          Def := Def + ' ' + EnLinje(Q.FieldByName('K_STANDARD').AsString);
        if Q.FieldByName('K_IKKENULL').AsInteger = 1 then
          Def := Def + ' NOT NULL';
        if Q.FieldByName('K_SORTERING').AsString <> '' then
          Def := Def + ' COLLATE ' + Q.FieldByName('K_SORTERING').AsString;

        FNode := Detalj(Felter, Felt, Nr, Beskr, Def);
        TNodeInfo(FNode.Data).Navn := Felt;
        if Pos('RDB$', Kilde) <> 1 then
        begin
          { Domene: navnet, og domenets egen definisjon under det, som i ibtool. }
          N := Detalj(FNode, Kilde, ikDomene, 'Domene', '');
          TNodeInfo(N.Data).Definisjon := 'Domene ' + Kilde + ': ' + TypeTekst(TI);
          LeggTypeDetaljer(N, TI);
          if Trim(Q.FieldByName('K_STANDARD').AsString) <> '' then
            Detalj(FNode, UtenOrd(EnLinje(Q.FieldByName('K_STANDARD').AsString), 'DEFAULT'),
              ikStandard, 'Standardverdi for feltet', Def);
          if Q.FieldByName('K_IKKENULL').AsInteger = 1 then
            Detalj(FNode, 'NOT NULL', ikIkkeNull, 'Kan ikke være tom', Def);
          if Q.FieldByName('K_SORTERING').AsString <> '' then
            Detalj(FNode, Q.FieldByName('K_SORTERING').AsString, ikSortering,
              'Sortering (collate)', Def);
        end
        else
        begin
          { Uten domene står det som gjelder feltet, rett under feltet. }
          if Trim(Q.FieldByName('K_STANDARD').AsString) <> '' then
            TI.Standard := Q.FieldByName('K_STANDARD').AsString;
          if Q.FieldByName('K_IKKENULL').AsInteger = 1 then
            TI.IkkeNull := True;
          if Q.FieldByName('K_SORTERING').AsString <> '' then
            TI.Sortering := Q.FieldByName('K_SORTERING').AsString;
          LeggTypeDetaljer(FNode, TI);
        end;
        if not Q.FieldByName('IDENTITET').IsNull then
          Detalj(FNode, 'IDENTITY', ikBeregnet, 'Teller som gir verdien automatisk', Def);
        if FremFelt.IndexOfName(Felt) >= 0 then
          Detalj(FNode, '→ ' + FremFelt.Values[Felt], ikReferanse,
            'Fremmednøkkel til ' + FremFelt.Values[Felt], Def);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if Felter.Count = 0 then
      Detalj(Felter, '(ingen)', -1, '');

    { Triggere, uten dem Firebird lager for checks }
    Q := Sporring('select trim(t.rdb$trigger_name) navn, t.rdb$trigger_type typ, ' +
      'coalesce(t.rdb$trigger_sequence, 0) pos, coalesce(t.rdb$trigger_inactive, 0) inaktiv ' +
      'from rdb$triggers t where t.rdb$relation_name = ' + T +
      ' and coalesce(t.rdb$system_flag, 0) = 0 and not exists (select 1 from rdb$check_constraints cc ' +
      'where cc.rdb$trigger_name = t.rdb$trigger_name) ' +
      'order by mod(t.rdb$trigger_type + 1, 2), 3, t.rdb$trigger_type, 1');
    try
      while not Q.Eof do
      begin
        Navn := Q.FieldByName('NAVN').AsString;
        Typ := Q.FieldByName('TYP').AsInteger;
        { Typen er kodet i biter: bit 0 før/etter, så to biter per handling. }
        Verdi := Typ + 1;
        Etter := Odd(Verdi);
        if Etter then
          Beskr := 'after '
        else
          Beskr := 'before ';
        Handling := (Verdi shr 1) and 3;
        for I := 0 to 2 do
        begin
          case (Verdi shr (1 + 2 * I)) and 3 of
            1: Tekst := 'insert';
            2: Tekst := 'update';
            3: Tekst := 'delete';
          else
            Tekst := '';
          end;
          if Tekst <> '' then
          begin
            if I > 0 then
              Beskr := Beskr + ' or ';
            Beskr := Beskr + Tekst;
          end;
        end;
        Beskr := Beskr + ', posisjon ' + Q.FieldByName('POS').AsString;
        Tekst := Navn;
        if Q.FieldByName('INAKTIV').AsInteger = 1 then
        begin
          Tekst := Tekst + ' (inaktiv)';
          Beskr := Beskr + ', inaktiv';
        end;
        if Handling in [1..3] then
          Nr := ikTriggerFor + Ord(Etter) * 3 + Handling - 1
        else
          Nr := ikTrigger;
        N := NyNode(Grupp(TrigGruppe, 'Triggere', ikTrigger, 'Triggere på ' + Tabell),
          Tekst, naObjekt, Nr);
        TNodeInfo(N.Data).Extract := eoTrigger;
        TNodeInfo(N.Data).Navn := Navn;
        TNodeInfo(N.Data).Beskrivelse := Beskr;
        Q.Next;
      end;
    finally
      Q.Free;
    end;

    { Indekser, også dem Firebird lager for nøklene }
    Q := Sporring('select trim(i.rdb$index_name) navn, coalesce(i.rdb$unique_flag, 0) unik, ' +
      'coalesce(i.rdb$index_type, 0) synkende, coalesce(i.rdb$index_inactive, 0) inaktiv, ' +
      'i.rdb$expression_source uttrykk, trim(s.rdb$field_name) felt ' +
      'from rdb$indices i left join rdb$index_segments s on s.rdb$index_name = i.rdb$index_name ' +
      'where i.rdb$relation_name = ' + T + ' order by 1, s.rdb$field_position');
    try
      Forrige := '';
      CNode := nil;
      while not Q.Eof do
      begin
        Navn := Q.FieldByName('NAVN').AsString;
        if Navn <> Forrige then
        begin
          if Q.FieldByName('UNIK').AsInteger = 1 then
            Nr := ikIndeksUnik
          else
            Nr := ikIndeksStig;
          Def := 'CREATE ';
          Beskr := 'Indeks';
          if Q.FieldByName('UNIK').AsInteger = 1 then
          begin
            Def := Def + 'UNIQUE ';
            Beskr := Beskr + ', unik';
          end;
          if Q.FieldByName('SYNKENDE').AsInteger = 1 then
          begin
            Inc(Nr);
            Def := Def + 'DESCENDING ';
            Beskr := Beskr + ', synkende';
          end;
          Def := Def + 'INDEX ' + SqlNavn(Navn) + ' ON ' + SqlNavn(Tabell);
          Tekst := Navn;
          if Q.FieldByName('INAKTIV').AsInteger = 1 then
          begin
            Tekst := Tekst + ' (inaktiv)';
            Beskr := Beskr + ', inaktiv';
          end;
          CNode := Detalj(Grupp(IndGruppe, 'Indekser', ikIndeks, 'Indekser på ' + Tabell),
            Tekst, Nr, Beskr);
          TNodeInfo(CNode.Data).Navn := Navn;
          Kilde := Trim(Q.FieldByName('UTTRYKK').AsString);
          if Kilde <> '' then
          begin
            TNodeInfo(CNode.Data).Definisjon := Def + ' COMPUTED BY ' + Kilde + ';';
            FlerLinjer(CNode, Kilde, ikBeregnet, 'Indeks på uttrykk',
              TNodeInfo(CNode.Data).Definisjon);
          end
          else
            TNodeInfo(CNode.Data).Definisjon := Def + ' ()';
          Feltliste := '';
          Forrige := Navn;
        end;
        Felt := Q.FieldByName('FELT').AsString;
        if Felt <> '' then
        begin
          if Feltliste <> '' then
            Feltliste := Feltliste + ', ';
          Feltliste := Feltliste + SqlNavn(Felt);
          TNodeInfo(CNode.Data).Definisjon := Def + ' (' + Feltliste + ');';
          FeltUnder(CNode, Felt, 'felt i indeksen');
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;

    { Feltnavnene under nøkler og indekser får samme ikon som feltet. }
    for I := 0 to FeltNoder.Count - 1 do
    begin
      N := TTreeNode(FeltNoder[I]);
      Nr := FeltIkon.IndexOf(N.Text);
      if Nr >= 0 then
      begin
        N.ImageIndex := Integer(PtrInt(FeltIkon.Objects[Nr]));
        N.SelectedIndex := N.ImageIndex;
        TNodeInfo(N.Data).Definisjon := TNodeInfo(Felter.Items[Nr].Data).Definisjon;
      end;
    end;
  finally
    PrimFelt.Free;
    UnikFelt.Free;
    FremFelt.Free;
    FeltIkon.Free;
    FeltNoder.Free;
  end;
end;

procedure THovedForm.LastDetaljer(Node: TTreeNode);
var
  Info: TNodeInfo;
begin
  if (Node = nil) or (Node.Data = nil) then
    Exit;
  Info := TNodeInfo(Node.Data);
  if Info.Lastet then
    Exit;
  Screen.Cursor := crHourGlass;
  Tre.Items.BeginUpdate;
  try
    Node.DeleteChildren;
    try
      if Info.Extract = eoDomain then
        LastDomene(Node, Info.Navn)
      else
        LastTabell(Node, Info.Navn);
      Info.Lastet := True;
    except
      on E: Exception do
      begin
        Node.DeleteChildren;
        Tre.Items.AddChild(Node, '(feil: ' + EnLinje(E.Message) + ')');
      end;
    end;
    if Node.Count = 0 then
      Tre.Items.AddChild(Node, '(ingen)');
  finally
    Tre.Items.EndUpdate;
    Screen.Cursor := crDefault;
  end;
end;

{ ---------------------------------------------------------------------------
  System under databasen, som i ibtool: Statistikk (gstat), Validering (gfix)
  og Brukere (sec$users). Valgene slås av og på med klikk eller mellomrom,
  og dobbeltklikk på Statistikk eller Validering kjører med valgene som er på.
  --------------------------------------------------------------------------- }

procedure THovedForm.RutenettDblClick(Sender: TObject);
var
  P: TPoint;
  C: TPoint;
  Kol: Integer;
begin
  { Feltet under musen i raden som er valgt. }
  P := Rutenett.ScreenToClient(Mouse.CursorPos);
  C := Rutenett.MouseCoord(P.X, P.Y);
  if C.Y < 1 then
    Exit;
  Kol := C.X;
  if dgIndicator in Rutenett.Options then
    Dec(Kol);
  if (Kol < 0) or (Kol >= Rutenett.Columns.Count) then
    Exit;
  if Q.Active then
    VisFelt(Rutenett.Columns[Kol].Field);
end;

procedure THovedForm.VisFelt(F: TField);
var
  Bytes: TBytes;
  M: TMemoryStream;
  S: RawByteString;
  Vindu: TBlobVindu;
begin
  if F = nil then
    Exit;
  if F.IsNull then
  begin
    SettStatus(F.FieldName + ' er tomt (NULL)');
    Exit;
  end;
  if F is TBlobField then
  begin
    M := TMemoryStream.Create;
    try
      TBlobField(F).SaveToStream(M);
      SetLength(Bytes, M.Size);
      if M.Size > 0 then
        Move(M.Memory^, Bytes[0], M.Size);
    finally
      M.Free;
    end;
  end
  else
  begin
    S := F.AsString;
    SetLength(Bytes, Length(S));
    if Length(S) > 0 then
      Move(S[1], Bytes[0], Length(S));
  end;
  Vindu := TBlobVindu.Lag(Self, F.FieldName, Bytes, F.DataType in [ftMemo, ftWideMemo, ftFmtMemo],
    SqlTekst.Font);
  try
    Vindu.ShowModal;
  finally
    Vindu.Free;
  end;
end;

procedure THovedForm.LeggSystem(DbNode: TTreeNode);
var
  Sys, N, V: TTreeNode;

  procedure Valg(Forelder: TTreeNode; const Tekst, Bryter, Liste, Beskrivelse: string);
  var
    V: TTreeNode;
    Ikon: Integer;
  begin
    if Pos(',' + Bryter + ',', Liste) > 0 then
      Ikon := ikValgPa
    else
      Ikon := ikValgAv;
    V := Detalj(Forelder, Tekst, Ikon, Bryter + ': ' + Beskrivelse +
      '. Klikk for å slå av eller på.');
    TNodeInfo(V.Data).Navn := Bryter;
    TNodeInfo(V.Data).Handling := hnValg;
  end;

begin
  Sys := Detalj(DbNode, 'System', ikSystem, 'Statistikk, validering og brukere');
  TNodeInfo(Sys.Data).Handling := hnSystem;

  N := Detalj(Sys, 'Statistikk', ikStatistikk,
    'Dobbeltklikk for å kjøre gstat med valgene som er på');
  TNodeInfo(N.Data).Handling := hnStatistikk;
  Valg(N, 'Datasider', '-d', StatValg, 'fyllingsgrad og antall sider for hver tabell');
  Valg(N, 'Indekssider', '-i', StatValg, 'dybde, nøkler og fordeling for hver indeks');
  Valg(N, 'Postversjoner', '-r', StatValg, 'gamle versjoner av postene (søppel som sweep rydder)');
  Valg(N, 'Systemtabeller', '-s', StatValg, 'ta med Firebirds egne tabeller');
  Valg(N, 'Bare header', '-h', StatValg, 'bare hodesiden: transaksjoner, sidestørrelse, ODS');

  N := Detalj(Sys, 'Validering', ikValgPa,
    'Dobbeltklikk for å kjøre gfix med valgene som er på');
  TNodeInfo(N.Data).Handling := hnValidering;
  Valg(N, 'Valider', '-v', ValValg, 'sjekk sidene og strukturen i databasen');
  Valg(N, 'Fullt', '-full', ValValg, 'sjekk også postene og blobene (sammen med Valider eller Reparer)');
  Valg(N, 'Bare les, ikke rett', '-n', ValValg, 'valider uten å rette noe');
  Valg(N, 'Ignorer sjekksum', '-ignore', ValValg, 'se bort fra sjekksumfeil på sidene');
  Valg(N, 'Reparer', '-mend', ValValg, 'merker ødelagte poster så en sikkerhetskopi går gjennom. ' +
    'Endrer databasen');
  Valg(N, 'Sweep', '-sweep', ValValg, 'rydd bort gamle postversjoner');
  Valg(N, 'Limbo-transaksjoner', '-list', ValValg, 'vis to-fase-transaksjoner som henger');
  Valg(N, 'Fjern skygger', '-kill', ValValg, 'fjern referanser til skyggefiler som mangler');

  N := Detalj(Sys, 'Backup og restore', ikSikkerhet,
    'Sikkerhetskopi med gbak. Dobbeltklikk på det du vil gjøre');
  TNodeInfo(N.Data).Handling := hnSikkerhet;
  V := Detalj(N, 'Backup …', ikSikkerhet,
    'Ta en sikkerhetskopi (.fbk) av databasen. Kopien lagres på denne maskinen');
  TNodeInfo(V.Data).Handling := hnBackup;
  V := Detalj(N, 'Restore over denne databasen …', ikSikkerhet,
    'Erstatt innholdet i databasen med en sikkerhetskopi. Navn og sti beholdes');
  TNodeInfo(V.Data).Handling := hnRestore;
  V := Detalj(N, 'Restore som ny database …', ikSikkerhet,
    'Gjenopprett en sikkerhetskopi til en ny databasefil på samme server');
  TNodeInfo(V.Data).Handling := hnRestoreNy;

  N := Detalj(Sys, 'Brukere', ikBrukere, 'Brukerne på serveren. Høyreklikk for ny bruker');
  TNodeInfo(N.Data).Handling := hnBrukere;
  Tre.Items.AddChild(N, '...');
end;

function THovedForm.TilkoblingFor(N: TTreeNode): TTilkobling;
begin
  Result := nil;
  while (N <> nil) and (Result = nil) do
  begin
    if N.Data <> nil then
      Result := TNodeInfo(N.Data).Tilkobling;
    N := N.Parent;
  end;
end;

procedure THovedForm.VelgValg(N: TTreeNode);
var
  Info: TNodeInfo;
  Pa: Boolean;
  Liste: string;
begin
  if (N = nil) or (N.Data = nil) or (N.Parent = nil) or (N.Parent.Data = nil) then
    Exit;
  Info := TNodeInfo(N.Data);
  if Info.Handling <> hnValg then
    Exit;
  Pa := N.ImageIndex <> ikValgPa;
  if Pa then
    N.ImageIndex := ikValgPa
  else
    N.ImageIndex := ikValgAv;
  N.SelectedIndex := N.ImageIndex;
  if TNodeInfo(N.Parent.Data).Handling = hnStatistikk then
    Liste := StatValg
  else
    Liste := ValValg;
  Liste := StringReplace(Liste, ',' + Info.Navn + ',', ',', [rfReplaceAll]);
  if Pa then
    Liste := Liste + Info.Navn + ',';
  if TNodeInfo(N.Parent.Data).Handling = hnStatistikk then
    StatValg := Liste
  else
    ValValg := Liste;
end;

procedure THovedForm.TreKlikk(Sender: TObject);
var
  P: TPoint;
  N: TTreeNode;
begin
  { Klikk på selve valget (ikon eller tekst), ikke på linjene til venstre. }
  P := Tre.ScreenToClient(Mouse.CursorPos);
  N := Tre.GetNodeAt(P.X, P.Y);
  if (N <> nil) and (N.Data <> nil) and (TNodeInfo(N.Data).Handling = hnValg) and
     (P.X >= N.DisplayIconLeft) then
    VelgValg(N);
end;

procedure THovedForm.TreTast(Sender: TObject; var Key: Char);
begin
  if (Key = ' ') and (Tre.Selected <> nil) and (Tre.Selected.Data <> nil) and
     (TNodeInfo(Tre.Selected.Data).Handling = hnValg) then
  begin
    VelgValg(Tre.Selected);
    Key := #0;
  end;
end;

function THovedForm.KjorVerktoy(const Navn, Tittel: string; Koe: TStrings;
  T: TTilkobling; const Merknad: string): Boolean;
var
  Fil: string;
  Vindu: TGbakVindu;
  I: Integer;
  Arg: array of string;
begin
  Result := False;
  Fil := VerktoyProgram(Navn);
  if Fil = '' then
  begin
    ShowMessage('Fant ikke ' + Navn + '. Installer Firebird-verktøyene, eller legg ' +
      Navn + ' i PATH.');
    Exit;
  end;
  { Første kommando starter vinduet, resten legges i kø. }
  Arg := Koe[0].Split([#9]);
  Vindu := TGbakVindu.Lag(Self, Tittel, Fil, Arg, T.Bruker, T.Passord);
  try
    for I := 1 to Koe.Count - 1 do
      Vindu.LeggTilKommando(Koe[I].Split([#9]));
    if Merknad <> '' then
      Vindu.Merknad(Merknad);
    Vindu.ShowModal;
    Result := Vindu.Ok;
  finally
    Vindu.Free;
  end;
end;

procedure THovedForm.KjorSystem(Node: TTreeNode);
var
  Info: TNodeInfo;
  T: TTilkobling;
  Koe: TStringList;
  Vert, DbFil, Liste, Navn, Tittel, Merk, Bryter, Valgt: string;
  Gjenkoble, Statistikk: Boolean;
  I: Integer;
  N: TTreeNode;

  function Har(const B: string): Boolean;
  begin
    Result := Pos(',' + B + ',', Liste) > 0;
  end;

const
  StatBrytere: array[0..3] of string = ('-d', '-i', '-r', '-s');
  EkstraBrytere: array[0..2] of string = ('-sweep', '-list', '-kill');

begin
  if (Node = nil) or (Node.Data = nil) then
    Exit;
  Info := TNodeInfo(Node.Data);
  T := TilkoblingFor(Node);
  if (T = nil) or not HarPassord(T) then
    Exit;
  Statistikk := Info.Handling = hnStatistikk;
  Koe := TStringList.Create;
  try
    Merk := '';
    if Statistikk then
    begin
      Navn := 'gstat';
      Tittel := 'Statistikk for ' + T.Navn;
      Liste := StatValg;
      if Har('-h') then
        Koe.Add('-h' + #9 + T.Sti)
      else
      begin
        Valgt := '';
        for Bryter in StatBrytere do
          if Har(Bryter) then
            Valgt := Valgt + Bryter + #9;
        Koe.Add(Valgt + T.Sti);
      end;
    end
    else
    begin
      Navn := 'gfix';
      Tittel := 'Validering av ' + T.Navn;
      Liste := ValValg;
      if Har('-mend') then
      begin
        if MessageDlg('Reparer endrer databasen: ødelagte poster merkes som borte, ' +
          'så en sikkerhetskopi kan gå gjennom.' + LineEnding + LineEnding +
          'Ta en sikkerhetskopi av databasefilen først.' + LineEnding + LineEnding +
          'Vil du reparere ' + T.Navn + '?', mtWarning, [mbYes, mbNo], 0) <> mrYes then
          Exit;
        Valgt := '-mend' + #9;
        if Har('-full') then
          Valgt := Valgt + '-full' + #9;
        if Har('-ignore') then
          Valgt := Valgt + '-ignore' + #9;
        Koe.Add(Valgt + T.Sti);
      end
      else if Har('-v') then
      begin
        Valgt := '-v' + #9;
        if Har('-full') then
          Valgt := Valgt + '-full' + #9;
        if Har('-n') then
          Valgt := Valgt + '-n' + #9;
        if Har('-ignore') then
          Valgt := Valgt + '-ignore' + #9;
        Koe.Add(Valgt + T.Sti);
      end;
      for Bryter in EkstraBrytere do
        if Har(Bryter) then
          Koe.Add(Bryter + #9 + T.Sti);
      if Koe.Count = 0 then
      begin
        ShowMessage('Slå på minst ett av valgene under Validering.');
        Exit;
      end;
      DelSti(T.Sti, Vert, DbFil);
      if not SameText(Vert, 'Lokal') and (Har('-v') or Har('-mend')) then
        Merk := 'Merk: Validering gir sikrest svar når ingen andre er koblet til databasen.';
      if Har('-v') and not Har('-mend') then
        Merk := Merk + LineEnding + 'gfix skriver ingenting når den ikke finner feil.';
    end;

    { Lokal fil: Fbverktoy har databasen åpen med innebygd Firebird, så vi kobler
      fra mens verktøyet kjører, og til igjen etterpå (som ved sikkerhetskopi). }
    DelSti(T.Sti, Vert, DbFil);
    Gjenkoble := (T = Aktiv) and DB.Connected and SameText(Vert, 'Lokal');
    if Gjenkoble then
    begin
      if not HaandterUlagret then
        Exit;
      KobleFra;
    end;
    KjorVerktoy(Navn, Tittel, Koe, T, Trim(Merk));
    if Gjenkoble then
    begin
      KobleTil(T);
      ApneSystemIgjen(Info.Handling);
    end;
  finally
    Koe.Free;
  end;
end;

procedure THovedForm.KjorSystemClick(Sender: TObject);
begin
  if (MenyNode <> nil) and (MenyNode.Data <> nil) and
     (TNodeInfo(MenyNode.Data).Handling in [hnBackup, hnRestore, hnRestoreNy]) then
    KjorSikkerhet(MenyNode)
  else
    KjorSystem(MenyNode);
end;

procedure THovedForm.ApneSystemIgjen(Handling: THandling);
var
  I: Integer;
  N: TTreeNode;
begin
  { Etter at databasen er koblet til igjen, er treet bygd på nytt:
    åpne System og noden vi kom fra. }
  for I := 0 to Tre.Items.Count - 1 do
  begin
    N := Tre.Items[I];
    if (N.Data <> nil) and (Handling <> hnIngen) and (TNodeInfo(N.Data).Handling = Handling) then
    begin
      if N.Parent <> nil then
      begin
        if N.Parent.Parent <> nil then
          N.Parent.Parent.Expanded := True;
        N.Parent.Expanded := True;
      end;
      N.Selected := True;
      N.MakeVisible;
      Break;
    end;
  end;
end;

procedure THovedForm.KjorSikkerhet(Node: TTreeNode);
var
  T: TTilkobling;
  Handling: THandling;
  Fil: string;
  VarTilkoblet: Boolean;
begin
  { Backup og restore under System bruker de samme rutinene som høyreklikk
    på databasen, med denne databasen som valgt tilkobling. }
  if (Node = nil) or (Node.Data = nil) then
    Exit;
  T := TilkoblingFor(Node);
  if T = nil then
    Exit;
  Handling := TNodeInfo(Node.Data).Handling;
  MenyNode := Node;
  MenyTilkobling := T;
  DelSti(T.Sti, MenyVert, Fil);
  VarTilkoblet := (T = Aktiv) and DB.Connected;
  case Handling of
    hnBackup: SikkerhetskopiClick(nil);
    hnRestore: ErstattClick(nil);
    hnRestoreNy: GjenopprettNyClick(nil);
  end;
  { Etter backup eller restore av den tilkoblede databasen er treet bygd på nytt. }
  if VarTilkoblet and (T = Aktiv) and DB.Connected then
    ApneSystemIgjen(Handling);
end;

procedure THovedForm.LastBrukere(Node: TTreeNode);
var
  Info, BInfo: TNodeInfo;
  Q: TIBSQL;
  N: TTreeNode;
  Navn, Fullt, Beskr: string;
begin
  Info := TNodeInfo(Node.Data);
  if Info.Lastet then
    Exit;
  Tre.Items.BeginUpdate;
  try
    Node.DeleteChildren;
    try
      Q := Sporring('select trim(sec$user_name) navn, trim(coalesce(sec$first_name, '''')) fornavn, ' +
        'trim(coalesce(sec$middle_name, '''')) mellomnavn, trim(coalesce(sec$last_name, '''')) etternavn, ' +
        'sec$active aktiv, sec$admin er_admin, trim(sec$plugin) brukerplugin from sec$users order by 1');
      try
        while not Q.Eof do
        begin
          Navn := Q.FieldByName('NAVN').AsString;
          Fullt := Trim(EnLinje(Q.FieldByName('FORNAVN').AsString + ' ' +
            Q.FieldByName('MELLOMNAVN').AsString + ' ' + Q.FieldByName('ETTERNAVN').AsString));
          Beskr := 'Bruker, ' + Q.FieldByName('BRUKERPLUGIN').AsString;
          if Q.FieldByName('ER_ADMIN').AsBoolean then
            Beskr := Beskr + ', administrator';
          if not Q.FieldByName('AKTIV').AsBoolean then
            Beskr := Beskr + ', inaktiv';
          if Fullt <> '' then
            N := Detalj(Node, Navn + '  (' + Fullt + ')', ikBruker, Beskr)
          else
            N := Detalj(Node, Navn, ikBruker, Beskr);
          BInfo := TNodeInfo(N.Data);
          BInfo.Navn := Navn;
          BInfo.Handling := hnBruker;
          BInfo.Definisjon := 'Bruker:        ' + Navn + LineEnding +
            'Fornavn:       ' + Q.FieldByName('FORNAVN').AsString + LineEnding +
            'Mellomnavn:    ' + Q.FieldByName('MELLOMNAVN').AsString + LineEnding +
            'Etternavn:     ' + Q.FieldByName('ETTERNAVN').AsString + LineEnding +
            'Plugin:        ' + Q.FieldByName('BRUKERPLUGIN').AsString + LineEnding +
            'Administrator: ' + BoolToStr(Q.FieldByName('ER_ADMIN').AsBoolean, 'ja', 'nei') + LineEnding +
            'Aktiv:         ' + BoolToStr(Q.FieldByName('AKTIV').AsBoolean, 'ja', 'nei');
          Q.Next;
        end;
      finally
        Q.Free;
      end;
      Info.Lastet := True;
    except
      on E: Exception do
      begin
        Node.DeleteChildren;
        Tre.Items.AddChild(Node, '(feil: ' + EnLinje(E.Message) + ')');
      end;
    end;
    if Node.Count = 0 then
      Tre.Items.AddChild(Node, '(ingen)');
  finally
    Tre.Items.EndUpdate;
  end;
end;

function THovedForm.BrukerDialog(Ny: Boolean; var Navn, Passord, Fornavn, Mellomnavn,
  Etternavn: string; var Admin, Aktiv: Boolean): Boolean;
var
  Dialog: TForm;
  ENavn, EPassord, EPassord2, EFornavn, EMellomnavn, EEtternavn: TEdit;
  CAdmin, CAktiv: TCheckBox;
  Etikett: TLabel;
  Ok, Avbryt: TButton;
  procedure Felt(const Tittel: string; Rad: Integer; Ut: TEdit; Hemmelig: Boolean);
  begin
    Etikett := TLabel.Create(Dialog);
    Etikett.Parent := Dialog;
    Etikett.Caption := Tittel;
    Etikett.SetBounds(12, Rad, 120, 22);
    Ut.Parent := Dialog;
    Ut.SetBounds(136, Rad - 2, 320, 26);
    if Hemmelig then
      Ut.PasswordChar := '*';
  end;
begin
  Dialog := TForm.Create(Self);
  try
    if Ny then
      Dialog.Caption := 'Ny bruker'
    else
      Dialog.Caption := 'Endre bruker ' + Navn;
    Dialog.Position := poScreenCenter;
    Dialog.BorderStyle := bsDialog;
    Dialog.ClientWidth := 472;
    Dialog.ClientHeight := 330;
    ENavn := TEdit.Create(Dialog);
    EPassord := TEdit.Create(Dialog);
    EPassord2 := TEdit.Create(Dialog);
    EFornavn := TEdit.Create(Dialog);
    EMellomnavn := TEdit.Create(Dialog);
    EEtternavn := TEdit.Create(Dialog);
    Felt('Brukernavn', 16, ENavn, False);
    Felt('Passord', 50, EPassord, True);
    Felt('Gjenta passord', 84, EPassord2, True);
    Felt('Fornavn', 118, EFornavn, False);
    Felt('Mellomnavn', 152, EMellomnavn, False);
    Felt('Etternavn', 186, EEtternavn, False);
    if not Ny then
    begin
      ENavn.ReadOnly := True;
      ENavn.Enabled := False;
      EPassord.TextHint := 'uendret';
      EPassord2.TextHint := 'uendret';
    end;
    CAdmin := TCheckBox.Create(Dialog);
    CAdmin.Parent := Dialog;
    CAdmin.Caption := 'Administrator (kan styre brukere)';
    CAdmin.SetBounds(136, 220, 320, 24);
    CAktiv := TCheckBox.Create(Dialog);
    CAktiv.Parent := Dialog;
    CAktiv.Caption := 'Aktiv (kan logge inn)';
    CAktiv.SetBounds(136, 248, 320, 24);
    ENavn.Text := Navn;
    EFornavn.Text := Fornavn;
    EMellomnavn.Text := Mellomnavn;
    EEtternavn.Text := Etternavn;
    CAdmin.Checked := Admin;
    CAktiv.Checked := Aktiv;
    Ok := TButton.Create(Dialog);
    Ok.Parent := Dialog;
    Ok.Caption := 'OK';
    Ok.ModalResult := mrOk;
    Ok.Default := True;
    Ok.SetBounds(276, 290, 88, 28);
    Avbryt := TButton.Create(Dialog);
    Avbryt.Parent := Dialog;
    Avbryt.Caption := 'Avbryt';
    Avbryt.ModalResult := mrCancel;
    Avbryt.Cancel := True;
    Avbryt.SetBounds(372, 290, 88, 28);
    repeat
      Result := Dialog.ShowModal = mrOk;
      if not Result then
        Exit;
      if Trim(ENavn.Text) = '' then
        ShowMessage('Skriv et brukernavn.')
      else if EPassord.Text <> EPassord2.Text then
        ShowMessage('Passordene er ikke like.')
      else if Ny and (EPassord.Text = '') then
        ShowMessage('En ny bruker må ha et passord.')
      else
        Break;
    until False;
    Navn := UpperCase(Trim(ENavn.Text));
    Passord := EPassord.Text;
    Fornavn := Trim(EFornavn.Text);
    Mellomnavn := Trim(EMellomnavn.Text);
    Etternavn := Trim(EEtternavn.Text);
    Admin := CAdmin.Checked;
    Aktiv := CAktiv.Checked;
  finally
    Dialog.Free;
  end;
end;

procedure THovedForm.BrukerSql(const Sql: string);
var
  Tr2: TIBTransaction;
  Q: TIBSQL;
begin
  { Egen transaksjon som lagres med en gang, så den ikke blandes med arbeidet
    i SQL-vinduet som ikke er lagret med commit. }
  Tr2 := TIBTransaction.Create(nil);
  Q := TIBSQL.Create(nil);
  try
    Tr2.DefaultDatabase := DB;
    Tr2.StartTransaction;
    Q.Database := DB;
    Q.Transaction := Tr2;
    Q.ParamCheck := False;
    Q.SQL.Text := Sql;
    try
      Q.ExecQuery;
      Tr2.Commit;
    except
      Tr2.Rollback;
      raise;
    end;
  finally
    Q.Free;
    Tr2.Free;
  end;
end;

function FinnBrukere(N: TTreeNode): TTreeNode;
begin
  Result := N;
  while (Result <> nil) and ((Result.Data = nil) or
    (TNodeInfo(Result.Data).Handling <> hnBrukere)) do
    Result := Result.Parent;
end;

procedure THovedForm.NyBrukerClick(Sender: TObject);
var
  Navn, Passord, Fornavn, Mellomnavn, Etternavn, Sql: string;
  Admin, Aktiv: Boolean;
  B: TTreeNode;
begin
  Navn := '';
  Fornavn := '';
  Mellomnavn := '';
  Etternavn := '';
  Admin := False;
  Aktiv := True;
  if not BrukerDialog(True, Navn, Passord, Fornavn, Mellomnavn, Etternavn, Admin, Aktiv) then
    Exit;
  Sql := 'create user ' + SqlNavn(Navn) + ' password ' + SqlStreng(Passord) +
    ' firstname ' + SqlStreng(Fornavn) + ' middlename ' + SqlStreng(Mellomnavn) +
    ' lastname ' + SqlStreng(Etternavn);
  if Aktiv then
    Sql := Sql + ' active'
  else
    Sql := Sql + ' inactive';
  if Admin then
    Sql := Sql + ' grant admin role';
  try
    BrukerSql(Sql);
    SettStatus('Brukeren ' + Navn + ' er laget');
  except
    on E: Exception do
      ShowMessage('Kunne ikke lage brukeren:' + LineEnding + E.Message);
  end;
  B := FinnBrukere(MenyNode);
  if B <> nil then
  begin
    MenyNode := B;
    OppdaterClick(nil);
  end;
end;

procedure THovedForm.EndreBrukerClick(Sender: TObject);
var
  Navn, Passord, Fornavn, Mellomnavn, Etternavn, Sql: string;
  Admin, Aktiv: Boolean;
  Q: TIBSQL;
  B: TTreeNode;
begin
  if (MenyNode = nil) or (MenyNode.Data = nil) or
     (TNodeInfo(MenyNode.Data).Handling <> hnBruker) then
    Exit;
  Navn := TNodeInfo(MenyNode.Data).Navn;
  Q := Sporring('select trim(coalesce(sec$first_name, '''')) fornavn, ' +
    'trim(coalesce(sec$middle_name, '''')) mellomnavn, trim(coalesce(sec$last_name, '''')) etternavn, ' +
    'sec$active aktiv, sec$admin er_admin from sec$users where sec$user_name = ' + SqlStreng(Navn));
  try
    if Q.Eof then
      Exit;
    Fornavn := Q.FieldByName('FORNAVN').AsString;
    Mellomnavn := Q.FieldByName('MELLOMNAVN').AsString;
    Etternavn := Q.FieldByName('ETTERNAVN').AsString;
    Aktiv := Q.FieldByName('AKTIV').AsBoolean;
    Admin := Q.FieldByName('ER_ADMIN').AsBoolean;
  finally
    Q.Free;
  end;
  if not BrukerDialog(False, Navn, Passord, Fornavn, Mellomnavn, Etternavn, Admin, Aktiv) then
    Exit;
  if (Passord <> '') and SameText(Navn, DB.Params.Values['user_name']) then
    if MessageDlg('Du endrer passordet til brukeren du er koblet til med.' + LineEnding +
      'Husk å endre passordet i tilkoblingen også (høyreklikk på databasen, Endre).' +
      LineEnding + LineEnding + 'Fortsette?', mtWarning, [mbYes, mbNo], 0) <> mrYes then
      Exit;
  Sql := 'alter user ' + SqlNavn(Navn);
  if Passord <> '' then
    Sql := Sql + ' password ' + SqlStreng(Passord);
  Sql := Sql + ' firstname ' + SqlStreng(Fornavn) + ' middlename ' + SqlStreng(Mellomnavn) +
    ' lastname ' + SqlStreng(Etternavn);
  if not SameText(Navn, 'SYSDBA') then
  begin
    if Aktiv then
      Sql := Sql + ' active'
    else
      Sql := Sql + ' inactive';
    if Admin then
      Sql := Sql + ' grant admin role'
    else
      Sql := Sql + ' revoke admin role';
  end;
  try
    BrukerSql(Sql);
    SettStatus('Brukeren ' + Navn + ' er endret');
  except
    on E: Exception do
      ShowMessage('Kunne ikke endre brukeren:' + LineEnding + E.Message);
  end;
  B := FinnBrukere(MenyNode);
  if B <> nil then
  begin
    MenyNode := B;
    OppdaterClick(nil);
  end;
end;

procedure THovedForm.SlettBrukerClick(Sender: TObject);
var
  Navn: string;
  B: TTreeNode;
begin
  if (MenyNode = nil) or (MenyNode.Data = nil) or
     (TNodeInfo(MenyNode.Data).Handling <> hnBruker) then
    Exit;
  Navn := TNodeInfo(MenyNode.Data).Navn;
  if SameText(Navn, 'SYSDBA') then
  begin
    ShowMessage('SYSDBA kan ikke slettes.');
    Exit;
  end;
  if SameText(Navn, DB.Params.Values['user_name']) then
  begin
    ShowMessage('Du er koblet til som ' + Navn + ', og kan ikke slette den brukeren nå.');
    Exit;
  end;
  if MessageDlg('Slette brukeren ' + Navn + ' fra serveren?' + LineEnding +
    'Brukeren kan da ikke logge inn på noen database på denne serveren.',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  try
    BrukerSql('drop user ' + SqlNavn(Navn));
    SettStatus('Brukeren ' + Navn + ' er slettet');
  except
    on E: Exception do
      ShowMessage('Kunne ikke slette brukeren:' + LineEnding + E.Message);
  end;
  B := FinnBrukere(MenyNode);
  if B <> nil then
  begin
    MenyNode := B;
    OppdaterClick(nil);
  end;
end;

procedure THovedForm.TreExpanding(Sender: TObject; Node: TTreeNode;
  var AllowExpansion: Boolean);
var
  Info: TNodeInfo;
begin
  AllowExpansion := True;
  if (Node = nil) or (Node.Data = nil) then
    Exit;
  Info := TNodeInfo(Node.Data);
  case Info.Art of
    naGruppe:
      LastGruppe(Node);
    naObjekt:
      if Info.Extract in [eoTable, eoView, eoDomain] then
        LastDetaljer(Node);
    naDetalj:
      if Info.Handling = hnBrukere then
        LastBrukere(Node);
    naDatabase:
      if (Info.Tilkobling <> Aktiv) or not DB.Connected then
      begin
        { Å åpne en database kobler til den. Treet bygges da på nytt,
          så det må skje etter at denne hendelsen er ferdig. }
        AllowExpansion := False;
        if not KoblerFraTre then
        begin
          KoblerFraTre := True;
          Application.QueueAsyncCall(KobleTilFraTre, PtrInt(Info.Tilkobling));
        end;
      end;
  end;
end;

procedure THovedForm.VisMetadata(Info: TNodeInfo);
var
  I: Integer;
  Verdi: Int64;
  Linje: string;
begin
  MetaTekst.Clear;
  if (Info = nil) or not (Info.Art in [naObjekt, naMetadata]) then
    Exit;
  if Info.Art = naMetadata then
  begin
    Screen.Cursor := crHourGlass;
    try
      try
        Extract.Items.Clear;
        Extract.ExtractObject(Info.Extract, '', []);
        for I := 0 to Extract.Items.Count - 1 do
          MetaTekst.Lines.Add(Extract.Items[I]);
        if MetaTekst.Lines.Count = 0 then
          MetaTekst.Lines.Add('(ingen metadata)');
      except
        on E: Exception do
          MetaTekst.Lines.Add(E.Message);
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    Sider.ActivePage := SideMeta;
    Exit;
  end;
  if Info.Extract = eoGenerator then
  begin
    try
      Verdi := GeneratorVerdi(Info.Navn);
      Info.HarVerdi := True;
      Info.Verdi := Verdi;
      Linje := Info.Navn + ' = ' + IntToStr(Verdi);
      if (Tre.Selected <> nil) and (Tre.Selected.Data = Info) and
         (Tre.Selected.Text <> Linje) then
        Tre.Selected.Text := Linje;
      MetaTekst.Lines.Add('/* Siste verdi: ' + IntToStr(Verdi) + ' */');
      MetaTekst.Lines.Add('');
    except
      on E: Exception do
      begin
        MetaTekst.Lines.Add('/* ' + E.Message + ' */');
        MetaTekst.Lines.Add('');
      end;
    end;
  end;
  try
    Extract.Items.Clear;
    Extract.ExtractObject(Info.Extract, Info.Navn, [etIndex, etForeign, etCheck, etTrigger, etGrant]);
    for I := 0 to Extract.Items.Count - 1 do
      MetaTekst.Lines.Add(Extract.Items[I]);
    if MetaTekst.Lines.Count = 0 then
      MetaTekst.Lines.Add('(ingen metadata)');
  except
    on E: Exception do
      MetaTekst.Lines.Add(E.Message);
  end;
end;

procedure THovedForm.TreChange(Sender: TObject; Node: TTreeNode);
var
  Info: TNodeInfo;
begin
  if (Node = nil) or (Node.Data = nil) then
    Exit;
  Info := TNodeInfo(Node.Data);
  case Info.Art of
    naObjekt:
      begin
        VisMetadata(Info);
        if Info.HarVerdi then
          SettStatus(Info.Navn + ' = ' + IntToStr(Info.Verdi))
        else if Info.Beskrivelse <> '' then
          SettStatus(Info.Navn + '   ' + Info.Beskrivelse)
        else
          SettStatus(Info.Navn);
      end;
    naMetadata:
      begin
        VisMetadata(Info);
        SettStatus('Metadata for ' + LowerCase(Info.Navn));
      end;
    naDetalj:
      begin
        if Info.Definisjon <> '' then
          MetaTekst.Lines.Text := Info.Definisjon;
        if Info.Beskrivelse <> '' then
          SettStatus(Node.Text + '   ' + Info.Beskrivelse)
        else
          SettStatus(Node.Text);
      end;
    naDatabase:
      if Info.Tilkobling <> nil then
        SettStatus(Info.Tilkobling.Sti);
  else
    SettStatus(Info.Navn);
  end;
end;

procedure THovedForm.TreDblClick(Sender: TObject);
var
  Info: TNodeInfo;
begin
  if (Tre.Selected = nil) or (Tre.Selected.Data = nil) then
    Exit;
  Info := TNodeInfo(Tre.Selected.Data);
  if (Info.Art = naObjekt) and (Info.Extract = eoGenerator) then
  begin
    Sider.ActivePage := SideSQL;
    SqlTekst.Text := 'select gen_id(' + Sitat(Info.Navn) + ', 0) from rdb$database';
    KjorSQL;
  end
  else if (Info.Art = naObjekt) and (Info.Extract in [eoTable, eoView]) then
    VisData(Info.Navn)
  else if Info.Handling in [hnStatistikk, hnValidering] then
    KjorSystem(Tre.Selected)
  else if Info.Handling in [hnBackup, hnRestore, hnRestoreNy] then
    KjorSikkerhet(Tre.Selected)
  else if Info.Handling = hnBruker then
  begin
    MenyNode := Tre.Selected;
    MenyTilkobling := TilkoblingFor(MenyNode);
    EndreBrukerClick(nil);
  end
  else if Tre.Selected.HasChildren then
    { Treet folder ikke ut selv ved dobbeltklikk (se ByggVindu), så det gjøres her
      for alle andre noder. Dobbeltklikk på en tabell viser bare dataene. }
    Tre.Selected.Expanded := not Tre.Selected.Expanded;
end;

procedure THovedForm.TreDeletion(Sender: TObject; Node: TTreeNode);
begin
  if Node.Data <> nil then
  begin
    TObject(Node.Data).Free;
    Node.Data := nil;
  end;
end;

function THovedForm.ForsteOrd(const Sql: string): string;
var
  I: Integer;
  S: string;
begin
  S := Trim(Sql);
  I := 1;
  while (I <= Length(S)) and (S[I] in [' ', #9, #10, #13, '(']) do
    Inc(I);
  Result := '';
  while (I <= Length(S)) and not (S[I] in [' ', #9, #10, #13, '(']) do
  begin
    Result := Result + S[I];
    Inc(I);
  end;
  Result := LowerCase(Result);
end;

procedure THovedForm.VisData(const Tabell: string);
begin
  Sider.ActivePage := SideSQL;
  SqlTekst.Text := 'select first 200 * from ' + Sitat(Tabell);
  KjorSQL;
end;

function THovedForm.SqlStart: TPoint;
var
  Linje: string;
begin
  { Der Firebird har linje 1, kolonne 1: første tegn etter blanke foran,
    i merket tekst eller i hele vinduet. Samme regel som Trim i KjorSQL.
    Posisjonen er logisk, det vil si bytes, slik Firebird teller. }
  if SqlTekst.SelAvail then
    Result := SqlTekst.BlockBegin
  else
    Result := Point(1, 1);
  while Result.Y <= SqlTekst.Lines.Count do
  begin
    Linje := SqlTekst.Lines[Result.Y - 1];
    while (Result.X <= Length(Linje)) and (Linje[Result.X] <= ' ') do
      Inc(Result.X);
    if Result.X <= Length(Linje) then
      Exit;
    Inc(Result.Y);
    Result.X := 1;
  end;
end;

function THovedForm.FlyttTilFeil(const Melding: string; Start: TPoint): Boolean;
var
  R: TRegExpr;
  Linje, Kolonne, Antall: Integer;
  Tekst: string;
  P: TPoint;
begin
  { Firebird teller fra starten av setningen, kolonnen i bytes og tab som 1.
    Feil i SQL:        Token unknown - line 2, column 5
                       At line 2, column 5
    Feil i execute block mens den kjører:
                       At block line: 2, col: 5
    Linjer fra prosedyrer og triggere gjelder ikke teksten i vinduet. }
  Result := False;
  R := TRegExpr.Create;
  try
    R.ModifierI := True;
    R.Expression := 'line\s+(\d+),\s*column\s+(\d+)';
    if not R.Exec(Melding) then
    begin
      R.Expression := 'at\s+block\s+line:\s*(\d+),\s*col:\s*(\d+)';
      if not R.Exec(Melding) then
        Exit;
    end;
    Linje := StrToIntDef(R.Match[1], 0);
    Kolonne := StrToIntDef(R.Match[2], 0);
  finally
    R.Free;
  end;
  if (Linje < 1) or (Kolonne < 1) then
    Exit;
  P.Y := Start.Y + Linje - 1;
  if Linje = 1 then
    P.X := Start.X + Kolonne - 1
  else
    P.X := Kolonne;
  Antall := SqlTekst.Lines.Count;
  if Antall = 0 then
    Exit;
  if P.Y > Antall then
    P.Y := Antall;
  Tekst := SqlTekst.Lines[P.Y - 1];
  { «Unexpected end of command» kan peke forbi slutten av linjen. }
  if P.X > Length(Tekst) + 1 then
    P.X := Length(Tekst) + 1;
  Sider.ActivePage := SideSQL;
  SqlTekst.LogicalCaretXY := P;
  SqlTekst.EnsureCursorPosVisible;
  if SqlTekst.CanFocus then
    SqlTekst.SetFocus;
  Result := True;
end;

procedure THovedForm.KjorSQL;
var
  Sql, Ord: string;
  Start: TPoint;
begin
  if not DB.Connected then
  begin
    ShowMessage('Ingen database er koblet til');
    Exit;
  end;
  Start := SqlStart;
  if SqlTekst.SelAvail then
    Sql := SqlTekst.SelText
  else
    Sql := SqlTekst.Text;
  Sql := Trim(Sql);
  if (Sql <> '') and (Sql[Length(Sql)] = ';') then
    Delete(Sql, Length(Sql), 1);
  Sql := Trim(Sql);
  if Sql = '' then
    Exit;
  Ord := ForsteOrd(Sql);
  try
    Q.Close;
    if not TR.Active then
      TR.StartTransaction;
    Q.SQL.Text := Sql;
    if (Ord = 'select') or (Ord = 'with') then
    begin
      Q.Open;
      Q.Last;
      SettStatus(IntToStr(Q.RecordCount) + ' rader');
      Q.First;
      Sider.ActivePage := SideSQL;
    end
    else
    begin
      Q.ExecSQL;
      Ulagret := True;
      SettStatus('Utført. Rader: ' + IntToStr(Q.RowsAffected));
    end;
  except
    on E: Exception do
    begin
      FlyttTilFeil(E.Message, Start);
      ShowMessage(E.Message);
    end;
  end;
  OppdaterKnapper;
end;

procedure THovedForm.SettStatus(const Tekst: string);
begin
  { Med SimplePanel = False vises ikke SimpleText, bare panelene. }
  Status.Panels[0].Text := Tekst;
end;

procedure THovedForm.OppdaterPosisjon;
var
  P, S: TPoint;
  Linje, Kolonne: Integer;
  Tekst: string;
begin
  { Viser posisjonen slik Firebird ville oppgitt den i en feilmelding:
    linje fra starten av det som kjøres, kolonne i bytes, tab som 1. }
  if (Status = nil) or (Status.Panels.Count < 2) or (SqlTekst = nil) then
    Exit;
  P := SqlTekst.LogicalCaretXY;
  S := SqlStart;
  if (P.Y < S.Y) or ((P.Y = S.Y) and (P.X < S.X)) then
    Tekst := 'Før SQL  (rad ' + IntToStr(P.Y) + ')'
  else
  begin
    Linje := P.Y - S.Y + 1;
    if P.Y = S.Y then
      Kolonne := P.X - S.X + 1
    else
      Kolonne := P.X;
    Tekst := Format('Linje %d, kolonne %d', [Linje, Kolonne]);
    if Linje <> P.Y then
      Tekst := Tekst + Format('  (rad %d)', [P.Y]);
  end;
  Status.Panels[1].Text := Tekst;
end;

procedure THovedForm.SqlEndret(Sender: TObject; Changes: TSynStatusChanges);
begin
  if Changes * [scCaretX, scCaretY, scSelection, scModified] <> [] then
    OppdaterPosisjon;
  if (Linjal <> nil) and (Changes * [scCaretX, scCaretY, scLeftChar] <> []) then
    Linjal.Invalidate;
  if scModified in Changes then
    SettTittel;
  OppdaterVerktoy;
end;

procedure THovedForm.MetaEndret(Sender: TObject; Changes: TSynStatusChanges);
begin
  if (MetaLinjal <> nil) and (Changes * [scCaretX, scCaretY, scLeftChar] <> []) then
    MetaLinjal.Invalidate;
  OppdaterVerktoy;
end;

procedure THovedForm.SideByttet(Sender: TObject);
begin
  OppdaterVerktoy;
end;

function THovedForm.AktivEditor: TSynEdit;
begin
  if Sider.ActivePage = SideMeta then
    Result := MetaTekst
  else
    Result := SqlTekst;
end;

procedure THovedForm.OppdaterVerktoy;
var
  ISql: Boolean;
begin
  { Klipp ut, lim inn og angre gjelder SQL-vinduet. Kopier og skriv ut
    gjelder fanen som vises, så metadata også kan kopieres og skrives ut. }
  if (KnappAngre = nil) or (Sider = nil) or (SqlTekst = nil) or (MetaTekst = nil) then
    Exit;
  ISql := Sider.ActivePage = SideSQL;
  KnappKlipp.Enabled := ISql and SqlTekst.SelAvail;
  KnappKopier.Enabled := AktivEditor.SelAvail;
  KnappLimInn.Enabled := ISql;
  KnappAngre.Enabled := ISql and SqlTekst.CanUndo;
  KnappSkrivUt.Enabled := AktivEditor.Lines.Count > 0;
end;

procedure THovedForm.SettTittel;
var
  Tekst: string;
begin
  Tekst := 'Fbverktoy';
  if FilNavn <> '' then
  begin
    Tekst := Tekst + ' - ' + ExtractFileName(FilNavn);
    if SqlTekst.Modified then
      Tekst := Tekst + ' *';
  end;
  if Caption <> Tekst then
    Caption := Tekst;
end;

function THovedForm.FilKanForkastes: Boolean;
begin
  { Spør bare når teksten kommer fra en fil og er endret etterpå. }
  Result := True;
  if (FilNavn = '') or not SqlTekst.Modified then
    Exit;
  case QuestionDlg('SQL-filen er endret',
    ExtractFileName(FilNavn) + ' er endret siden den ble lagret.', mtConfirmation,
    [mrYes, 'Lagre', mrNo, 'Ikke lagre', mrCancel, 'Avbryt'], 0) of
    mrYes: Result := LagreFil(False);
    mrNo: Result := True;
  else
    Result := False;
  end;
end;

function THovedForm.LagreFil(SomNy: Boolean): Boolean;
var
  Dialog: TSaveDialog;
  Navn: string;
begin
  Result := False;
  Navn := FilNavn;
  if SomNy or (Navn = '') then
  begin
    Dialog := TSaveDialog.Create(Self);
    try
      Dialog.Title := 'Lagre SQL';
      Dialog.Filter := 'SQL (*.sql)|*.sql|Alle filer|*';
      Dialog.DefaultExt := 'sql';
      Dialog.Options := Dialog.Options + [ofOverwritePrompt];
      if Navn <> '' then
      begin
        Dialog.InitialDir := ExtractFilePath(Navn);
        Dialog.FileName := ExtractFileName(Navn);
      end;
      if not Dialog.Execute then
        Exit;
      Navn := Dialog.FileName;
    finally
      Dialog.Free;
    end;
  end;
  try
    SqlTekst.Lines.SaveToFile(Navn);
  except
    on E: Exception do
    begin
      ShowMessage(E.Message);
      Exit;
    end;
  end;
  FilNavn := Navn;
  SqlTekst.Modified := False;
  SettTittel;
  SettStatus('Lagret ' + FilNavn);
  Result := True;
end;

procedure THovedForm.NyFilClick(Sender: TObject);
begin
  if not FilKanForkastes then
    Exit;
  SqlTekst.Clear;
  SqlTekst.Modified := False;
  FilNavn := '';
  SettTittel;
  Sider.ActivePage := SideSQL;
  SqlTekst.SetFocus;
end;

procedure THovedForm.ApneClick(Sender: TObject);
var
  Dialog: TOpenDialog;
begin
  if not FilKanForkastes then
    Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := 'Åpne SQL';
    Dialog.Filter := 'SQL (*.sql)|*.sql|Alle filer|*';
    if FilNavn <> '' then
      Dialog.InitialDir := ExtractFilePath(FilNavn);
    if not Dialog.Execute then
      Exit;
    try
      SqlTekst.Lines.LoadFromFile(Dialog.FileName);
    except
      on E: Exception do
      begin
        ShowMessage(E.Message);
        Exit;
      end;
    end;
    FilNavn := Dialog.FileName;
  finally
    Dialog.Free;
  end;
  SqlTekst.Modified := False;
  SettTittel;
  Sider.ActivePage := SideSQL;
  SqlTekst.SetFocus;
  SettStatus('Åpnet ' + FilNavn);
end;

procedure THovedForm.LagreClick(Sender: TObject);
begin
  LagreFil(False);
end;

procedure THovedForm.KlippClick(Sender: TObject);
begin
  Sider.ActivePage := SideSQL;
  SqlTekst.CutToClipboard;
  SqlTekst.SetFocus;
end;

procedure THovedForm.KopierClick(Sender: TObject);
begin
  AktivEditor.CopyToClipboard;
end;

procedure THovedForm.LimInnClick(Sender: TObject);
begin
  Sider.ActivePage := SideSQL;
  SqlTekst.PasteFromClipboard;
  SqlTekst.SetFocus;
end;

procedure THovedForm.AngreClick(Sender: TObject);
begin
  Sider.ActivePage := SideSQL;
  SqlTekst.Undo;
  SqlTekst.SetFocus;
end;

procedure THovedForm.SkrivUtClick(Sender: TObject);
var
  Ed: TSynEdit;
  Dialog: TPrintDialog;
  C: TCanvas;
  Marg, Topp, Bunn, Y, LinjeH, Tegn, Side, I: Integer;
  Linje, Del, Tittel: string;
  procedure Hode;
  begin
    C.Font.Style := [fsBold];
    C.TextOut(Marg, Topp, Tittel);
    C.TextOut(Printer.PageWidth - Marg - C.TextWidth('Side ' + IntToStr(Side)),
      Topp, 'Side ' + IntToStr(Side));
    C.Font.Style := [];
    C.Line(Marg, Topp + LinjeH, Printer.PageWidth - Marg, Topp + LinjeH);
    Y := Topp + LinjeH * 2;
  end;
  procedure Skriv(const T: string);
  begin
    if Y + LinjeH > Bunn then
    begin
      Printer.NewPage;
      Inc(Side);
      Hode;
    end;
    C.TextOut(Marg, Y, T);
    Inc(Y, LinjeH);
  end;
begin
  { Skriver ut fanen som vises, SQL eller metadata, i svart på hvitt.
    Tab blir mellomrom, og lange linjer brytes. }
  Ed := AktivEditor;
  if Ed.Lines.Count = 0 then
    Exit;
  Dialog := TPrintDialog.Create(Self);
  try
    if not Dialog.Execute then
      Exit;
  finally
    Dialog.Free;
  end;
  if Ed = MetaTekst then
    Tittel := 'Metadata'
  else if FilNavn <> '' then
    Tittel := ExtractFileName(FilNavn)
  else
    Tittel := 'SQL';
  if (Tre.Selected <> nil) and (Ed = MetaTekst) then
    Tittel := Tittel + ': ' + Tre.Selected.Text;
  try
    Printer.Title := 'Fbverktoy - ' + Tittel;
    Printer.BeginDoc;
    try
      C := Printer.Canvas;
      C.Font.Name := 'Monospace';
      C.Font.Size := 10;
      C.Font.Color := clBlack;
      C.Pen.Color := clBlack;
      C.Brush.Style := bsClear;
      Marg := Round(Printer.XDPI * 15 / 25.4);
      Topp := Round(Printer.YDPI * 15 / 25.4);
      Bunn := Printer.PageHeight - Topp;
      LinjeH := Round(C.TextHeight('Åg') * 1.15);
      Tegn := (Printer.PageWidth - 2 * Marg) div Max(1, C.TextWidth('M'));
      if Tegn < 20 then
        Tegn := 20;
      Side := 1;
      Hode;
      for I := 0 to Ed.Lines.Count - 1 do
      begin
        Linje := StringReplace(Ed.Lines[I], #9, StringOfChar(' ', Ed.TabWidth),
          [rfReplaceAll]);
        if Linje = '' then
          Skriv('')
        else
          while Linje <> '' do
          begin
            Del := UTF8Copy(Linje, 1, Tegn);
            Skriv(Del);
            Linje := UTF8Copy(Linje, Tegn + 1, MaxInt);
          end;
      end;
    finally
      Printer.EndDoc;
    end;
    SettStatus('Skrevet ut: ' + Tittel + ', ' + IntToStr(Side) + ' side(r)');
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
end;

procedure THovedForm.LinjalTegn(Sender: TObject);
var
  Ed: TSynEdit;
  Boks: TPaintBox;
  C: TCanvas;
  Forskyvning, Venstre, Siste, Kol, X, Bredde, Hoyde, Y, Markor: Integer;
  Tegn, Tall: string;
begin
  { Som i ibtool:  3 ....+....1....+....2  der tallet til venstre er
    kolonnen markøren står i, og en svart blokk markerer den på linjalen.
    Kolonnen her er den du ser på skjermen. Statuslinjen viser kolonnen
    slik Firebird teller den, og der teller æøå to og tab én. }
  { Samme linjal over SQL-vinduet og metadatavinduet. }
  Boks := TPaintBox(Sender);
  if Boks = MetaLinjal then
    Ed := MetaTekst
  else
    Ed := SqlTekst;
  C := Boks.Canvas;
  C.Brush.Style := bsSolid;
  C.Brush.Color := clWhite;
  C.FillRect(0, 0, Boks.Width, Boks.Height);
  C.Font.Assign(Ed.Font);
  C.Font.Color := clBlack;
  Hoyde := Boks.Height;
  Y := (Hoyde - C.TextHeight('0')) div 2;
  C.Pen.Color := clBlack;
  C.Line(0, Hoyde - 1, Boks.Width, Hoyde - 1);

  { Fra SqlTekst sine koordinater til linjalens, så tegnene står rett over teksten. }
  Forskyvning := Ed.ClientOrigin.X - Boks.ClientOrigin.X;
  Venstre := Ed.LeftChar;
  Bredde := Ed.ScreenXYToPixels(Point(Venstre + 1, 1)).X -
    Ed.ScreenXYToPixels(Point(Venstre, 1)).X;
  if Bredde < 1 then
    Exit;
  Siste := Venstre + Ed.CharsInWindow;
  Markor := Ed.CaretX;

  { Tallet i margen til venstre }
  Tall := IntToStr(Markor);
  X := Forskyvning + Ed.Gutter.Width - C.TextWidth(Tall) - 6;
  if X < 2 then
    X := 2;
  C.Brush.Style := bsClear;
  C.TextOut(X, Y, Tall);

  C.ClipRect := Rect(Forskyvning + Ed.Gutter.Width, 0, Boks.Width, Hoyde);
  C.Clipping := True;
  try
    for Kol := Venstre to Siste do
    begin
      if Kol mod 10 = 0 then
        Tegn := IntToStr((Kol div 10) mod 10)
      else if Kol mod 5 = 0 then
        Tegn := '+'
      else
        Tegn := '.';
      X := Forskyvning + Ed.ScreenXYToPixels(Point(Kol, 1)).X;
      if Kol = Markor then
      begin
        C.Brush.Style := bsSolid;
        C.Brush.Color := clBlack;
        C.FillRect(X, 1, X + Bredde, Hoyde - 1);
        C.Brush.Style := bsClear;
        C.Font.Color := clWhite;
        C.TextOut(X + (Bredde - C.TextWidth(Tegn)) div 2, Y, Tegn);
        C.Font.Color := clBlack;
      end
      else
        C.TextOut(X + (Bredde - C.TextWidth(Tegn)) div 2, Y, Tegn);
    end;
  finally
    C.Clipping := False;
  end;
end;

procedure THovedForm.OppdaterKnapper;
var
  Inne: Boolean;
begin
  { Kjør når en database er tilkoblet. Commit og Rollback bare når noe
    er endret og ikke er lagret med commit eller rullet tilbake. }
  Inne := DB.Connected;
  if not Inne then
    Ulagret := False;
  KnappKjor.Enabled := Inne;
  KnappCommit.Enabled := Inne and Ulagret;
  KnappRollback.Enabled := Inne and Ulagret;
end;

function THovedForm.HaandterUlagret: Boolean;
begin
  { True betyr at det er trygt å gå videre og koble fra. }
  Result := True;
  if not (Ulagret and DB.Connected and TR.Active) then
    Exit;
  case QuestionDlg('Endringer som ikke er lagret',
    'Det finnes endringer som ikke er lagret med commit.' + LineEnding +
    'Hva vil du gjøre med dem?', mtConfirmation,
    [mrYes, 'Commit', mrNo, 'Rollback', mrCancel, 'Avbryt'], 0) of
    mrYes:
      begin
        CommitClick(nil);
        Result := not Ulagret;
      end;
    mrNo:
      begin
        RollbackClick(nil);
        Result := not Ulagret;
      end;
  else
    Result := False;
  end;
end;

procedure THovedForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := HaandterUlagret and FilKanForkastes;
end;

end.
