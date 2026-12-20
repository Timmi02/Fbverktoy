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
  SynEdit, SynEditTypes, SynHighlighterSQL, SynCompletion, SynEditKeyCmds,
  IBDatabase, IBQuery, IBSQL, IBExtract, LConvEncoding, LCLIntf, SynEditWrappedView, IB, IBDatabaseInfo, Clipbrd, IBUpdateSQL, Variants, Grids, fbsqlsyn, diagram, fbtyper, sammenlign, profil, om, sprak, hjelp;

type
  TTilkobling = class
    Navn: string;
    Sti: string;
    Bruker: string;
    Passord: string;
    Tegnsett: string;
    { Fil med spørringer for denne databasen i boken; tom gir sql/<navn>.sql. }
    SqlFil: string;
  end;

  TNodeArt = (naServere, naVert, naDatabase, naGruppe, naObjekt, naMetadata, naDetalj);

  { Hva en node under System gjør. }
  THandling = (hnIngen, hnSystem, hnStatistikk, hnValidering, hnValg, hnBrukere, hnBruker,
    hnSikkerhet, hnBackup, hnRestore, hnRestoreNy, hnAvhengighet,
    hnOvervaking, hnTilkoblingMon, hnTransaksjonMon, hnSporringMon);
  TForslag = (fsNyTabell, fsNyttView, fsNyProsedyre, fsNyFunksjon, fsNyGenerator, fsNyttUnntak,
    fsNyTrigger, fsNyttDomene, fsSelect, fsInsert, fsLeggTilFelt, fsNyIndeks, fsNyFremmed,
    fsNySjekk, fsPrimar, fsTabellTrigger, fsSlettTabell, fsFeltType, fsFeltNavn, fsFeltNull,
    fsFeltStandard, fsFeltPosisjon, fsFeltSlett, fsIndeksAktiv, fsIndeksStatistikk, fsIndeksSlett,
    fsTriggerAktiv, fsEndre, fsSlett, fsGeneratorVerdi, fsKjorProsedyre, fsDomeneType,
    fsUnntakMelding);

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

  { THovedForm }

  { Én setning i et skript, med posisjonen i SQL-vinduet (logisk, i bytes). }
  TSetning = record
    Tekst: string;      { uten terminator }
    Start: TPoint;      { første tegn i setningen }
    Slutt: TPoint;      { rett etter terminatoren }
    SetTerm: Boolean;   { SET TERM, håndtert av oppdelingen }
  end;
  TSetninger = array of TSetning;
  { Teller per tabell: med indeks, uten indeks, inn, endret, slettet,
    og til slutt reads, writes, fetches, minne og tid for hele tilkoblingen. }
  TTabellTall = array[0..5] of TStringList;
  { Eksport: regneark via utklippstavlen, CSV norsk (; og ,), CSV standard, SQL. }
  TEksportArt = (eaTekst, eaCsvNorsk, eaCsv, eaSql);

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
    SideSQL, SideMeta, SidePlan, SideLogg: TTabSheet;
    SideSammenlign: TTabSheet;
    SammenlignVis: TSammenligningVisning;
    SideDiagram: TTabSheet;
    DiagramVis: TDiagramVisning;
    LogoBilde: TImage;
    SideProfil: TTabSheet;
    ProfilVis: TProfilVisning;
    DiagramFor: TTilkobling;
    LoggTekst, PlanTekst: TSynEdit;
    TabellNavnListe: TStringList;
    RutenettMeny: TPopupMenu;
    { Autofullføring: alle forslag for stedet, og navn fra databasen. }
    Fullforing: TSynCompletion;
    ForslagAlle, ForslagObjekter, ForslagFelter: TStringList;
    ForslagLastet, ForslagSmaa: Boolean;
    ValgtKolonne, SisteEksport: string;
    { Skript kjører, og Esc er trykket for å avbryte det. }
    Kjorer, AvbrytSkript: Boolean;
    KnappEksempler: TSpeedButton;
    KnappHjelp: TSpeedButton;
    EksempelMeny, SqlMeny: TPopupMenu;
    SisteEksempel: string;
    VenterPaK: Boolean;
    DelerSql: TSplitter;
    SqlTekst: TSynEdit;
    Linjal, MetaLinjal: TPaintBox;
    StiFelt: TEdit;
    SqlFilFelt: TEdit;
    { Redigering i rutenettet. }
    Oppdatering: TIBUpdateSQL;
    RedigerTabell, RedigerHvor: string;
    RedigerKolonner, RedigerNokler, EndredeCeller, NyeRader, ForPost: TStringList;
    GridEndringer, NokkelEndringer: TStringList;
    PostArt, SlettetNr: Integer;
    BrukerDbKey: Boolean;
    DbEksempler: TObjectList;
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
    procedure VelgSqlFilClick(Sender: TObject);
    function DbEksempelFil(T: TTilkobling): string;
    procedure LesEksempelListe(const Filnavn: string; Liste: TObjectList);
    procedure SkrivEksempelListe(const Filnavn, Overskrift: string; Liste: TObjectList);
    procedure LesDbEksempler;
    procedure LagreEksempel(Liste: TObjectList; ForDb: Boolean);
    procedure LagreDbSqlClick(Sender: TObject);
    procedure DbFilClick(Sender: TObject);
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
    procedure HjelpClick(Sender: TObject);
    function HjelpEmne: string;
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
    procedure KjorEn(const Sql: string; Start: TPoint);
    procedure KjorSkript(const Liste: TSetninger);
    procedure KjorSetningVedMarkor;
    procedure KjorSetningClick(Sender: TObject);
    function SetningVedMarkor(out Liste: TSetninger; out Nr: Integer; out Psql: Boolean): Boolean;
    function HeleTeksten(out Fra, Til: TPoint): Boolean;
    function SporOmFeil(Nr, Antall: Integer; const Melding: string): TModalResult;
    procedure Logg(const Tekst: string);
    procedure TaTabellTall(var Tall: TTabellTall);
    function TabellNavn(Id: Integer): string;
    function TabellRapport(const Foer, Etter: TTabellTall; const Sql: string; out FullScan: string): string;
    procedure VisPlan(const Sql, Plan: string; Kjort: Boolean; const Stats: TPerfCounters;
      HarStats: Boolean; Rader: Integer; const Tabeller: string);
    function HentPlan(S: TIBSQL): string;
    procedure VisPlanUtenAKjore;
    procedure VisPlanClick(Sender: TObject);
    function LagEksport(Art: TEksportArt; BareDenne: Boolean; const Tabell: string;
      out Antall: Integer): string;
    function ValgtFelt: TField;
    procedure RutenettMus(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure RutenettMenyVises(Sender: TObject);
    procedure KopierCelleClick(Sender: TObject);
    procedure KopierRadClick(Sender: TObject);
    procedure KopierAltClick(Sender: TObject);
    function GjettTabell: string;
    function SporTabell(out Tabell: string): Boolean;
    procedure LagreEksport(Sql: Boolean);
    procedure LagreCsvClick(Sender: TObject);
    procedure LagreInsertClick(Sender: TObject);
    procedure KopierSqlClick(Sender: TObject);
    procedure LagRutenettMeny;
    procedure LastForslagsdata;
    function FelterFor(const Tabell: string): TStringList;
    procedure FinnTabellerISetning(Alias, Tabeller: TStringList);
    procedure FyllForslag(Sender: TObject);
    procedure FiltrerForslag(var Valgt: string);
    procedure ForslagSok(var APosition: Integer);
    procedure ForslagValgt(var Value: string; SourceValue: string;
      var SourceStart, SourceEnd: TPoint; KeyChar: TUTF8Char; Shift: TShiftState);
    function ForslagTegn(const AKey: string; ACanvas: TCanvas; X, Y: Integer;
      Selected: Boolean; Index: Integer): Boolean;
    procedure ForslagEtterPunktum(Data: PtrInt);
    procedure SqlKommando(Sender: TObject; var Command: TSynEditorCommand;
      var AChar: TUTF8Char; Data: Pointer);
    procedure SqlKommandoHandler(Sender: TObject; AfterProcessing: Boolean;
      var Handled: Boolean; var Command: TSynEditorCommand; var AChar: TUTF8Char;
      Data: Pointer; HandlerData: Pointer);
    procedure GlemForslag;
    procedure LagFullforing;
    procedure LeggAvhengighet(Forelder: TTreeNode; const Navn: string; Typ: Integer;
      const Felter, Beregnet, Sjekk, SjekkTabell: string; Legacy, ErView: Boolean);
    procedure LeggAvhengigheter(Node: TTreeNode; Info: TNodeInfo);
    procedure GaTil(Node: TTreeNode);
    function BrukesAvKommentar(const Navn, Typer, Felt: string): string;
    function ListeFraSql(const Sql: string): TStringList;
    function EnVerdi(const Sql: string): string;
    function KildeSomEndring(Ext: TExtractObjectTypes; const Navn: string): string;
    function ObjektNode(Node: TTreeNode): TNodeInfo;
    function ErFeltNode(Node: TTreeNode): Boolean;
    function ErIndeksNode(Node: TTreeNode): Boolean;
    function LagForslag(Art: TForslag; Node: TTreeNode): string;
    procedure SettInnForslag(const Tekst: string);
    procedure SqlForslagClick(Sender: TObject);
    procedure LeggForslagMeny(Node: TTreeNode);
    function DbKeySql(const Sql: string; out Tabell: string): string;
    function NyOvTransaksjon: TIBTransaction;
    function OvSporring(Tr: TIBTransaction; const Sql: string): TIBSQL;
    procedure LastOvervaking(Node: TTreeNode);
    procedure OppdaterOvervaking(Node: TTreeNode);
    procedure KobleFraMonClick(Sender: TObject);
    procedure AvbrytSporringClick(Sender: TObject);
    procedure OppdaterOvervakingClick(Sender: TObject);
    procedure TreLukket(Sender: TObject; Node: TTreeNode);
    procedure IkkeRedigerbar;
    procedure SlippSporringer;
    procedure LagDiagram;
    procedure DiagramClick(Sender: TObject);
    function DiagramFil(T: TTilkobling): string;
    procedure DiagramEndret(Sender: TObject);
    function SammenlignKoble(Indeks: Integer; MaalDb: TIBDatabase): Boolean;
    procedure SammenlignClick(Sender: TObject);
    procedure SammenlignSkript(const Tekst, NavnB: string; Antall: Integer);
    procedure KjorMedProfiler;
    procedure ProfilerClick(Sender: TObject);
    procedure LogoDblClick(Sender: TObject);
    procedure LogoMenyApnes(Sender: TObject);
    procedure SprakClick(Sender: TObject);
    function GodtaProfilTabeller: Boolean;
    procedure FyllSammenlign;
    procedure DiagramLesInn(Sender: TObject);
    procedure DiagramFkSql(const Fra, FraFelt, Til, TilFelt: string);
    procedure VisIDiagramClick(Sender: TObject);
    procedure GjorRedigerbar(const Tabell: string);
    procedure FeltEndret(Sender: TField);
    procedure QForPost(DataSet: TDataSet);
    procedure QEtterPost(DataSet: TDataSet);
    procedure QEtterAvbryt(DataSet: TDataSet);
    procedure QForSletting(DataSet: TDataSet);
    procedure QEtterSletting(DataSet: TDataSet);
    procedure QForLukking(DataSet: TDataSet);
    procedure TellEndring(const Tabell: string; Art: Integer);
    function EndringsLinje: string;
    function Henvisninger(const Tabell: string; Slettet, NokkelEndret: Boolean): string;
    function SporForCommit: Boolean;
    procedure GlemEndringer;
    procedure RutenettTegnCelle(Sender: TObject; const Rect: TRect; DataCol: Integer;
      Column: TColumn; State: TGridDrawState);
    procedure NyRadClick(Sender: TObject);
    procedure SlettRadClick(Sender: TObject);
    function LagrePagaende: Boolean;
    procedure GaTilClick(Sender: TObject);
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

resourcestring
  { -- meldinger og dialoger -- }
  sQObjekt = 'objekt';
  { SQL-forslag }
  sQTypeTekst = 'tekst';
  sQTypeDesimal = 'desimaltall';
  sQTypeHeltall = 'heltall';
  sQTypeFlyttall = 'flyttall';
  sQTypeDato = 'dato';
  sQTypeTid = 'tid';
  sQTypeTidsstempel = 'tidsstempel';
  sQTypeBoolsk = 'boolsk';
  sQTypeBlob = 'blob';
  sQTypeUkjent = 'ukjent type';
  sQAvhBeregnetFelt = 'beregnet felt';
  sQAvhIndeks = 'indeks';
  sQEndret = '%s endret';
  sQNy = '%s ny';
  sQNye = '%s nye';
  sQSlettet = '%s slettet';
  sQIkkeLagret = '  ·  ikke lagret før Commit';
  sQEndretData = 'Du har endret data i rutenettet:';
  sQNokkelfelt = 'Nøkkelfelt er endret:';
  sQPavirker = 'Det påvirker også andre tabeller:';
  sQCommitOgsaSql = 'Commit lagrer også det du har endret med SQL i samme transaksjon.';
  sQOnUpdateCascade = 'on update cascade – radene der får den nye verdien';
  sQOnDeleteCascade = 'on delete cascade – radene der som hørte til, er også slettet';
  sQSjekkPa = 'sjekk på %s';
  sQKunneIkkeLeseAvh = '(kunne ikke lese avhengigheter: %s)';
  sQBrukesAv = '%s brukes av';
  sQTimerMin = '%d t %d min';
  sQDogner = '%d d %d t';
  sQIsolasjon = 'isolasjon %d';
  sQIngenMetadata = '(ingen metadata)';
  sQSisteVerdi = 'Siste verdi: %s';
  sQBinarForStor = 'binærdata på %s byte, for stor';
  sQBinar = '(binær, %s byte)';
  sQRaderFra = '%s rader fra Fbverktoy %s';
  sQFkFraDiagram = 'Fremmednøkkel fra diagrammet: %s -> %s';
  sQFkSteg1 = '1. Rader som peker på noe som ikke finnes. Er det noen, feiler alter table under.';
  sQFkSteg2 = '2. Fremmednøkkelen. Vurder on delete / on update (cascade, set null) før du kjører.';
  sQCreateDatabase = 'CREATE DATABASE: lag databasen med Ny database i treet';
  sQDropDatabase = 'DROP DATABASE kjøres ikke fra skript';
  sQSetTransaction = 'SET TRANSACTION: Fbverktoy bruker sin egen transaksjon';
  sQIsqlKommando = 'isql-kommando';
  sQIkkeLagretIVeien = 'Endringer i data tidligere i skriptet er ikke lagret ennå og står i veien. Sett inn COMMIT; før denne setningen.';
  sQSide = 'Side %d';
  sQGenereltEksempel = 'generelt eksempel';
  sQResultat = 'resultat';
  sQNokkelord = 'nøkkelord';
  sQEksGenerator = 'Siste generatorverdi';
  sQEksFelter = 'Felter i en tabell';
  sQEksIndekser = 'Indekser på en tabell';
  sQEksTriggere = 'Triggere på en tabell';
  sQTriggerValg = '-- før/etter: before | after;  hendelse: insert | update | delete | insert or update';
  sQMedStandardverdi = '-- Med standardverdi og påkrevd: add NYTT_FELT integer default 0 not null';
  sQHarPrimaernokkel = '-- %s har allerede primærnøkkel: %s';
  sQFelteneNotNull = '-- Feltene må være not null og unike.';
  sQNekterType = '-- Firebird nekter ofte å endre typen når feltet brukes i prosedyrer, triggere eller views.';
  sQObjekteneNyttNavn = '-- Objektene over må endres til det nye navnet.';
  sQSjekkForst = '-- Sjekk først at ingen rader mangler verdi:';
  sQNa = '-- Nå: %s';
  sQFjerneStandard = '-- Fjerne: alter table %s alter column %s drop default;';
  sQErNaNr = '-- %s er nå nr. %s av %s';
  sQNekterSlette = '-- Firebird nekter å slette feltet så lenge objektene over bruker det.';
  sQAktivering = '-- Aktivering bygger indeksen på nytt.';
  sQIkkeInaktive = '-- Indekser for primær-, unik- og fremmednøkler kan ikke gjøres inaktive.';
  sQSelektivitet = '-- Nå: %s (1 / antall ulike verdier; lavere er mer selektiv)';
  sQHuskAktiv = '-- Husk å gjøre den aktiv igjen: alter trigger %s active;';
  sQFantIkkeDefinisjon = '-- Fant ikke definisjonen av %s';
  sQHoyeste = '-- Høyeste %s i %s: %s';
  sQNesteVerdi = '-- Tallet er den neste verdien som deles ut (Firebird %s).';
  sQNesteVerdiPluss = '-- Neste verdi blir tallet + 1 (Firebird %s).';
  sQGir = '-- Gir: %s';
  sQOgsaDomene = '-- Også: alter domain … set default …  /  drop default  /  add check (…)  /  drop constraint';
  sQNyttUnntak = 'create exception ¤NYTT_UNNTAK¤ %s;';
  sQMeldingenSomVises = 'Meldingen som vises';
  sQDomener = 'Domener';
  sQFelterMedDomenet = 'Felter med domenet';
  sQFelter = 'Felter';
  sTBeregnetFeltComputedBy2 = 'Beregnet felt (computed by)';
  sTCOMPUTEDBY = 'COMPUTED BY %s';
  sTFremmednokkelTil3 = 'fremmednøkkel til %s';
  sTDomene3 = 'Domene %s: %s';
  sTIndeksPaUttrykk = 'Indeks på uttrykk';
  sTFeltIIndeksen = 'felt i indeksen';
  sTDobbeltklikkForAGaTilI = '%s. Dobbeltklikk for å gå til %s i treet';
  sTEldsteAktiveTransaksjonErApnetAv = 'Eldste aktive transaksjon (%s) er åpnet av %s for %s siden.';
  sTOvervakingTilkoblinger = 'Overvåking %s' + LineEnding + LineEnding + '%s' + LineEnding + '%s tilkoblinger';
  sTPlussInterneGarbageCollectorOgLign = '%s, pluss %s interne (garbage collector og lignende)';
  sTBrukereSomIkkeErSYSDBAEller = '%s.' + LineEnding + LineEnding + 'Brukere som ikke er SYSDBA eller eier av databasen, ser bare sine egne tilkoblinger.' + LineEnding + 'Dette er et øyeblikksbilde. Dobbeltklikk, høyreklikk → Oppdater, eller lukk og åpne' + LineEnding + 'Overvåking for et nytt.';
  sTAktiv = 'aktiv';
  sTVenter = 'venter';
  sTJa = 'ja';
  sTNei = 'nei';
  sTPa = 'på';
  sTAv = 'av';
  sTServere = 'Servere';
  { Navnet på denne maskinen i treet og i Vert-feltet }
  sTLokalVert = 'Lokal';
  sTDomener = 'Domener';
  sTTabeller = 'Tabeller';
  sTViews = 'Views';
  sTProsedyrer = 'Prosedyrer';
  sTFunksjoner = 'Funksjoner';
  sTEksterneFunksjoner = 'Eksterne funksjoner';
  sTPakker = 'Pakker';
  sTGeneratorer = 'Generatorer';
  sTUnntak = 'Unntak';
  sTRoller = 'Roller';
  sTIngen = '(ingen)';
  sTDatatype = 'Datatype';
  sTTegnsettCharacterSet = 'Tegnsett (character set)';
  sTSorteringCollate = 'Sortering (collate)';
  sTKanIkkeVaereTom = 'Kan ikke være tom';
  sTFelter = 'Felter';
  sTFelteneI = 'Feltene i %s';
  sTUnikNokkel = 'Unik nøkkel';
  sTFremmednokkel = 'Fremmednøkkel';
  sTPekerTil = 'Peker til %s';
  sTHvaSomSkjerNarNokkelenEndres = 'Hva som skjer når nøkkelen endres';
  sTHvaSomSkjerNarRadenDet = 'Hva som skjer når raden det pekes til, slettes';
  sTCheck = 'Check';
  sTPrimaernokkel = '%s, primærnøkkel';
  sTUnik = '%s, unik';
  sTFremmednokkelTil = '%s, fremmednøkkel til %s';
  sTDomene = 'Domene';
  sTStandardverdiForFeltet = 'Standardverdi for feltet';
  sTTellerSomGirVerdienAutomatisk = 'Teller som gir verdien automatisk';
  sTFremmednokkelTil2 = 'Fremmednøkkel til %s';
  sTPosisjon = '%s, posisjon %s';
  sTInaktiv = '%s (inaktiv)';
  sTInaktiv2 = '%s, inaktiv';
  sTIndeks = 'Indeks';
  sTSynkende = '%s, synkende';
  sTAvhengigheter = 'Avhengigheter';
  sTHvemSomBrukerOgHvaDen = 'Hvem som bruker %s, og hva den bruker';
  sTFeil = '(feil: %s)';
  sTKlikkForASlaAvEller = '%s: %s. Klikk for å slå av eller på.';
  sTSystem = 'System';
  sTStatistikkValideringBackupBrukereO = 'Statistikk, validering, backup, brukere og overvåking';
  sTStatistikk = 'Statistikk';
  sTDobbeltklikkForAKjoreGstatMed = 'Dobbeltklikk for å kjøre gstat med valgene som er på';
  sTDatasider = 'Datasider';
  sTFyllingsgradOgAntallSiderForHver = 'fyllingsgrad og antall sider for hver tabell';
  sTIndekssider = 'Indekssider';
  sTDybdeNoklerOgFordelingForHver = 'dybde, nøkler og fordeling for hver indeks';
  sTPostversjoner = 'Postversjoner';
  sTGamleVersjonerAvPosteneSoppelSom = 'gamle versjoner av postene (søppel som sweep rydder)';
  sTSystemtabeller = 'Systemtabeller';
  sTTaMedFirebirdsEgneTabeller = 'ta med Firebirds egne tabeller';
  sTBareHeader = 'Bare header';
  sTBareHodesidenTransaksjonerSidestor = 'bare hodesiden: transaksjoner, sidestørrelse, ODS';
  sTValidering = 'Validering';
  sTDobbeltklikkForAKjoreGfixMed = 'Dobbeltklikk for å kjøre gfix med valgene som er på';
  sTValider = 'Valider';
  sTSjekkSideneOgStrukturenIDatabasen = 'sjekk sidene og strukturen i databasen';
  sTFullt = 'Fullt';
  sTSjekkOgsaPosteneOgBlobeneSammen = 'sjekk også postene og blobene (sammen med Valider eller Reparer)';
  sTBareLesIkkeRett = 'Bare les, ikke rett';
  sTValiderUtenARetteNoe = 'valider uten å rette noe';
  sTIgnorerSjekksum = 'Ignorer sjekksum';
  sTSeBortFraSjekksumfeilPaSidene = 'se bort fra sjekksumfeil på sidene';
  sTReparer = 'Reparer';
  sTMerkerOdelagtePosterSaEnSikkerhets = 'merker ødelagte poster så en sikkerhetskopi går gjennom. Endrer databasen';
  sTSweep = 'Sweep';
  sTRyddBortGamlePostversjoner = 'rydd bort gamle postversjoner';
  sTLimboTransaksjoner = 'Limbo-transaksjoner';
  sTVisToFaseTransaksjonerSomHenger = 'vis to-fase-transaksjoner som henger';
  sTFjernSkygger = 'Fjern skygger';
  sTFjernReferanserTilSkyggefilerSomMa = 'fjern referanser til skyggefiler som mangler';
  sTBackupOgRestore = 'Backup og restore';
  sTSikkerhetskopiMedGbakDobbeltklikkP = 'Sikkerhetskopi med gbak. Dobbeltklikk på det du vil gjøre';
  sTBackup = 'Backup …';
  sTTaEnSikkerhetskopiFbkAvDatabasen = 'Ta en sikkerhetskopi (.fbk) av databasen. Kopien lagres på denne maskinen';
  sTRestoreOverDenneDatabasen = 'Restore over denne databasen …';
  sTErstattInnholdetIDatabasenMedEn = 'Erstatt innholdet i databasen med en sikkerhetskopi. Navn og sti beholdes';
  sTRestoreSomNyDatabase = 'Restore som ny database …';
  sTGjenopprettEnSikkerhetskopiTilEnNy = 'Gjenopprett en sikkerhetskopi til en ny databasefil på samme server';
  sTBrukere = 'Brukere';
  sTBrukernePaServerenHoyreklikkForNy = 'Brukerne på serveren. Høyreklikk for ny bruker';
  sTHvemSomErKobletTilApne = 'Hvem som er koblet til, åpne transaksjoner og spørringer som kjører. Høyreklikk for Oppdater';
  sTBruker = 'Bruker, %s';
  sTAdministrator = '%s, administrator';
  sTBrukerFornavnMellomnavnEtternavnPl = 'Bruker:        %s' + LineEnding + 'Fornavn:       %s' + LineEnding + 'Mellomnavn:    %s' + LineEnding + 'Etternavn:     %s' + LineEnding + 'Plugin:        %s' + LineEnding + 'Administrator: %s' + LineEnding + 'Aktiv:         %s';
  sTView = 'view';
  sTTabell = 'tabell';
  sTSjekkPa = 'sjekk %s på %s';
  sTSjekkCheckPaTabellen = 'sjekk (check) på tabellen %s';
  sTTrigger = 'trigger';
  sTBeregnetFelt = 'beregnet felt %s';
  sTBeregnetFeltComputedBy = 'beregnet felt (computed by)';
  sTDomene2 = 'domene';
  sTProsedyre = 'prosedyre';
  sTIndeks2 = 'indeks %s';
  sTIndeksMedUttrykk = 'indeks med uttrykk';
  sTUnntak2 = 'unntak';
  sTGenerator = 'generator';
  sTEksternFunksjonUDF = 'ekstern funksjon (UDF)';
  sTFunksjon = 'funksjon';
  sTPakke = 'pakke';
  sTFelter2 = '%s, felter: %s';
  sTBrukesAv = 'Brukes av';
  sTObjekterSomBrukerFelteneDeBruker = 'Objekter som bruker %s. Feltene de bruker står i parentes';
  sTObjekterSomBrukerFelteneStarI = 'Objekter som %s bruker. Feltene står i parentes';
  sTIngenAvhengigheter = '(ingen avhengigheter)';
  sTIngenAndreObjekterBrukerDetteOg = 'Ingen andre objekter bruker dette, og det bruker ingen';
  sTDatabaseNesteTransaksjonEldsteAkti = 'Database:                 %s' + LineEnding + 'Neste transaksjon:        %s' + LineEnding + 'Eldste aktive (OAT):      %s   (%s bak)' + LineEnding + 'Eldste snapshot (OST):    %s' + LineEnding + 'Eldste interessante (OIT):%s' + LineEnding + 'Sweep-intervall:          %s' + LineEnding + 'Sidestørrelse:            %s' + LineEnding + 'Sider:                    %s' + LineEnding + 'Sidebuffere:              %s' + LineEnding + 'ODS:                      %s.%s' + LineEnding + 'Forced writes:            %s' + LineEnding + 'Skrivebeskyttet:          %s' + LineEnding + 'Opprettet:                %s' + LineEnding;
  sTFra = '%s fra %s';
  sTAvstandenMellomNesteOgEldsteAktive = '%s' + LineEnding + 'Avstanden mellom neste og eldste aktive transaksjon er stor. Gamle postversjoner kan ikke ryddes bort så lenge den eldste er åpen, og databasen kan bli tregere.' + LineEnding;
  sTTransaksjonerNesteEldsteAktiveBak = 'Transaksjoner: neste %s, eldste aktive %s (%s bak)';
  sTTransaksjonstellerneStorAvstandBet = 'Transaksjonstellerne. Stor avstand betyr at en gammel transaksjon er åpen';
  sTTilkoblinger = 'Tilkoblinger';
  sTHvemSomErKobletTilDatabasen = 'Hvem som er koblet til databasen nå';
  sTLokal = 'lokal';
  sTDeg = '%s  (deg)';
  sTTilkobling = 'Tilkobling:      ';
  sTBruker2 = 'Bruker:          ';
  sTRolle = 'Rolle:           ';
  sTAdresse = 'Adresse:         ';
  sTMaskin = 'Maskin:          ';
  sTOSBruker = 'OS-bruker:       ';
  sTProgram = 'Program:         ';
  sTProsessID = 'Prosess-ID:      ';
  sTProtokoll = 'Protokoll:       ';
  sTKlient = 'Klient:          ';
  sTTilkoblingLokalFilInnebygdFirebird = '%sTilkobling:      lokal fil (innebygd Firebird), ikke via serveren' + LineEnding;
  sTKobletTilSidenTilstand = '%sKoblet til:      %s  (%s siden)' + LineEnding + 'Tilstand:        %s' + LineEnding + '%s%s%s';
  sTSiderLest = 'Sider lest:      ';
  sTSiderSkrevet = 'Sider skrevet:   ';
  sTFetches = 'Fetches:         ';
  sTDetteErFbverktoySinEgenTilkobling = '%s' + LineEnding + 'Dette er Fbverktoy sin egen tilkobling.' + LineEnding;
  sTDinEgenTilkobling = 'Din egen tilkobling';
  sTHoyreklikkForAKobleDenFra = 'Høyreklikk for å koble den fra';
  sTTilkoblinger2 = 'Tilkoblinger (%s)';
  sTInterne = '%s  + %s interne';
  sTTransaksjonApenI = 'Transaksjon %s  ·  åpen i %s  ·  %s';
  sTBareLesing = '%s, bare lesing';
  sTEldsteAktive = '%s  ·  eldste aktive';
  sTApenTransaksjon = 'Åpen transaksjon';
  sTTransaksjonStartetSidenIsolasjonBa = 'Transaksjon:  %s' + LineEnding + 'Startet:      %s  (%s siden)' + LineEnding + 'Isolasjon:    %s' + LineEnding + 'Bare lesing:  %s' + LineEnding + 'Tilstand:     %s' + LineEnding;
  sTApenVenterPaProgrammet = 'Åpen, venter på programmet, ';
  sTKjorer = 'Kjører, ';
  sTSporringenErApenMenProgrammetHar = 'Spørringen er åpen, men programmet har ikke hentet alle radene. Høyreklikk for å avbryte';
  sTSporringenKjorerNaHoyreklikkForA = 'Spørringen kjører nå. Høyreklikk for å avbryte';
  sTPrimaernokkelPrimaryKey = 'Primærnøkkel (primary key)';
  sTUnikeNokler = 'Unike nøkler';
  sTUnikeNoklerUnique = 'Unike nøkler (unique)';
  sTFremmednokler = 'Fremmednøkler';
  sTFremmednoklerForeignKey = 'Fremmednøkler (foreign key)';
  sTChecks = 'Checks';
  sTCheckBetingelser = 'Check-betingelser';
  sTTriggere = 'Triggere';
  sTTriggerePa = 'Triggere på %s';
  sTIndekser = 'Indekser';
  sTIndekserPa = 'Indekser på %s';
  { Plan-fanen. Feltnavnene er like brede, så tallene står under hverandre. }
  sPlanKjort = 'Kjørt %s:  %s';
  sPlanBarePlan = 'Bare plan, ikke kjørt (%s):  %s';
  sPlanTid = '  Tid       %12s';
  sPlanRader = '  Rader     %12s';
  sPlanFetches = '  Fetches   %12s    sider lest fra hurtigminnet';
  sPlanReads = '  Reads     %12s    sider lest fra disken';
  sPlanWrites = '  Writes    %12s    sider skrevet';
  sPlanMinne = '  Minne     %12s    endring i minnebruk på serveren';
  sPlanRaderPerTabell = 'Rader per tabell:';
  sPlanIngen = 'Ingen plan: Firebird gir plan bare for select, update og delete.';
  sPlanHeleTabellen = '   ◄ hele tabellen leses';
  sPlanLeserHele = '   ◄ leser hele tabellen';
  sPlanTabell = 'Tabell';
  sPlanMedIndeks = 'Med indeks';
  sPlanUtenIndeks = 'Uten indeks';
  sPlanInn = 'Inn';
  sPlanEndret = 'Endret';
  sPlanSlettet = 'Slettet';
  { Loggen og statuslinjen }
  sLoggLinje = '%4d  linje %-5d ';
  sPosSetning = 'Setning %d av %d:  ';
  sPosForSql = 'Før SQL  (rad %d)';
  sPosLinje = 'Linje %d, kolonne %d';
  sPosRad = '  (rad %d)';
  sFLagretCommit = 'lagret (commit)';
  sFLagretCommitRetain = 'lagret (commit retain)';
  sFRulletTilbake = 'rullet tilbake';
  sFOKLagret = 'OK (lagret)';
  sFVisesIRutenettet = '%s, vises i rutenettet';
  sFOK2 = 'OK, %s';
  sFOKFeilHoppetOverS = '%d OK, %d feil, %d hoppet over, %.1f s';
  sFKanRedigeres = '%s  ·  kan redigeres';
  sFUtfort = 'Utført. %s';
  sFFetchesReads = '%s  ·  %s  ·  %s fetches  ·  %s reads';
  sFLeserHeleSePlan = '%s  ·  leser hele %s (se Plan)';
  sFDuErKobletTilSaF9 = 'Du er koblet til %s, så F9 kjører det der.';
  sFKobleTilForDuKjorerDet = 'Koble til %s før du kjører det (F9 kjører det merkede).';
  sFPlassertAutomatiskFlytterDuBokserH = 'Plassert automatisk; flytter du bokser, huskes det. ';
  sFLagretPlasseringEnNy = 'Lagret plassering, %d ny tabell lagt nederst. ';
  sFLagretPlasseringNye = 'Lagret plassering, %d nye tabeller lagt nederst. ';
  sFLagretPlassering = 'Lagret plassering. ';
  sF1Rad = '1 rad';
  sFRader = '%s rader';
  sFStatistikkFor = 'Statistikk for %s';
  sFValideringAv = 'Validering av %s';
  sFMerkValideringGirSikrestSvarNar = 'Merk: Validering gir sikrest svar når ingen andre er koblet til databasen.';
  sFGfixSkriverIngentingNarDenIkke = '%s' + LineEnding + 'gfix skriver ingenting når den ikke finner feil.';
  sFNavn = 'Navn';
  sFSti = 'Sti';
  sFTegnsett = 'Tegnsett';
  sFSQLFil = 'SQL-fil';
  sFMaskin = 'Maskin';
  sFLokalBetyrAtFilenApnesDirekte = 'Lokal betyr at filen åpnes direkte på denne maskinen';
  sFSikkerhetskopi = 'Sikkerhetskopi';
  sFKopifilenPaDenneMaskinen = 'Kopifilen på denne maskinen';
  sFFinnSikkerhetskopien = 'Finn sikkerhetskopien';
  sFMappe = 'Mappe';
  sFMappenSlikServerenSerDen = 'Mappen slik serveren ser den';
  sFVelgMappePaDenneMaskinen = 'Velg mappe på denne maskinen';
  sFDatabasenavn = 'Databasenavn';
  sFTilkoblingenFarSammeNavn = 'Tilkoblingen får samme navn';
  sFBruker = 'Bruker';
  sFPassord = 'Passord';
  sFIngenLagretEnna = '(ingen lagret ennå)';
  sFGenerelle = '— Generelle —';
  sFLagreSQLSomGenereltEksempel = 'Lagre SQL som generelt eksempel …';
  sFLagreSQLFor = 'Lagre SQL for %s …';
  sFSlettEksempel = 'Slett eksempel';
  sFFilFor = 'Fil for %s …';
  sFBareDenForsteMegabytenVisesBruk = '… bare den første megabyten vises. Bruk «Lagre som …» for resten.';
  sFBinaerdata = 'Binærdata';
  sFPunkter = '%s, %s × %s punkter';
  sFMedDelphiBildehode = '%s (med Delphi-bildehode)';
  sFSomIkkeKanLeses = '%s som ikke kan leses (%s)';
  sFRTFTekst = 'RTF-tekst';
  sFBilde = 'Bilde';
  sFTekst = 'Tekst';
  sFHex = 'Hex';
  sFLagreSom = 'Lagre som …';
  sFApneIProgram = 'Åpne i program';
  sFFilenDenSkriverTilBlirUfullstendig = LineEnding + 'Filen den skriver til, blir ufullstendig.';
  sFKjorer = 'Kjører %s …';
  sFAvbryt = 'Avbryt';
  sFKunneIkkeStarte = 'Kunne ikke starte %s: %s';
  sFFeilet = 'Feilet.';
  sFLukk = 'Lukk';
  sFFerdigMenValideringenFantFeilSe = 'Ferdig, men valideringen fant feil. Se meldingene under.';
  sFValideringenFantFeilSeOppsummering = 'Valideringen fant feil. Se oppsummeringen over.';
  sFFerdigUtenFeil = 'Ferdig uten feil.';
  sFFeiletKodeSeMeldingeneUnder = '%s feilet (kode %s). Se meldingene under.';
  sFFeiletMedKode = '%s feilet med kode %s.';
  sFDatabasenErApenIEtAnnet = 'Databasen er åpen i et annet program som har Firebird innebygd, for eksempel Infosystem eller et annet Fbverktoy-vindu. Lukk tilkoblingen der og prøv igjen.';
  sFAvbryte = 'Avbryte %s?%s';
  sFAvbruttFilenGbakSkrevTilEr = 'Avbrutt. Filen gbak skrev til, er ufullstendig og bør slettes.';
  sFAvbrutt = 'Avbrutt.';
  sFInnholdI = 'Innhold i %s';
  sFBrytLinjer = 'Bryt linjer';
  sFTekstenErIkkeGyldigUTF8 = 'Teksten er ikke gyldig UTF-8 og er lest som Windows-1252 (ANSI).';
  sFBinaerdataSomFbverktoyIkkeKanVise = 'Binærdata som Fbverktoy ikke kan vise, derfor hex. Bruk «Åpne i program» for å se det.';
  sFLagreInnholdetI = 'Lagre innholdet i %s';
  sFLagretI = '%s:  lagret i %s';
  sFFantIkkeNoeProgramSomKan = 'Fant ikke noe program som kan åpne %s-filer.' + LineEnding + 'Filen ligger i %s';
  sFFbverktoy = 'Fbverktoy';
  sFIngenTilkobling = 'Ingen tilkobling';
  sFKobleTilEnDatabaseSaTegnes = 'Koble til en database, så tegnes tabellene og relasjonene her.';
  sFDobbeltklikkPaEtFeltForA = 'Dobbeltklikk på et felt for å se hele innholdet. Høyreklikk for å kopiere eller lagre resultatet';
  sFHerKommerTidLesingerOgPlanen = 'Her kommer tid, lesinger og planen for siste spørring. Shift+F9 viser planen uten å kjøre.';
  sFHerKommerLoggenNarDuKjorer = 'Her kommer loggen når du kjører et skript (flere setninger eller SET TERM) med F9.';
  sFKunneIkkeLese = 'Kunne ikke lese %s: %s';
  sFFilForSporringeneTilDenneDatabasen = 'Fil for spørringene til denne databasen';
  sFSQLFilerSqlSqlAlleFiler = 'SQL-filer (*.sql)|*.sql|Alle filer|*';
  sFFilForSporringeneTilNa = 'Fil for spørringene til %s  (nå: %s)';
  sFFinnesBrukeSporringeneIDenFilen = '%s finnes.' + LineEnding + LineEnding + 'Bruke spørringene i den filen for %s?' + LineEnding + 'De som ligger i %s blir liggende der.';
  sFSporringeneForLiggerI = 'Spørringene for %s ligger i %s';
  sFFantIkkeGbakInstallerFirebirdVerkt = 'Fant ikke gbak. Installer Firebird-verktøyene, eller legg gbak i PATH.';
  sFPassordFor = 'Passord for %s';
  sFSikkerhetskopiAv = 'Sikkerhetskopi av %s';
  sFFirebirdSikkerhetskopiFbkFbkAlleFi = 'Firebird-sikkerhetskopi (*.fbk)|*.fbk|Alle filer|*';
  sFEndringerSomIkkeErLagretMed = 'Endringer som ikke er lagret med commit, kommer ikke med i kopien.';
  sFSikkerhetskopiLagret = 'Sikkerhetskopi lagret: %s';
  sFSikkerhetskopienFeilet = 'Sikkerhetskopien feilet';
  sFVelgSikkerhetskopi = 'Velg sikkerhetskopi';
  sFFirebirdSikkerhetskopiFbkGbkFbkFBK = 'Firebird-sikkerhetskopi (*.fbk;*.gbk)|*.fbk;*.FBK;*.gbk;*.GBK|Alle filer|*';
  sFFirebirdKanIkkeViseMappenePa = 'Firebird kan ikke vise mappene på %s.' + LineEnding + LineEnding + 'Skriv mappen slik serveren ser den, for eksempel /var/lib/firebird/data';
  sFMappeForDenGjenopprettedeDatabasen = 'Mappe for den gjenopprettede databasen';
  sFGjenopprettDatabase = 'Gjenopprett database';
  sFGjenopprett = 'Gjenopprett';
  sFMaskinSikkerhetskopiMappeOgDatabas = 'Maskin, sikkerhetskopi, mappe og databasenavn må fylles ut';
  sFFinnerIkke = 'Finner ikke %s';
  sFGjenoppretter = 'Gjenoppretter %s';
  sFGjenopprettingenFeilet = 'Gjenopprettingen feilet';
  sFGjenopprettet = 'Gjenopprettet %s';
  sFErstattMedSikkerhetskopi = 'Erstatt %s med sikkerhetskopi';
  sFErstatte = 'Erstatte %s?';
  sFDatabasenErstattesMedInnholdetIAlt = 'Databasen %s' + LineEnding + '%s' + LineEnding + LineEnding + 'erstattes med innholdet i' + LineEnding + '%s' + LineEnding + LineEnding + 'Alt som er endret etter at kopien ble tatt, går tapt.' + LineEnding + 'gbak sletter databasen før den bygges opp igjen. Stopper gbak underveis, kan databasen være borte, så ta gjerne en sikkerhetskopi først.';
  sFErstatt = 'Erstatt';
  sFErstatter = 'Erstatter %s';
  sFErErstattetMed = '%s er erstattet med %s';
  sFErstatningenFeiletSeMeldingeneFraG = 'Erstatningen feilet. Se meldingene fra gbak: %s kan være uendret eller ufullstendig.';
  sFDatabasenLiggerPaFirebirdKanIkke = 'Databasen ligger på %s.' + LineEnding + LineEnding + 'Firebird kan ikke vise filene på en annen server, så stien må skrives eller limes inn slik serveren ser den, for eksempel' + LineEnding + '%s:/var/lib/firebird/data/navn.fdb';
  sFVelgDatabasefil = 'Velg databasefil';
  sFFirebirdDatabaserFdbGdbFdbFDB = 'Firebird-databaser (*.fdb;*.gdb)|*.fdb;*.FDB;*.gdb;*.GDB|Alle filer|*';
  sFFinnEnDatabasefilPaDenneMaskinen = 'Finn en databasefil på denne maskinen';
  sFTomSqlNavnSqlVedSiden = 'tom: sql/navn.sql ved siden av programmet';
  sFFilenMedSporringerForDenneDatabase = 'Filen med spørringer for denne databasen i boken (bok-ikonet).' + LineEnding + 'Kan for eksempel ligge i prosjektmappen, så den følger prosjektet i git.';
  sFVelgEllerLagFilen = 'Velg eller lag filen';
  sFOK = 'OK';
  sFNavnStiOgBrukerMaVaere = 'Navn, sti og bruker må være fylt ut';
  sFNyDatabase = 'Ny database';
  sFEndre = 'Endre %s';
  sFFjerneFraListenSelveDatabasenBlir = 'Fjerne %s fra listen?' + LineEnding + 'Selve databasen blir ikke rørt.';
  sFSQLVinduetErTomt = 'SQL-vinduet er tomt';
  sFLagreSQL = 'Lagre SQL – %s';
  sFNavnSammeNavnErstatterDetGamle = 'Navn (samme navn erstatter det gamle)';
  sFLagretI2 = 'Lagret %s i %s';
  sFLagretEksempelet = 'Lagret eksempelet %s';
  sFKunneIkkeLagre = 'Kunne ikke lagre: %s';
  sFSletteEksempelet = 'Slette eksempelet %s?';
  sFEksempeletErSlettet = 'Eksempelet er slettet';
  sFKobletTil = 'Koblet til %s';
  sFTilkoblingenFeilet = 'Tilkoblingen feilet';
  sFErTomtNULL = '%s er tomt (NULL)';
  sFFantIkkeInstallerFirebirdVerktoyen = 'Fant ikke %s. Installer Firebird-verktøyene, eller legg %s i PATH.';
  sFReparerEndrerDatabasenOdelagtePost = 'Reparer endrer databasen: ødelagte poster merkes som borte, så en sikkerhetskopi kan gå gjennom.' + LineEnding + LineEnding + 'Ta en sikkerhetskopi av databasefilen først.' + LineEnding + LineEnding + 'Vil du reparere %s?';
  sFSlaPaMinstEttAvValgene = 'Slå på minst ett av valgene under Validering.';
  sFNyBruker = 'Ny bruker';
  sFEndreBruker = 'Endre bruker %s';
  sFUendret = 'uendret';
  sFAdministratorKanStyreBrukere = 'Administrator (kan styre brukere)';
  sFAktivKanLoggeInn = 'Aktiv (kan logge inn)';
  sFSkrivEtBrukernavn = 'Skriv et brukernavn.';
  sFPassordeneErIkkeLike = 'Passordene er ikke like.';
  sFEnNyBrukerMaHaEt = 'En ny bruker må ha et passord.';
  sFBrukerenErLaget = 'Brukeren %s er laget';
  sFKunneIkkeLageBrukeren = 'Kunne ikke lage brukeren:' + LineEnding + '%s';
  sFDuEndrerPassordetTilBrukerenDu = 'Du endrer passordet til brukeren du er koblet til med.' + LineEnding + 'Husk å endre passordet i tilkoblingen også (høyreklikk på databasen, Endre).' + LineEnding + LineEnding + 'Fortsette?';
  sFBrukerenErEndret = 'Brukeren %s er endret';
  sFKunneIkkeEndreBrukeren = 'Kunne ikke endre brukeren:' + LineEnding + '%s';
  sFSYSDBAKanIkkeSlettes = 'SYSDBA kan ikke slettes.';
  sFDuErKobletTilSomOg = 'Du er koblet til som %s, og kan ikke slette den brukeren nå.';
  sFSletteBrukerenFraServerenBrukerenK = 'Slette brukeren %s fra serveren?' + LineEnding + 'Brukeren kan da ikke logge inn på noen database på denne serveren.';
  sFBrukerenErSlettet = 'Brukeren %s er slettet';
  sFKunneIkkeSletteBrukeren = 'Kunne ikke slette brukeren:' + LineEnding + '%s';
  sFMetadataFor = 'Metadata for %s';
  sFIngenDatabaseErKobletTil = 'Ingen database er koblet til';
  sFPlanenVisesIPlanFanenSetningen = 'Planen vises i Plan-fanen. Setningen er ikke kjørt.';
  sFKopiert = 'Kopiert %s';
  sFKopiertRaden = 'Kopiert raden';
  sFKopiertMedOverskrifterLimInnI = 'Kopiert %s med overskrifter. Lim inn i et regneark.';
  sFHvilkenTabellSkalRadeneSettesInn = 'Hvilken tabell skal radene settes inn i?';
  sFLagreSomINSERTSetninger = 'Lagre som INSERT-setninger';
  sFSQLSqlSqlAlleFiler = 'SQL (*.sql)|*.sql|Alle filer|*';
  sFLagreSomCSV = 'Lagre som CSV';
  sFCSVForNorskRegnearkSemikolonOg = 'CSV for norsk regneark, semikolon og desimalkomma (*.csv)|*.csv|CSV standard, komma og desimalpunktum (*.csv)|*.csv|Alle filer|*';
  sFKopiertSomINSERTSetninger = 'Kopiert %s som INSERT-setninger';
  sFFantIkkeNavnTilForslagene = 'Fant ikke navn til forslagene: %s';
  sFSQLForslagetErLagtNederstI = 'SQL-forslaget er lagt nederst i SQL-vinduet. Ingenting er kjørt.';
  sFKunneIkkeLageForslaget = 'Kunne ikke lage forslaget: %s';
  sFFantIkkeITreet = 'Fant ikke %s i treet';
  sFBrukesAv = 'Brukes av (%d)';
  sFBrukerAntall = 'Bruker (%d)';
  sFDiagramTabellerFremmednoklerHelStr = 'Diagram: %d tabeller, %d fremmednøkler (hel strek), %d gjettede relasjoner (stiplet), %d 1:1 (grønn). %sCtrl+musehjul zoomer, høyreklikk for mer.';
  sFKunneIkkeLageDiagrammet = 'Kunne ikke lage diagrammet: %s';
  sFKunneIkkeLagrePlasseringen = 'Kunne ikke lagre plasseringen: %s';
  sFSkriptetSetningerErLagtNederstI = 'Skriptet (%d setninger) er lagt nederst i SQL-vinduet og merket. Ingenting er kjørt. %s';
  sFVelgDatabasenSkalSammenlignesMedB = 'Velg databasen %s skal sammenlignes med (B), og trykk Sammenlign';
  sFFinnesIkkeIDiagrammet = '%s finnes ikke i diagrammet';
  sFDenneRadenBleLagtTilNa = 'Denne raden ble lagt til nå, og tabellen %s har ingen primærnøkkel i resultatet. Fbverktoy kan derfor ikke finne raden igjen.' + LineEnding + LineEnding + 'Kjør spørringen på nytt før du endrer den.';
  sFDenneRadenBleLagtTilNa2 = 'Denne raden ble lagt til nå, og tabellen har ingen primærnøkkel i resultatet.' + LineEnding + 'Kjør spørringen på nytt før du sletter den.';
  sFSletteDenneRadenIDenEr = 'Slette denne raden i %s?' + LineEnding + LineEnding + 'Den er ikke borte for godt før du trykker Commit.';
  sFLagreEndringene = 'Lagre endringene?';
  sFRadenKunneIkkeLagres = 'Raden kunne ikke lagres:' + LineEnding + '%s';
  sFOvervaking = 'Overvåking  (%s)';
  sFOvervakingTilkoblingerDobbeltklikk = 'Overvåking %s: %s tilkoblinger. Dobbeltklikk eller høyreklikk → Oppdater for et nytt bilde.';
  sFDetteErFbverktoySinEgenTilkobling = 'Dette er Fbverktoy sin egen tilkobling. Bruk Koble fra på databasen i treet.';
  sFKobleFraDenneTilkoblingenArbeidSom = 'Koble fra denne tilkoblingen?' + LineEnding + LineEnding + '%s' + LineEnding + LineEnding + 'Arbeid som ikke er lagret med commit i den, rulles tilbake. Programmet får feil neste gang det bruker databasen.';
  sFTilkoblingErKobletFra = 'Tilkobling %s er koblet fra';
  sFKunneIkkeKobleFra = 'Kunne ikke koble fra: %s';
  sFAvbrytSporringen = 'Avbryt spørringen';
  sFAvbryteDenneSporringenProgrammetSo = 'Avbryte denne spørringen?' + LineEnding + LineEnding + '%s' + LineEnding + LineEnding + 'Programmet som kjørte den, får en feilmelding. Tilkoblingen beholdes.';
  sFNei = 'Nei';
  sFSporringenErAvbruttDenBlirStaende = 'Spørringen er avbrutt. Den blir stående i listen til programmet prøver å hente flere rader.';
  sFSporringenErAvbrutt = 'Spørringen er avbrutt';
  sFKunneIkkeAvbryte = 'Kunne ikke avbryte: %s';
  sFOvervaking2 = 'Overvåking';
  sFUtfortOgLagretEndringerIMetadata = 'Utført og lagret. Endringer i metadata (DDL) lagres med en gang.';
  sFFeilIngentingErEndret = 'Feil. Ingenting er endret: %s';
  sFDuHarEndringerIDataSom = '%s' + LineEnding + LineEnding + 'Du har endringer i data som ikke er lagret. Bruk Commit eller Rollback først, og kjør setningen på nytt.';
  sFKanIkkeRedigeres = 'Kan ikke redigeres: %s';
  sFFeilISetningAv = 'Feil i setning %s av %s';
  sFStopp = 'Stopp';
  sFFortsett = 'Fortsett';
  sFFortsettVedAlleFeil = 'Fortsett ved alle feil';
  sFSkriptStartetSetningerEscAvbryter = 'Skript startet %s, %s setninger. Esc avbryter.';
  sFAvbruttMedEscForSetning = 'Avbrutt med Esc før setning %s.';
  sFKjorerSetningAvEscAvbryter = 'Kjører setning %d av %d …  (Esc avbryter)';
  sFSkilletegnByttet = '%sskilletegn byttet';
  sFHoppetOver = '%shoppet over (%s)';
  sFFEIL = '%sFEIL';
  sFStoppetVedFeilISetning = 'Stoppet ved feil i setning %s.';
  sFFerdig = 'Ferdig: %s.';
  sFEndringerIDataErIkkeLagret = 'Endringer i data er ikke lagret ennå: bruk Commit eller Rollback. Endringer i metadata (DDL) er lagret.';
  sFSkriptetStoppetSeLoggFanen = 'Skriptet stoppet: %s. Se Logg-fanen.';
  sFSkriptFerdig = 'Skript ferdig: %s';
  sFProfileren = 'Profileren';
  sFForsteGangProfilerenBrukesLagerFir = 'Første gang profileren brukes, lager Firebird ti tabeller i databasen (PLG$PROF_…) der målingene lagres. De blir liggende.' + LineEnding + LineEnding + 'Bruk helst en kopi eller en testdatabase.' + LineEnding + LineEnding + 'Vil du lage tabellene i %s og kjøre?';
  sFSettMarkorenISetningenSomSkal = 'Sett markøren i setningen som skal profileres.';
  sFProfilerenMalerKjoringIkkeDDLKjor = 'Profileren måler kjøring, ikke DDL. Kjør for eksempel select fra prosedyren, execute procedure eller execute block.';
  sFProfilerenFinnesFraFirebird5Denne = 'Profileren finnes fra Firebird 5. Denne serveren er Firebird %s.';
  sFProfilertMenSetningenFeilet = 'Profilert, men setningen feilet: %s';
  sFProfilertPaMsEndringeneSetningenGj = 'Profilert på %d ms. Endringene setningen gjorde, er rullet tilbake.';
  sFProfilerenFeilet = 'Profileren feilet: %s';
  sFSQLFilenErEndret = 'SQL-filen er endret';
  sFErEndretSidenDenBleLagret = '%s er endret siden den ble lagret.';
  sFLagre = 'Lagre';
  sFIkkeLagre = 'Ikke lagre';
  sFLagreSQL2 = 'Lagre SQL';
  sFLagret = 'Lagret %s';
  sFApneSQL = 'Åpne SQL';
  sFApnet = 'Åpnet %s';
  sFFbverktoy2 = 'Fbverktoy - %s';
  sFSkrevetUtSideR = 'Skrevet ut: %s, %s side(r)';
  sFEndringerSomIkkeErLagret = 'Endringer som ikke er lagret';
  sFDetFinnesEndringerSomIkkeEr = 'Det finnes endringer som ikke er lagret med commit.' + LineEnding + 'Hva vil du gjøre med dem?';
  { -- menyer og faner -- }
  sMNyDatabasePa = 'Ny database på %s …';
  sMGjenopprettDatabasePa = 'Gjenopprett database på %s …';
  sMGaTil = 'Gå til %s';
  sMSQL = 'SQL';
  sMMetadata = 'Metadata';
  sMPlan = 'Plan';
  sMLogg = 'Logg';
  sMDiagram = 'Diagram';
  sMSammenlign = 'Sammenlign';
  sMProfil = 'Profil';
  sMNyDatabase = 'Ny database …';
  sMGjenopprettDatabase = 'Gjenopprett database …';
  sMKobleFra = 'Koble fra';
  sMKobleTil = 'Koble til';
  sMEndre = 'Endre …';
  sMSlett = 'Slett';
  sMERDiagram = 'ER-diagram';
  sMSammenlignMed = 'Sammenlign med …';
  sMSikkerhetskopi = 'Sikkerhetskopi …';
  sMErstattMedSikkerhetskopi = 'Erstatt med sikkerhetskopi …';
  sMOppdater = 'Oppdater';
  sMVisData = 'Vis data';
  sMVisIDiagram = 'Vis i diagram';
  sMKjor = 'Kjør';
  sMNyBruker = 'Ny bruker …';
  sMKobleFra2 = 'Koble fra …';
  sMAvbrytSporringen = 'Avbryt spørringen …';
  sMSlett2 = 'Slett …';
  sMKlippUtCtrlX = 'Klipp ut   (Ctrl+X)';
  sMKopierCtrlC = 'Kopier   (Ctrl+C)';
  sMLimInnCtrlV = 'Lim inn   (Ctrl+V)';
  sMKommenterAvPaCtrl = 'Kommenter av/på   (Ctrl+/)';
  sMBlokkommentarShiftAltA = 'Blokkommentar   (Shift+Alt+A)';
  sMKjorSQLEllerSkriptF9 = 'Kjør SQL eller skript   (F9)';
  sMKjorSetningenVedMarkorenCtrlEnter = 'Kjør setningen ved markøren   (Ctrl+Enter)';
  sMVisPlanUtenAKjoreShiftF9 = 'Vis plan uten å kjøre   (Shift+F9)';
  sMKjorMedProfilerCtrlF9 = 'Kjør med profiler   (Ctrl+F9)';
  sMKopierCellenCtrlC = 'Kopier cellen   (Ctrl+C)';
  sMKopierRaden = 'Kopier raden';
  sMKopierAltForRegnearkCtrlShiftC = 'Kopier alt, for regneark   (Ctrl+Shift+C)';
  sMLagreSomCSV = 'Lagre som CSV …';
  sMLagreSomINSERTSetninger = 'Lagre som INSERT-setninger …';
  sMKopierSomINSERTSetninger = 'Kopier som INSERT-setninger …';
  sMNyRadInsert = 'Ny rad   (Insert)';
  sMSlettRadenCtrlDelete = 'Slett raden   (Ctrl+Delete)';
  sMSQLForslag = 'SQL-forslag';
  sMNyTabell = 'Ny tabell';
  sMNyttView = 'Nytt view';
  sMNyFunksjon = 'Ny funksjon';
  sMNyProsedyre = 'Ny prosedyre';
  sMNyGenerator = 'Ny generator';
  sMNyttUnntak = 'Nytt unntak';
  sMNyTrigger = 'Ny trigger';
  sMNyttDomene = 'Nytt domene';
  sMSelectMedAlleFelter = 'Select med alle felter';
  sMInsertMedAlleFelter = 'Insert med alle felter';
  sMLeggTilFelt = 'Legg til felt';
  sMNyIndeks = 'Ny indeks';
  sMNyFremmednokkel = 'Ny fremmednøkkel';
  sMNySjekkCheck = 'Ny sjekk (check)';
  sMPrimaernokkel = 'Primærnøkkel';
  sMSlettTabellen = 'Slett tabellen';
  sMEndre2 = 'Endre';
  sMSlettViewet = 'Slett viewet';
  sMAktivInaktiv = 'Aktiv / inaktiv';
  sMSlettTriggeren = 'Slett triggeren';
  sMSettNyVerdi = 'Sett ny verdi';
  sMSlettGeneratoren = 'Slett generatoren';
  sMEndreMeldingen = 'Endre meldingen';
  sMSlettUnntaket = 'Slett unntaket';
  sMEndreType = 'Endre type';
  sMSlettDomenet = 'Slett domenet';
  sMGiNyttNavn = 'Gi nytt navn';
  sMPakrevdNotNullAvPa = 'Påkrevd (not null) av / på';
  sMStandardverdi = 'Standardverdi';
  sMFlyttPosisjon = 'Flytt (posisjon)';
  sMSlettFeltet = 'Slett feltet';
  sMBeregnStatistikkPaNytt = 'Beregn statistikk på nytt';
  sMSlettIndeksen = 'Slett indeksen';
  { Verktøylinjen }
  sKnappNyFil = 'Nytt SQL-vindu';
  sKnappApne = 'Åpne SQL-fil (Ctrl+O)';
  sKnappLagre = 'Lagre SQL-fil (Ctrl+S)';
  sKnappSkrivUt = 'Skriv ut (Ctrl+P)';
  sKnappKlipp = 'Klipp ut (Ctrl+X)';
  sKnappKopier = 'Kopier (Ctrl+C)';
  sKnappLimInn = 'Lim inn (Ctrl+V)';
  sKnappAngre = 'Angre (Ctrl+Z)';
  sKnappKjor = 'Kjør SQL eller skript (F9). Ctrl+Enter kjører setningen ved markøren';
  sKnappCommit = 'Commit';
  sKnappRollback = 'Rollback';
  sKnappEksempler = 'SQL-eksempler';
  sLogoTips = 'Om Fbverktoy (dobbeltklikk). Høyreklikk for språk.';
  sKnappHjelp = 'Hjelp   (F1)';
  sMenyOm = 'Om Fbverktoy …';
  sMenySprak = 'Språk';


{ Lokal kan skrives på norsk eller på språket programmet viser. }
function ErLokal(const Vert: string): Boolean;
begin
  Result := SameText(Trim(Vert), 'Lokal') or SameText(Trim(Vert), sTLokalVert);
end;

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
  Merke.Caption := Format(sFKjorer, [Verktoy]);

  Bunn := TPanel.Create(Self);
  Bunn.Parent := Self;
  Bunn.Align := alBottom;
  Bunn.Height := 44;
  Bunn.BevelOuter := bvNone;
  Knapp := TButton.Create(Self);
  Knapp.Parent := Bunn;
  Knapp.Caption := sFAvbryt;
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
      Skriv(Format(sFKunneIkkeStarte, [Verktoy, E.Message]));
      Merke.Caption := sFFeilet;
      Knapp.Caption := sFLukk;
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
        Skriv(Format(sFKunneIkkeStarte, [Verktoy, E.Message]));
        Ok := False;
      end;
    end;
  end;
  Skriv('');
  if Ok and (Pos('Summary of validation errors', Logg.Text) > 0) then
  begin
    { gfix avslutter uten feilkode selv om valideringen fant feil. }
    Merke.Caption := sFFerdigMenValideringenFantFeilSe;
    Skriv(sFValideringenFantFeilSeOppsummering);
  end
  else if Ok then
  begin
    Merke.Caption := sFFerdigUtenFeil;
    Skriv(sFFerdigUtenFeil);
  end
  else
  begin
    Merke.Caption := Format(sFFeiletKodeSeMeldingeneUnder, [Verktoy, IntToStr(Prosess.ExitCode)]);
    Skriv(Format(sFFeiletMedKode, [Verktoy, IntToStr(Prosess.ExitCode)]));
    if Pos('incompatible with current', Logg.Text) > 0 then
    begin
      Skriv('');
      Skriv(sFDatabasenErApenIEtAnnet);
    end;
  end;
  Knapp.Caption := sFLukk;
end;

procedure TGbakVindu.KnappClick(Sender: TObject);
var
  Linje: string;
begin
  if Prosess.Running then
  begin
    if Verktoy = 'gbak' then
      Linje := sFFilenDenSkriverTilBlirUfullstendig
    else
      Linje := '';
    if MessageDlg(Format(sFAvbryte, [Verktoy, Linje]), mtConfirmation,
      [mbYes, mbNo], 0) <> mrYes then
      Exit;
    Koe.Clear;
    Prosess.Terminate(1);
    Tid.Enabled := False;
    LesUt;
    Skriv('');
    if Verktoy = 'gbak' then
      Skriv(sFAvbruttFilenGbakSkrevTilEr)
    else
      Skriv(sFAvbrutt);
    Merke.Caption := sFAvbrutt;
    Ok := False;
    Knapp.Caption := sFLukk;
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
  Caption := Format(sFInnholdI, [Feltnavn]);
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
  KnappBilde := Knapp(sFBilde, 10, 80, BildeClick);
  KnappTekst := Knapp(sFTekst, 96, 80, TekstClick);
  KnappHex := Knapp(sFHex, 182, 80, HexClick);
  Knapp(sFLagreSom, 290, 110, LagreClick);
  Knapp(sFApneIProgram, 406, 130, ApneClick);
  BrytValg := TCheckBox.Create(Self);
  BrytValg.Parent := Bunn;
  BrytValg.Caption := sFBrytLinjer;
  BrytValg.SetBounds(550, 12, 110, 24);
  BrytValg.Checked := True;
  BrytValg.OnClick := BrytClick;
  with Knapp(sFLukk, 0, 88, nil) do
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
  Typenavn := sFBinaerdata;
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
        Typenavn := Format(sFPunkter, [Typenavn, IntToStr(Bilde.Picture.Width), IntToStr(Bilde.Picture.Height)]);
        if Start > 0 then
          Typenavn := Format(sFMedDelphiBildehode, [Typenavn]);
      except
        on E: Exception do
        begin
          ErBilde := False;
          Typenavn := Format(sFSomIkkeKanLeses, [Typenavn, E.Message]);
        end;
      end;
    finally
      M.Free;
    end;
  end
  else if Typenavn = sFBinaerdata then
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
        Typenavn := sFRTFTekst;
        Endelse := '.rtf';
      end
      else
      begin
        Typenavn := sFTekst;
        Endelse := '.txt';
      end;
    end;
  end;

  Info.Caption := Navn + ':  ' + Typenavn + ', ' + StorrelseTekst(N);
  if ErTekst then
  begin
    if Win1252 then
      Varsel.Caption := sFTekstenErIkkeGyldigUTF8
    else
      Varsel.Caption := '';
  end
  else if not ErBilde then
    Varsel.Caption := sFBinaerdataSomFbverktoyIkkeKanVise;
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
      Linjer.Add(sFBareDenForsteMegabytenVisesBruk);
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
    Dialog.Title := Format(sFLagreInnholdetI, [Navn]);
    Dialog.FileName := LowerCase(Navn) + Endelse;
    Dialog.InitialDir := GetUserDir;
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if Dialog.Execute then
    begin
      { Bildet lagres uten Delphi-hodet, så det kan åpnes i vanlige program. }
      SkrivBytes(Dialog.FileName, Data, Start);
      Info.Caption := Format(sFLagretI, [Navn, Dialog.FileName]);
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
    ShowMessage(Format(sFFantIkkeNoeProgramSomKan, [Endelse, Fil]));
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
  { Hjelp i verktøylinjen, til venstre for logoen. }
  ikHjelp = ikSystem + 7;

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
    'C': Result := sQTypeTekst;
    'N': Result := sQTypeDesimal;
    'E': Result := sQTypeHeltall;
    'F': Result := sQTypeFlyttall;
    'D': Result := sQTypeDato;
    'T': Result := sQTypeTid;
    'S': Result := sQTypeTidsstempel;
    'L': Result := sQTypeBoolsk;
    'B': Result := sQTypeBlob;
  else
    Result := sQTypeUkjent;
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
      Vert := sTLokalVert;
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
    Vert := sTLokalVert;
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
  Caption := sFFbverktoy;
  Tilkoblinger := TObjectList.Create(True);
  Eksempler := TObjectList.Create(True);
  DbEksempler := TObjectList.Create(True);
  { Standardvalg under System: vanlig statistikk, og validering som bare leser. }
  StatValg := ',-d,-i,';
  ValValg := ',-v,-full,-n,';
  DB := TIBDatabase.Create(Self);
  TR := TIBTransaction.Create(Self);
  Q := TIBQuery.Create(Self);
  Oppdatering := TIBUpdateSQL.Create(Self);
  RedigerKolonner := TStringList.Create;
  RedigerNokler := TStringList.Create;
  EndredeCeller := TStringList.Create;
  NyeRader := TStringList.Create;
  ForPost := TStringList.Create;
  GridEndringer := TStringList.Create;
  NokkelEndringer := TStringList.Create;
  Q.BeforePost := QForPost;
  Q.AfterPost := QEtterPost;
  Q.AfterCancel := QEtterAvbryt;
  Q.BeforeDelete := QForSletting;
  Q.AfterDelete := QEtterSletting;
  Q.BeforeClose := QForLukking;
  Q.EnableStatistics := True;
  TabellNavnListe := TStringList.Create;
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
  SettStatus(sFIngenTilkobling);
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
  DbEksempler.Free;
  RedigerKolonner.Free;
  RedigerNokler.Free;
  EndredeCeller.Free;
  NyeRader.Free;
  ForPost.Free;
  GridEndringer.Free;
  NokkelEndringer.Free;
  Tilkoblinger.Free;
end;

procedure THovedForm.HjelpClick(Sender: TObject);
begin
  VisHjelp(HjelpEmne);
end;

function THovedForm.HjelpEmne: string;
var
  N: TTreeNode;
begin
  { Ankeret i hjelpeteksten for det man står i: treet, rutenettet eller fanen. }
  if Tre.Focused then
  begin
    Result := 'treet';
    N := Tre.Selected;
    while N <> nil do
    begin
      if (N.Data <> nil) and (TNodeInfo(N.Data).Ikon = ikSystem) then
        Exit('system');
      N := N.Parent;
    end;
    Exit;
  end;
  if Rutenett.Focused then
    Exit('resultat');
  if Sider.ActivePage = SideMeta then
    Result := 'metadata'
  else if Sider.ActivePage = SidePlan then
    Result := 'plan'
  else if Sider.ActivePage = SideLogg then
    Result := 'logg'
  else if Sider.ActivePage = SideDiagram then
    Result := 'diagram'
  else if Sider.ActivePage = SideSammenlign then
    Result := 'sammenlign'
  else if Sider.ActivePage = SideProfil then
    Result := 'profil'
  else
    Result := 'sql';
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
  if (Key = VK_F1) and (Shift = []) then
  begin
    VisHjelp(HjelpEmne);
    Key := 0;
  end
  else if Kjorer and (Key = VK_ESCAPE) then
  begin
    AvbrytSkript := True;
    Key := 0;
  end
  else if SqlTekst.Focused and (Shift = [ssCtrl]) and (Key = VK_RETURN) then
  begin
    { Ctrl+Enter: bare setningen der markøren står. }
    if KnappKjor.Enabled then
      KjorSetningVedMarkor;
    Key := 0;
  end
  else if (Key = 120) and (Shift = [ssCtrl]) and KnappKjor.Enabled then
  begin
    KjorMedProfiler;
    Key := 0;
  end
  else if (Key = 120) and (Shift = [ssShift]) and KnappKjor.Enabled then
  begin
    VisPlanUtenAKjore;
    Key := 0;
  end
  else if (Key = 120) and KnappKjor.Enabled then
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
  else if Rutenett.Focused and (Key = Ord('C')) and (Shift = [ssCtrl]) then
  begin
    KopierCelleClick(nil);
    Key := 0;
  end
  else if Rutenett.Focused and (Key = Ord('C')) and (Shift = [ssCtrl, ssShift]) then
  begin
    KopierAltClick(nil);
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
var
  LogoPng: TPortableNetworkGraphic;
  M, Sm: TMenuItem;
  V: TSprakValg;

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
  KnappNyFil := VerktoyKnapp(ikNyFil, 4, sKnappNyFil, NyFilClick);
  KnappApne := VerktoyKnapp(ikApne, 34, sKnappApne, ApneClick);
  KnappLagre := VerktoyKnapp(ikLagre, 64, sKnappLagre, LagreClick);
  KnappSkrivUt := VerktoyKnapp(ikSkrivUt, 94, sKnappSkrivUt, SkrivUtClick);
  Skille(128);
  KnappKlipp := VerktoyKnapp(ikKlipp, 134, sKnappKlipp, KlippClick);
  KnappKopier := VerktoyKnapp(ikKopier, 164, sKnappKopier, KopierClick);
  KnappLimInn := VerktoyKnapp(ikLimInn, 194, sKnappLimInn, LimInnClick);
  KnappAngre := VerktoyKnapp(ikAngre, 224, sKnappAngre, AngreClick);
  Skille(258);
  KnappKjor := VerktoyKnapp(ikKjor, 264, sKnappKjor, KjorClick);
  KnappCommit := VerktoyKnapp(ikCommit, 294, sKnappCommit, CommitClick);
  KnappRollback := VerktoyKnapp(ikRollback, 324, sKnappRollback, RollbackClick);
  Skille(358);
  KnappEksempler := VerktoyKnapp(ikEksempler, 364, sKnappEksempler, EksemplerClick);
  EksempelMeny := TPopupMenu.Create(Self);
  { Logoen til høyre; dobbeltklikk viser Om-vinduet. }
  LogoBilde := TImage.Create(Self);
  LogoBilde.Parent := Verktoy;
  LogoBilde.Align := alRight;
  LogoBilde.BorderSpacing.Right := 8;
  LogoBilde.BorderSpacing.Top := 1;
  LogoBilde.Width := 30;
  LogoBilde.Center := True;
  LogoPng := LagLogo(True);
  try
    LogoBilde.Picture.Assign(LogoPng);
  finally
    LogoPng.Free;
  end;
  LogoBilde.Hint := sLogoTips;
  LogoBilde.ShowHint := True;
  LogoBilde.OnDblClick := LogoDblClick;
  KnappHjelp := VerktoyKnapp(ikHjelp, 0, sKnappHjelp, HjelpClick);
  KnappHjelp.Align := alRight;
  KnappHjelp.Width := 30;
  KnappHjelp.Left := LogoBilde.Left - 30;
  KnappHjelp.BorderSpacing.Right := 2;
  LogoBilde.PopupMenu := TPopupMenu.Create(Self);
  LogoBilde.PopupMenu.OnPopup := LogoMenyApnes;
  M := TMenuItem.Create(Self);
  M.Caption := sMenyOm;
  M.OnClick := LogoDblClick;
  LogoBilde.PopupMenu.Items.Add(M);
  M := TMenuItem.Create(Self);
  M.Caption := '-';
  LogoBilde.PopupMenu.Items.Add(M);
  Sm := TMenuItem.Create(Self);
  Sm.Caption := sMenySprak;
  LogoBilde.PopupMenu.Items.Add(Sm);
  for V := Low(TSprakValg) to High(TSprakValg) do
  begin
    M := TMenuItem.Create(Self);
    M.Caption := SprakNavn(V);
    M.Tag := Ord(V);
    M.RadioItem := True;
    M.GroupIndex := 1;
    M.OnClick := SprakClick;
    Sm.Add(M);
  end;

  Status := TStatusBar.Create(Self);
  Status.Parent := Self;
  Status.Align := alBottom;
  Status.SimplePanel := False;
  with Status.Panels.Add do
    Width := 900;
  with Status.Panels.Add do
  begin
    Width := 340;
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
  Tre.OnCollapsed := TreLukket;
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
  SideSQL.Caption := sMSQL;
  SideMeta := TTabSheet.Create(Self);
  SideMeta.PageControl := Sider;
  SideMeta.Caption := sMMetadata;
  SidePlan := TTabSheet.Create(Self);
  SidePlan.PageControl := Sider;
  SidePlan.Caption := sMPlan;
  SideLogg := TTabSheet.Create(Self);
  SideLogg.PageControl := Sider;
  SideLogg.Caption := sMLogg;
  SideDiagram := TTabSheet.Create(Self);
  SideDiagram.PageControl := Sider;
  SideDiagram.Caption := sMDiagram;
  DiagramVis := TDiagramVisning.Create(Self);
  DiagramVis.Parent := SideDiagram;
  DiagramVis.Align := alClient;
  DiagramVis.Tomtekst := sFKobleTilEnDatabaseSaTegnes;
  DiagramVis.OnMelding := SettStatus;
  DiagramVis.OnEndret := DiagramEndret;
  DiagramVis.OnLesInn := DiagramLesInn;
  DiagramVis.OnFkSql := DiagramFkSql;
  SideSammenlign := TTabSheet.Create(Self);
  SideSammenlign.PageControl := Sider;
  SideSammenlign.Caption := sMSammenlign;
  SammenlignVis := TSammenligningVisning.Create(Self);
  SammenlignVis.Parent := SideSammenlign;
  SammenlignVis.Align := alClient;
  SammenlignVis.OnKoble := SammenlignKoble;
  SammenlignVis.OnMelding := SettStatus;
  SammenlignVis.OnSkript := SammenlignSkript;
  SideProfil := TTabSheet.Create(Self);
  SideProfil.PageControl := Sider;
  SideProfil.Caption := sMProfil;
  ProfilVis := TProfilVisning.Create(Self);
  ProfilVis.Parent := SideProfil;
  ProfilVis.Align := alClient;

  SqlFarge := TFbSqlSyn.Create(Self);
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
  LagFullforing;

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
  Rutenett.OnDrawColumnCell := RutenettTegnCelle;
  Rutenett.OnDblClick := RutenettDblClick;
  Rutenett.OnMouseDown := RutenettMus;
  LagRutenettMeny;
  Rutenett.Hint := sFDobbeltklikkPaEtFeltForA;
  Rutenett.ShowHint := True;

  MetaFarge := TFbSqlSyn.Create(Self);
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
  KlareEditor(ProfilVis.Kode);
  KlareEditor(SammenlignVis.EdA);
  KlareEditor(SammenlignVis.EdB);
  SammenlignVis.EdA.Highlighter := MetaFarge;
  SammenlignVis.EdB.Highlighter := MetaFarge;
  MetaTekst.OnStatusChange := MetaEndret;
  MetaLinjal.Font.Assign(MetaTekst.Font);
  MetaLinjal.Height := MetaTekst.LineHeight + 4;

  { Logg fra skript: én linje per setning. }
  LoggTekst := TSynEdit.Create(Self);
  LoggTekst.Parent := SideLogg;
  LoggTekst.Align := alClient;
  LoggTekst.ReadOnly := True;
  KlareEditor(LoggTekst);
  LoggTekst.Gutter.Visible := False;
  { Plan og statistikk for siste spørring. }
  PlanTekst := TSynEdit.Create(Self);
  PlanTekst.Parent := SidePlan;
  PlanTekst.Align := alClient;
  PlanTekst.ReadOnly := True;
  KlareEditor(PlanTekst);
  PlanTekst.Gutter.Visible := False;
  PlanTekst.Lines.Text := sFHerKommerTidLesingerOgPlanen;

  LoggTekst.Lines.Text := sFHerKommerLoggenNarDuKjorer;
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
        T.Tegnsett := Verdi
      else if Nokkel = 'sqlfil' then
        T.SqlFil := Verdi;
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
      if T.SqlFil <> '' then
        Fil.Add('sqlfil : ' + T.SqlFil);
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
  LeggEksempel(sQEksGenerator,
    'select gen_id("GENERATORNAVN", 0) from rdb$database');
  LeggEksempel(sTTabeller,
    'select trim(rdb$relation_name) as tabell' + LineEnding +
    'from rdb$relations' + LineEnding +
    'where coalesce(rdb$system_flag, 0) = 0' + LineEnding +
    '  and rdb$view_blr is null' + LineEnding +
    'order by 1');
  LeggEksempel(sTViews,
    'select trim(rdb$relation_name) as visning' + LineEnding +
    'from rdb$relations' + LineEnding +
    'where coalesce(rdb$system_flag, 0) = 0' + LineEnding +
    '  and rdb$view_blr is not null' + LineEnding +
    'order by 1');
  LeggEksempel(sQEksFelter,
    'select trim(rdb$field_name) as felt, rdb$field_position as posisjon' + LineEnding +
    'from rdb$relation_fields' + LineEnding +
    'where rdb$relation_name = ''TABELL''' + LineEnding +
    'order by rdb$field_position');
  LeggEksempel(sQEksIndekser,
    'select trim(rdb$index_name) as indeks, rdb$unique_flag as unik' + LineEnding +
    'from rdb$indices' + LineEnding +
    'where rdb$relation_name = ''TABELL''' + LineEnding +
    'order by 1');
  LeggEksempel(sQEksTriggere,
    'select trim(rdb$trigger_name) as triggernavn, rdb$trigger_type' + LineEnding +
    'from rdb$triggers' + LineEnding +
    'where rdb$relation_name = ''TABELL''' + LineEnding +
    'order by rdb$trigger_sequence, 1');
  LeggEksempel(sTBrukere,
    'select distinct trim(rdb$user) as bruker' + LineEnding +
    'from rdb$user_privileges' + LineEnding +
    'order by 1');
  SkrivEksempler;
end;

procedure THovedForm.LesEksempelFil;
begin
  LesEksempelListe(EksempelFil, Eksempler);
end;

procedure THovedForm.LesEksempelListe(const Filnavn: string; Liste: TObjectList);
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
      Liste.Add(E);
      E := nil;
    end
    else
      FreeAndNil(E);
    SQL.Clear;
    IBlokk := False;
  end;
begin
  Liste.Clear;
  if not FileExists(Filnavn) then
    Exit;
  Fil := TStringList.Create;
  SQL := TStringList.Create;
  E := nil;
  IBlokk := False;
  try
    Fil.LoadFromFile(Filnavn);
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
begin
  SkrivEksempelListe(EksempelFil, 'Eksempler for Fbverktoy.', Eksempler);
end;

procedure THovedForm.SkrivEksempelListe(const Filnavn, Overskrift: string; Liste: TObjectList);
var
  Fil, Del: TStringList;
  I, J: Integer;
  E: TEksempel;
begin
  Fil := TStringList.Create;
  Del := TStringList.Create;
  try
    Fil.Add('# ' + Overskrift);
    Fil.Add('# navn :, deretter SQL mellom <<< og >>>.');
    for I := 0 to Liste.Count - 1 do
    begin
      E := TEksempel(Liste[I]);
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
    if ExtractFilePath(Filnavn) <> '' then
      ForceDirectories(ExtractFilePath(Filnavn));
    Fil.SaveToFile(Filnavn);
  finally
    Del.Free;
    Fil.Free;
  end;
end;

const
  { Tag på menypunktene: eksempler for databasen ligger over denne grensen. }
  DbTag = 100000;

procedure THovedForm.FyllEksempler;
var
  I: Integer;
  M, Slett: TMenuItem;

  function Punkt(Forelder: TMenuItem; const Tittel: string; Tag: Integer;
    Hendelse: TNotifyEvent): TMenuItem;
  begin
    Result := TMenuItem.Create(EksempelMeny);
    Result.Caption := Tittel;
    Result.Tag := Tag;
    Result.OnClick := Hendelse;
    if Forelder = nil then
      EksempelMeny.Items.Add(Result)
    else
      Forelder.Add(Result);
  end;

  function Overskrift(const Tittel: string): TMenuItem;
  begin
    Result := Punkt(nil, Tittel, -1, nil);
    Result.Enabled := False;
  end;

begin
  { Menyen under bokikonet: spørringene for databasen du er koblet til,
    de generelle eksemplene, og så lagre og slett. }
  EksempelMeny.Items.Clear;
  if Aktiv <> nil then
  begin
    Overskrift('— ' + Aktiv.Navn + ' —');
    for I := 0 to DbEksempler.Count - 1 do
      Punkt(nil, TEksempel(DbEksempler[I]).Navn, DbTag + I, HentClick);
    if DbEksempler.Count = 0 then
      Overskrift(sFIngenLagretEnna);
    Punkt(nil, '-', -1, nil);
    Overskrift(sFGenerelle);
  end;
  for I := 0 to Eksempler.Count - 1 do
    Punkt(nil, TEksempel(Eksempler[I]).Navn, I, HentClick);
  Punkt(nil, '-', -1, nil);
  Punkt(nil, sFLagreSQLSomGenereltEksempel, -1, LagreSqlClick);
  if Aktiv <> nil then
    Punkt(nil, Format(sFLagreSQLFor, [Aktiv.Navn]), -1, LagreDbSqlClick);
  if Eksempler.Count + DbEksempler.Count > 0 then
  begin
    Slett := Punkt(nil, sFSlettEksempel, -1, nil);
    for I := 0 to DbEksempler.Count - 1 do
      Punkt(Slett, Aktiv.Navn + ': ' + TEksempel(DbEksempler[I]).Navn, DbTag + I, SlettSqlClick);
    if (DbEksempler.Count > 0) and (Eksempler.Count > 0) then
      Punkt(Slett, '-', -1, nil);
    for I := 0 to Eksempler.Count - 1 do
      Punkt(Slett, TEksempel(Eksempler[I]).Navn, I, SlettSqlClick);
  end;
  if Aktiv <> nil then
  begin
    M := Punkt(nil, Format(sFFilFor, [Aktiv.Navn]), -1, DbFilClick);
    M.Hint := DbEksempelFil(Aktiv);
  end;
end;

function TryggFilnavn(const Navn: string): string;
var
  I: Integer;
begin
  Result := Navn;
  for I := 1 to Length(Result) do
    if Result[I] in ['/', '\', ':', '*', '?', '"', '<', '>', '|', ' '] then
      Result[I] := '_';
  if Result = '' then
    Result := 'database';
end;

function THovedForm.DbEksempelFil(T: TTilkobling): string;
begin
  { Egen fil per tilkobling. ~ betyr hjemmemappen. }
  if T = nil then
    Exit('');
  Result := T.SqlFil;
  if (Result <> '') and (Result[1] = '~') then
    Result := GetUserDir + Copy(Result, 3, MaxInt);
  if Result = '' then
    Result := ExtractFilePath(IniFil) + 'sql' + PathDelim + TryggFilnavn(T.Navn) + '.sql';
end;

procedure THovedForm.LesDbEksempler;
begin
  DbEksempler.Clear;
  if Aktiv <> nil then
    try
      LesEksempelListe(DbEksempelFil(Aktiv), DbEksempler);
    except
      on E: Exception do
        SettStatus(Format(sFKunneIkkeLese, [DbEksempelFil(Aktiv), EnLinje(E.Message)]));
    end;
  FyllEksempler;
end;

procedure SettFilDialog(Dialog: TSaveDialog; const Fil: string);
var
  Mappe: string;
begin
  { GTK-dialogen gir feil om mappen ikke finnes ennå (som sql/ før første
    lagring). Da åpnes nærmeste mappe som finnes, med filnavnet utfylt. }
  Mappe := ExcludeTrailingPathDelimiter(ExtractFilePath(Fil));
  while (Mappe <> '') and not DirectoryExists(Mappe) do
  begin
    if ExtractFileDir(Mappe) = Mappe then
      Break;
    Mappe := ExtractFileDir(Mappe);
  end;
  if (Mappe = '') or not DirectoryExists(Mappe) then
    Mappe := GetUserDir;
  Dialog.InitialDir := Mappe;
  if DirectoryExists(ExtractFilePath(Fil)) then
    Dialog.FileName := Fil
  else
    Dialog.FileName := ExtractFileName(Fil);
end;

procedure THovedForm.VelgSqlFilClick(Sender: TObject);
var
  Dialog: TSaveDialog;
begin
  if SqlFilFelt = nil then
    Exit;
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Title := sFFilForSporringeneTilDenneDatabasen;
    Dialog.Filter := sFSQLFilerSqlSqlAlleFiler;
    Dialog.DefaultExt := 'sql';
    Dialog.Options := Dialog.Options - [ofOverwritePrompt];
    if Trim(SqlFilFelt.Text) <> '' then
      SettFilDialog(Dialog, Trim(SqlFilFelt.Text))
    else
      SettFilDialog(Dialog, GetUserDir + 'Prosjekter' + PathDelim + 'fbverktoy.sql');
    if Dialog.Execute then
      SqlFilFelt.Text := Dialog.FileName;
  finally
    Dialog.Free;
  end;
end;

procedure THovedForm.DbFilClick(Sender: TObject);
var
  Dialog: TSaveDialog;
  Gammel, Ny: string;
begin
  { Velg hvor spørringene for databasen ligger. Finnes filen, leses den;
    ellers flyttes spørringene som allerede er lagret dit. }
  if Aktiv = nil then
    Exit;
  Gammel := DbEksempelFil(Aktiv);
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Title := Format(sFFilForSporringeneTilNa, [Aktiv.Navn, Gammel]);
    Dialog.Filter := sFSQLFilerSqlSqlAlleFiler;
    Dialog.DefaultExt := 'sql';
    Dialog.Options := Dialog.Options - [ofOverwritePrompt];
    SettFilDialog(Dialog, Gammel);
    if not Dialog.Execute then
      Exit;
    Ny := Dialog.FileName;
  finally
    Dialog.Free;
  end;
  if Ny = Gammel then
    Exit;
  if FileExists(Ny) then
  begin
    if MessageDlg(Format(sFFinnesBrukeSporringeneIDenFilen, [Ny, Aktiv.Navn, Gammel]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    Aktiv.SqlFil := Ny;
    SkrivTilkoblinger;
    LesDbEksempler;
  end
  else
  begin
    Aktiv.SqlFil := Ny;
    if DbEksempler.Count > 0 then
      SkrivEksempelListe(Ny, 'Spørringer for ' + Aktiv.Navn + ' i Fbverktoy.', DbEksempler);
    SkrivTilkoblinger;
    FyllEksempler;
  end;
  SettStatus(Format(sFSporringeneForLiggerI, [Aktiv.Navn, Ny]));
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
    ShowMessage(sFFantIkkeGbakInstallerFirebirdVerkt);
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
  Result := RedigerTilkobling(T, Format(sFPassordFor, [T.Navn]));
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
    Dialog.Title := Format(sFSikkerhetskopiAv, [T.Navn]);
    Dialog.Filter := sFFirebirdSikkerhetskopiFbkFbkAlleFi;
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
  Gjenkoble := (T = Aktiv) and DB.Connected and ErLokal(Vert);
  if Gjenkoble then
  begin
    if not HaandterUlagret then
      Exit;
    KobleFra;
  end
  else if (T = Aktiv) and Ulagret then
    ShowMessage(sFEndringerSomIkkeErLagretMed);
  if KjorGbak(Format(sFSikkerhetskopiAv, [T.Navn]), ['-b', '-v', T.Sti, Fil], T) then
  begin
    SisteKopi := Fil;
    SettStatus(Format(sFSikkerhetskopiLagret, [Fil]));
  end
  else
    SettStatus(sFSikkerhetskopienFeilet);
  if Gjenkoble then
    KobleTil(T);
end;

function ErDenneMaskinen(const Vert: string): Boolean;
var
  V: string;
begin
  V := LowerCase(Vert);
  Result := ErLokal(Vert) or (V = 'localhost') or (V = '127.0.0.1') or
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
    Dialog.Title := sFVelgSikkerhetskopi;
    Dialog.Filter := sFFirebirdSikkerhetskopiFbkGbkFbkFBK;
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
         ErLokal(Trim(VertFelt.Text)) then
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
    MessageDlg(Format(sFFirebirdKanIkkeViseMappenePa, [Trim(VertFelt.Text)]), mtInformation, [mbOK], 0);
    Exit;
  end;
  Dialog := TSelectDirectoryDialog.Create(Self);
  try
    Dialog.Title := sFMappeForDenGjenopprettedeDatabasen;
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
    V := sTLokalVert;
  Mal := TilkoblingPaVert(V);
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := sFGjenopprettDatabase;
    Dialog.Position := poScreenCenter;
    Dialog.BorderStyle := bsDialog;
    Dialog.ClientWidth := 600;
    Dialog.ClientHeight := 268;

    Vert := Felt(sFMaskin, 14, 452,
      sFLokalBetyrAtFilenApnesDirekte);
    Vert.Text := V;
    Kopi := Felt(sFSikkerhetskopi, 48, 414, sFKopifilenPaDenneMaskinen);
    Kopi.Text := SisteKopi;
    Knapp(48, sFFinnSikkerhetskopien, VelgKopiClick);
    Mappe := Felt(sFMappe, 82, 414, sFMappenSlikServerenSerDen);
    Knapp(82, sFVelgMappePaDenneMaskinen, VelgMappeClick);
    Navn := Felt(sFDatabasenavn, 116, 452, sFTilkoblingenFarSammeNavn);
    Bruker := Felt(sFBruker, 150, 200, '');
    Passord := Felt(sFPassord, 184, 200, '');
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
    if (Mappe.Text = '') and ErLokal(Vert.Text) and (SisteKopi <> '') then
      Mappe.Text := ExtractFilePath(SisteKopi);
    if SisteKopi <> '' then
      Navn.Text := NavnFraKopi(SisteKopi);

    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := sFGjenopprett;
      ModalResult := mrOk;
      Default := True;
      SetBounds(392, 226, 100, 28);
    end;
    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := sFAvbryt;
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
      ShowMessage(sFMaskinSikkerhetskopiMappeOgDatabas);
      Exit;
    end;
    if not FileExists(KopiFil) then
    begin
      ShowMessage(Format(sFFinnerIkke, [KopiFil]));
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
    if not ErLokal(V) then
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

  if not KjorGbak(Format(sFGjenoppretter, [TilSti]), ['-c', '-v', KopiFil, TilSti], T) then
  begin
    T.Free;
    SettStatus(sFGjenopprettingenFeilet);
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
  SettStatus(Format(sFGjenopprettet, [TilSti]));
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
    Dialog.Title := Format(sFErstattMedSikkerhetskopi, [T.Navn]);
    Dialog.Filter := sFFirebirdSikkerhetskopiFbkGbkFbkFBK;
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
  if QuestionDlg(Format(sFErstatte, [T.Navn]),
    Format(sFDatabasenErstattesMedInnholdetIAlt, [T.Navn, T.Sti, KopiFil]),
    mtWarning, [mrYes, sFErstatt, mrCancel, sFAvbryt, 'IsDefault'], 0) <> mrYes then
    Exit;
  { Databasen kan ikke erstattes mens vi selv er koblet til den. }
  Gjenkoble := (T = Aktiv) and DB.Connected;
  if Gjenkoble then
  begin
    if not HaandterUlagret then
      Exit;
    KobleFra;
  end;
  if KjorGbak(Format(sFErstatter, [T.Navn]), ['-rep', '-v', KopiFil, T.Sti], T) then
  begin
    SisteKopi := KopiFil;
    SettStatus(Format(sFErErstattetMed, [T.Navn, ExtractFileName(KopiFil)]));
  end
  else
    SettStatus(Format(sFErstatningenFeiletSeMeldingeneFraG, [T.Navn]));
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
    MessageDlg(Format(sFDatabasenLiggerPaFirebirdKanIkke, [Vert, Vert]), mtInformation, [mbOK], 0);
    Exit;
  end;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := sFVelgDatabasefil;
    Dialog.Filter := sFFirebirdDatabaserFdbGdbFdbFDB;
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
  if not ErLokal(Vert) or (fpAccess(PChar(Fil), W_OK) <> 0) then
  begin
    if ErLokal(Vert) then
      Vert := 'localhost';
    StiFelt.Text := Vert + ':' + Fil;
  end
  else
    StiFelt.Text := Fil;
end;

function THovedForm.RedigerTilkobling(T: TTilkobling; const Overskrift: string): Boolean;
var
  Dialog: TForm;
  Navn, Sti, Bruker, Passord, Tegnsett, SqlFil: TEdit;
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
    Dialog.ClientHeight := 264;
    Navn := TEdit.Create(Dialog);
    Sti := TEdit.Create(Dialog);
    Bruker := TEdit.Create(Dialog);
    Passord := TEdit.Create(Dialog);
    Tegnsett := TEdit.Create(Dialog);
    Felt(sFNavn, 16, Navn, False);
    Felt(sFSti, 50, Sti, False);
    { Bla fram til en lokal databasefil. }
    Sti.Width := 322;
    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := '…';
      Hint := sFFinnEnDatabasefilPaDenneMaskinen;
      ShowHint := True;
      SetBounds(424, 47, 32, 28);
      OnClick := VelgDatabaseClick;
    end;
    StiFelt := Sti;
    Felt(sFBruker, 84, Bruker, False);
    Felt(sFPassord, 118, Passord, True);
    Felt(sFTegnsett, 152, Tegnsett, False);
    SqlFil := TEdit.Create(Dialog);
    Felt(sFSQLFil, 186, SqlFil, False);
    SqlFil.Width := 322;
    SqlFil.TextHint := sFTomSqlNavnSqlVedSiden;
    SqlFil.Hint := sFFilenMedSporringerForDenneDatabase;
    SqlFil.ShowHint := True;
    with TButton.Create(Dialog) do
    begin
      Parent := Dialog;
      Caption := '…';
      Hint := sFVelgEllerLagFilen;
      ShowHint := True;
      SetBounds(424, 183, 32, 28);
      OnClick := VelgSqlFilClick;
    end;
    SqlFilFelt := SqlFil;
    SqlFil.Text := T.SqlFil;
    Navn.Text := T.Navn;
    Sti.Text := T.Sti;
    Bruker.Text := T.Bruker;
    Passord.Text := T.Passord;
    Tegnsett.Text := T.Tegnsett;
    Ok := TButton.Create(Dialog);
    Ok.Parent := Dialog;
    Ok.Caption := sFOK;
    Ok.ModalResult := mrOk;
    Ok.Default := True;
    Ok.SetBounds(276, 224, 88, 28);
    Avbryt := TButton.Create(Dialog);
    Avbryt.Parent := Dialog;
    Avbryt.Caption := sFAvbryt;
    Avbryt.ModalResult := mrCancel;
    Avbryt.Cancel := True;
    Avbryt.SetBounds(372, 224, 88, 28);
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
      T.SqlFil := Trim(SqlFil.Text);
      if (T.Navn = '') or (T.Sti = '') or (T.Bruker = '') then
      begin
        ShowMessage(sFNavnStiOgBrukerMaVaere);
        Result := False;
      end;
    end;
  finally
    StiFelt := nil;
    SqlFilFelt := nil;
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
    if not RedigerTilkobling(T, Format(sFPassordFor, [T.Navn])) then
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
  SettStatus(sFIngenTilkobling);
end;

procedure THovedForm.NyClick(Sender: TObject);
var
  T: TTilkobling;
begin
  { En ny database kobles til med en gang. Fra en vertsmaskin er navnet fylt inn. }
  T := TTilkobling.Create;
  T.Tegnsett := 'UTF8';
  T.Bruker := 'SYSDBA';
  if (MenyVert <> '') and not ErLokal(MenyVert) then
    T.Sti := MenyVert + ':';
  if not RedigerTilkobling(T, sFNyDatabase) then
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
  if RedigerTilkobling(T, Format(sFEndre, [T.Navn])) then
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
  if MessageDlg(Format(sFFjerneFraListenSelveDatabasenBlir, [T.Navn]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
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
  GlemForslag;
  if not ((Info.Art = naGruppe) or (Info.Handling = hnBrukere) or
    ((Info.Art = naObjekt) and (Info.Extract in [eoTable, eoView, eoDomain, eoProcedure, eoFunction, eoTrigger, eoGenerator, eoException, eoPackage]))) then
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
        Punkt(sMNyDatabase, NyClick);
        Punkt(sMGjenopprettDatabase, GjenopprettNyClick);
      end;
    naVert:
      begin
        Punkt(Format(sMNyDatabasePa, [MenyVert]), NyClick);
        Punkt(Format(sMGjenopprettDatabasePa, [MenyVert]), GjenopprettNyClick);
      end;
    naDatabase:
      begin
        if Inne then
          Punkt(sMKobleFra, KobleFraClick)
        else
          Punkt(sMKobleTil, KobleTilClick);
        Punkt(sMEndre, EndreClick);
        Punkt(sMSlett, SlettClick);
        Punkt('-', nil);
        if Inne then
          Punkt(sMERDiagram, DiagramClick);
        Punkt(sMSammenlignMed, SammenlignClick);
        Punkt('-', nil);
        Punkt(sMSikkerhetskopi, SikkerhetskopiClick);
        Punkt(sMErstattMedSikkerhetskopi, ErstattClick);
      end;
    naGruppe:
      Punkt(sMOppdater, OppdaterClick);
    naObjekt:
      if TNodeInfo(Node.Data).Handling = hnAvhengighet then
      begin
        Punkt(Format(sMGaTil, [TNodeInfo(Node.Data).Navn]), GaTilClick);
        if TNodeInfo(Node.Data).Extract in [eoTable, eoView] then
          Punkt(sMVisData, VisDataClick);
      end
      else if TNodeInfo(Node.Data).Extract in [eoTable, eoView, eoDomain, eoProcedure, eoFunction, eoTrigger, eoGenerator, eoException, eoPackage] then
      begin
        if TNodeInfo(Node.Data).Extract in [eoTable, eoView] then
          Punkt(sMVisData, VisDataClick);
        if TNodeInfo(Node.Data).Extract = eoTable then
          Punkt(sMVisIDiagram, VisIDiagramClick);
        Punkt(sMOppdater, OppdaterClick);
      end;
    naDetalj:
      case TNodeInfo(Node.Data).Handling of
        hnStatistikk, hnValidering, hnBackup, hnRestore, hnRestoreNy:
          Punkt(sMKjor, KjorSystemClick);
        hnBrukere:
          begin
            Punkt(sMNyBruker, NyBrukerClick);
            Punkt(sMOppdater, OppdaterClick);
          end;
        hnOvervaking, hnTransaksjonMon:
          Punkt(sMOppdater, OppdaterOvervakingClick);
        hnTilkoblingMon:
          begin
            if not TNodeInfo(Node.Data).HarVerdi then
              Punkt(sMKobleFra2, KobleFraMonClick);
            Punkt(sMOppdater, OppdaterOvervakingClick);
          end;
        hnSporringMon:
          begin
            Punkt(sMAvbrytSporringen, AvbrytSporringClick);
            Punkt(sMOppdater, OppdaterOvervakingClick);
          end;
        hnBruker:
          begin
            Punkt(sMEndre, EndreBrukerClick);
            Punkt(sMSlett2, SlettBrukerClick);
            Punkt('-', nil);
            Punkt(sMNyBruker, NyBrukerClick);
          end;
      end;
  end;
  LeggForslagMeny(Node);
  if Meny.Items.Count > 0 then
    Meny.PopUp;
end;

procedure THovedForm.KjorClick(Sender: TObject);
begin
  KjorSQL;
end;

procedure THovedForm.CommitClick(Sender: TObject);
begin
  if not LagrePagaende then
    Exit;
  { Fra knappen spørres det når data er endret i rutenettet. Fra
    «endringer som ikke er lagret» har brukeren allerede svart. }
  if (Sender <> nil) and not SporForCommit then
    Exit;
  try
    Q.Close;
    if TR.Active then
      TR.Commit;
    GlemEndringer;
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
    if Q.State in [dsEdit, dsInsert] then
      Q.Cancel;
    Q.Close;
    if TR.Active then
      TR.Rollback;
    GlemEndringer;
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
  Liste: TObjectList;
begin
  I := TMenuItem(Sender).Tag;
  Liste := Eksempler;
  if I >= DbTag then
  begin
    Liste := DbEksempler;
    Dec(I, DbTag);
  end;
  if (I < 0) or (I >= Liste.Count) then
    Exit;
  E := TEksempel(Liste[I]);
  SqlTekst.Text := E.Sql;
  SisteEksempel := E.Navn;
  Sider.ActivePage := SideSQL;
  SqlTekst.SetFocus;
  SettStatus(E.Navn);
end;

procedure THovedForm.LagreEksempel(Liste: TObjectList; ForDb: Boolean);
var
  Navn, Sql, Hvor: string;
  I: Integer;
  E: TEksempel;
begin
  Sql := Trim(SqlTekst.Text);
  if Sql = '' then
  begin
    ShowMessage(sFSQLVinduetErTomt);
    Exit;
  end;
  if ForDb then
    Hvor := Aktiv.Navn
  else
    Hvor := sQGenereltEksempel;
  { Forslaget er eksempelet som sist ble hentet, så det er lett å lagre en rettelse. }
  Navn := SisteEksempel;
  if not InputQuery(Format(sFLagreSQL, [Hvor]),
    sFNavnSammeNavnErstatterDetGamle, Navn) then
    Exit;
  Navn := Trim(Navn);
  if Navn = '' then
    Exit;
  E := nil;
  for I := 0 to Liste.Count - 1 do
    if SameText(TEksempel(Liste[I]).Navn, Navn) then
    begin
      E := TEksempel(Liste[I]);
      Break;
    end;
  if E = nil then
  begin
    E := TEksempel.Create;
    Liste.Add(E);
  end;
  E.Navn := Navn;
  E.Sql := Sql;
  SisteEksempel := Navn;
  try
    if ForDb then
    begin
      SkrivEksempelListe(DbEksempelFil(Aktiv), 'Spørringer for ' + Aktiv.Navn + ' i Fbverktoy.', DbEksempler);
      SettStatus(Format(sFLagretI2, [Navn, DbEksempelFil(Aktiv)]));
    end
    else
    begin
      SkrivEksempler;
      SettStatus(Format(sFLagretEksempelet, [Navn]));
    end;
  except
    on Ex: Exception do
      MessageDlg(Format(sFKunneIkkeLagre, [Ex.Message]), mtError, [mbOK], 0);
  end;
  FyllEksempler;
end;

procedure THovedForm.LagreSqlClick(Sender: TObject);
begin
  LagreEksempel(Eksempler, False);
end;

procedure THovedForm.LagreDbSqlClick(Sender: TObject);
begin
  if Aktiv <> nil then
    LagreEksempel(DbEksempler, True);
end;

procedure THovedForm.SlettSqlClick(Sender: TObject);
var
  E: TEksempel;
  I: Integer;
  Liste: TObjectList;
  ForDb: Boolean;
begin
  I := TMenuItem(Sender).Tag;
  ForDb := I >= DbTag;
  Liste := Eksempler;
  if ForDb then
  begin
    if Aktiv = nil then
      Exit;
    Liste := DbEksempler;
    Dec(I, DbTag);
  end;
  if (I < 0) or (I >= Liste.Count) then
    Exit;
  E := TEksempel(Liste[I]);
  if MessageDlg(Format(sFSletteEksempelet, [E.Navn]), mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then
    Exit;
  if SameText(SisteEksempel, E.Navn) then
    SisteEksempel := '';
  Liste.Delete(I);
  if ForDb then
    SkrivEksempelListe(DbEksempelFil(Aktiv), 'Spørringer for ' + Aktiv.Navn + ' i Fbverktoy.', DbEksempler)
  else
    SkrivEksempler;
  FyllEksempler;
  SettStatus(sFEksempeletErSlettet);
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
  SqlMeny.Items[10].Enabled := KnappKjor.Enabled;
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
  Punkt(sMKlippUtCtrlX, KlippClick);
  Punkt(sMKopierCtrlC, KopierClick);
  Punkt(sMLimInnCtrlV, LimInnClick);
  Punkt('-', nil);
  Punkt(sMKommenterAvPaCtrl, KommenterClick);
  Punkt(sMBlokkommentarShiftAltA, BlokkClick);
  Punkt('-', nil);
  Punkt(sMKjorSQLEllerSkriptF9, KjorMenyClick);
  Punkt(sMKjorSetningenVedMarkorenCtrlEnter, KjorSetningClick);
  Punkt(sMVisPlanUtenAKjoreShiftF9, VisPlanClick);
  Punkt(sMKjorMedProfilerCtrlF9, ProfilerClick);
  SqlMeny.OnPopup := SqlMenyApnes;
  SqlTekst.PopupMenu := SqlMeny;
end;

procedure THovedForm.KobleTil(T: TTilkobling);
begin
  KobleFra;
  TabellNavnListe.Clear;
  GlemForslag;
  DB.DatabaseName := T.Sti;
  DB.Params.Clear;
  DB.Params.Add('user_name=' + T.Bruker);
  DB.Params.Add('password=' + T.Passord);
  DB.Params.Add('lc_ctype=' + T.Tegnsett);
  try
    DB.Connected := True;
    Aktiv := T;
    LesDbEksempler;
    ByggTre;
    SettStatus(Format(sFKobletTil, [T.Sti]));
  except
    on E: Exception do
    begin
      KobleFra;
      ShowMessage(E.Message);
      SettStatus(sFTilkoblingenFeilet);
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
  if (DbEksempler <> nil) and not (csDestroying in ComponentState) then
  begin
    DbEksempler.Clear;
    FyllEksempler;
  end;
  MetaTekst.Clear;
  if (DiagramVis <> nil) and not (csDestroying in ComponentState) then
  begin
    DiagramFor := nil;
    DiagramVis.Diagram.Tom;
    DiagramVis.Tilpass;
  end;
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


  { ikHjelp: hvitt spørsmålstegn i en blå sirkel }
  Ny;
  C.Brush.Color := Blaa;
  Penn(Marine);
  C.Ellipse(K(1), K(1), K(15), K(15));
  Tekst('?', 12, clWhite, False);
  Ferdig;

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
    Rot := NyNode(nil, sTServere, naServere, ikServere);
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
        LeggGruppe(DbNode, sTDomener,
          'select trim(rdb$field_name), rdb$field_type, coalesce(rdb$field_scale, 0) ' +
          'from rdb$fields ' +
          'where ' + BrukerObjekter + ' and rdb$field_name not starting with ''RDB$'' ' +
          'order by 1', eoDomain, ikDomene);
        LeggGruppe(DbNode, sTTabeller,
          'select trim(rdb$relation_name) from rdb$relations ' +
          'where ' + BrukerObjekter + ' and rdb$view_blr is null ' +
          'order by 1', eoTable, ikTabell);
        LeggGruppe(DbNode, sTViews,
          'select trim(rdb$relation_name) from rdb$relations ' +
          'where ' + BrukerObjekter + ' and rdb$view_blr is not null ' +
          'order by 1', eoView, ikView);
        LeggGruppe(DbNode, sTProsedyrer,
          'select trim(rdb$procedure_name) from rdb$procedures ' +
          'where ' + BrukerObjekter + ' and rdb$package_name is null ' +
          'order by 1', eoProcedure, ikProsedyre);
        LeggGruppe(DbNode, sTFunksjoner,
          'select trim(rdb$function_name) from rdb$functions ' +
          'where ' + BrukerObjekter + ' and rdb$package_name is null ' +
          'and rdb$legacy_flag is not null and rdb$legacy_flag = 0 ' +
          'order by 1', eoProcedure, ikFunksjon);
        LeggGruppe(DbNode, sTEksterneFunksjoner,
          'select trim(rdb$function_name) from rdb$functions ' +
          'where ' + BrukerObjekter + ' and rdb$package_name is null ' +
          'and rdb$legacy_flag = 1 ' +
          'order by 1', eoFunction, ikEkstern);
        LeggGruppe(DbNode, sTPakker,
          'select trim(rdb$package_name) from rdb$packages ' +
          'where ' + BrukerObjekter + ' order by 1', eoPackage, ikPakke);
        LeggGruppe(DbNode, sTGeneratorer,
          'select trim(rdb$generator_name) from rdb$generators ' +
          'where ' + BrukerObjekter + ' order by 1', eoGenerator, ikGenerator);
        LeggGruppe(DbNode, sTUnntak,
          'select trim(rdb$exception_name) from rdb$exceptions ' +
          'where ' + BrukerObjekter + ' order by 1', eoException, ikUnntak);
        LeggGruppe(DbNode, sTTriggere,
          'select trim(rdb$trigger_name) from rdb$triggers ' +
          'where ' + BrukerObjekter + ' order by 1', eoTrigger, ikTrigger);
        LeggGruppe(DbNode, sTIndekser,
          'select trim(rdb$index_name) from rdb$indices ' +
          'where ' + BrukerObjekter + ' order by 1', eoIndexes, ikIndeks);
        LeggGruppe(DbNode, sTRoller,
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
        { Objekter med innhold eller avhengigheter får en pil; innholdet hentes når den åpnes. }
        if Info.Extract in [eoTable, eoView, eoDomain, eoProcedure, eoFunction, eoTrigger, eoGenerator, eoException, eoPackage] then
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
      Tre.Items.AddChild(Node, sTIngen)
    else
    begin
      { Som i ibtool: Metadata nederst viser hele gruppen. }
      MetaNode := NyNode(Node, sMMetadata, naMetadata, ikMetadata);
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

procedure THovedForm.LeggTypeDetaljer(Forelder: TTreeNode; const T: TTypeInfo);
var
  Typ: string;
begin
  Typ := TypeTekst(T);
  Detalj(Forelder, Typ, ikType, sTDatatype, Typ);
  if HarTegnsett(T) and (T.Tegnsett <> '') then
    Detalj(Forelder, T.Tegnsett, ikTegnsett, sTTegnsettCharacterSet,
      'CHARACTER SET ' + T.Tegnsett);
  if HarTegnsett(T) and (T.Sortering <> '') and (T.Sortering <> T.Tegnsett) then
    Detalj(Forelder, T.Sortering, ikSortering, sTSorteringCollate, 'COLLATE ' + T.Sortering);
  if T.Standard <> '' then
    Detalj(Forelder, UtenOrd(EnLinje(T.Standard), 'DEFAULT'), ikStandard, sMStandardverdi,
      EnLinje(T.Standard));
  if T.IkkeNull then
    Detalj(Forelder, 'NOT NULL', ikIkkeNull, sTKanIkkeVaereTom, 'NOT NULL');
  if T.Sjekk <> '' then
    FlerLinjer(Forelder, UtenOrd(T.Sjekk, 'CHECK'), ikSjekk, sTCheck, T.Sjekk);
  if T.Beregnet <> '' then
    FlerLinjer(Forelder, T.Beregnet, ikBeregnet, sTBeregnetFeltComputedBy2,
      Format(sTCOMPUTEDBY, [T.Beregnet]));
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
    Felter := Detalj(Node, sTFelter, ikFelter, Format(sTFelteneI, [Tabell]));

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
            CNode := Detalj(Grupp(PrimGruppe, sMPrimaernokkel, ikPrimaerGruppe,
              sTPrimaernokkelPrimaryKey), Navn, ikIndeks, sMPrimaernokkel)
          else
            CNode := Detalj(Grupp(UnikGruppe, sTUnikeNokler, ikUnikGruppe,
              sTUnikeNoklerUnique), Navn, ikIndeks, sTUnikNokkel);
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
          CNode := Detalj(Grupp(FremGruppe, sTFremmednokler, ikFremmedGruppe,
            sTFremmednoklerForeignKey), Navn, ikReferanse, sTFremmednokkel);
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
        FeltUnder(CNode, Felt, Format(sTFremmednokkelTil3, [Tekst]));
        Detalj(TTreeNode(FeltNoder[FeltNoder.Count - 1]), '→ ' + Tekst, ikReferanse,
          Format(sTPekerTil, [Tekst]));
        Q.Next;
        if Q.Eof or (Q.FieldByName('NAVN').AsString <> Navn) then
        begin
          if Pos('ON UPDATE', Regel) > 0 then
            Detalj(CNode, Copy(Regel, Pos('ON UPDATE', Regel),
              Pos(' ON DELETE', Regel + ' ON DELETE') - Pos('ON UPDATE', Regel)), -1,
              sTHvaSomSkjerNarNokkelenEndres);
          if Pos('ON DELETE', Regel) > 0 then
            Detalj(CNode, Copy(Regel, Pos('ON DELETE', Regel), MaxInt), -1,
              sTHvaSomSkjerNarRadenDet);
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
        CNode := Detalj(Grupp(SjekkGruppe, sTChecks, ikSjekkGruppe, sTCheckBetingelser),
          Navn, ikSjekk, sTCheck,
          'ALTER TABLE ' + SqlNavn(Tabell) + ' ADD CONSTRAINT ' + SqlNavn(Navn) + ' ' + Kilde + ';');
        FlerLinjer(CNode, UtenOrd(Kilde, 'CHECK'), -1, sTCheck, TNodeInfo(CNode.Data).Definisjon);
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
          Beskr := Format(sTPrimaernokkel, [Beskr]);
        end
        else if UnikFelt.IndexOf(Felt) >= 0 then
        begin
          Merke := MerkeUnik;
          Beskr := Format(sTUnik, [Beskr]);
        end;
        if FremFelt.IndexOfName(Felt) >= 0 then
        begin
          Inc(Merke);
          Beskr := Format(sTFremmednokkelTil, [Beskr, FremFelt.Values[Felt]]);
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
          N := Detalj(FNode, Kilde, ikDomene, sTDomene, '');
          TNodeInfo(N.Data).Definisjon := Format(sTDomene3, [Kilde, TypeTekst(TI)]);
          LeggTypeDetaljer(N, TI);
          if Trim(Q.FieldByName('K_STANDARD').AsString) <> '' then
            Detalj(FNode, UtenOrd(EnLinje(Q.FieldByName('K_STANDARD').AsString), 'DEFAULT'),
              ikStandard, sTStandardverdiForFeltet, Def);
          if Q.FieldByName('K_IKKENULL').AsInteger = 1 then
            Detalj(FNode, 'NOT NULL', ikIkkeNull, sTKanIkkeVaereTom, Def);
          if Q.FieldByName('K_SORTERING').AsString <> '' then
            Detalj(FNode, Q.FieldByName('K_SORTERING').AsString, ikSortering,
              sTSorteringCollate, Def);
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
          Detalj(FNode, 'IDENTITY', ikBeregnet, sTTellerSomGirVerdienAutomatisk, Def);
        if FremFelt.IndexOfName(Felt) >= 0 then
          Detalj(FNode, '→ ' + FremFelt.Values[Felt], ikReferanse,
            Format(sTFremmednokkelTil2, [FremFelt.Values[Felt]]), Def);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if Felter.Count = 0 then
      Detalj(Felter, sTIngen, -1, '');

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
        Beskr := Format(sTPosisjon, [Beskr, Q.FieldByName('POS').AsString]);
        Tekst := Navn;
        if Q.FieldByName('INAKTIV').AsInteger = 1 then
        begin
          Tekst := Format(sTInaktiv, [Tekst]);
          Beskr := Format(sTInaktiv2, [Beskr]);
        end;
        if Handling in [1..3] then
          Nr := ikTriggerFor + Ord(Etter) * 3 + Handling - 1
        else
          Nr := ikTrigger;
        N := NyNode(Grupp(TrigGruppe, sTTriggere, ikTrigger, Format(sTTriggerePa, [Tabell])),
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
          Beskr := sTIndeks;
          if Q.FieldByName('UNIK').AsInteger = 1 then
          begin
            Def := Def + 'UNIQUE ';
            Beskr := Format(sTUnik, [Beskr]);
          end;
          if Q.FieldByName('SYNKENDE').AsInteger = 1 then
          begin
            Inc(Nr);
            Def := Def + 'DESCENDING ';
            Beskr := Format(sTSynkende, [Beskr]);
          end;
          Def := Def + 'INDEX ' + SqlNavn(Navn) + ' ON ' + SqlNavn(Tabell);
          Tekst := Navn;
          if Q.FieldByName('INAKTIV').AsInteger = 1 then
          begin
            Tekst := Format(sTInaktiv, [Tekst]);
            Beskr := Format(sTInaktiv2, [Beskr]);
          end;
          CNode := Detalj(Grupp(IndGruppe, sTIndekser, ikIndeks, Format(sTIndekserPa, [Tabell])),
            Tekst, Nr, Beskr);
          TNodeInfo(CNode.Data).Navn := Navn;
          Kilde := Trim(Q.FieldByName('UTTRYKK').AsString);
          if Kilde <> '' then
          begin
            TNodeInfo(CNode.Data).Definisjon := Def + ' COMPUTED BY ' + Kilde + ';';
            FlerLinjer(CNode, Kilde, ikBeregnet, sTIndeksPaUttrykk,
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
          FeltUnder(CNode, Felt, sTFeltIIndeksen);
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
      if Info.Extract in [eoTable, eoView, eoDomain] then
      begin
        if Info.Extract = eoDomain then
          LastDomene(Node, Info.Navn)
        else
          LastTabell(Node, Info.Navn);
        LeggAvhengigheter(Detalj(Node, sTAvhengigheter, ikReferanse,
          Format(sTHvemSomBrukerOgHvaDen, [Info.Navn])), Info);
      end
      else
        LeggAvhengigheter(Node, Info);
      Info.Lastet := True;
    except
      on E: Exception do
      begin
        Node.DeleteChildren;
        Tre.Items.AddChild(Node, Format(sTFeil, [EnLinje(E.Message)]));
      end;
    end;
    if Node.Count = 0 then
      Tre.Items.AddChild(Node, sTIngen);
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
  if not Q.Active then
    Exit;
  { I et resultat som kan redigeres, redigeres vanlige felter ved dobbeltklikk;
    blob-felter og felter som ikke kan endres, vises i feltvinduet. }
  if (RedigerTabell <> '') and (Rutenett.Columns[Kol].Field <> nil) and
     not Rutenett.Columns[Kol].Field.IsBlob and not Rutenett.Columns[Kol].Field.ReadOnly then
  begin
    Rutenett.EditorMode := True;
    Exit;
  end;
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
    SettStatus(Format(sFErTomtNULL, [F.FieldName]));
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
    V := Detalj(Forelder, Tekst, Ikon, Format(sTKlikkForASlaAvEller, [Bryter, Beskrivelse]));
    TNodeInfo(V.Data).Navn := Bryter;
    TNodeInfo(V.Data).Handling := hnValg;
  end;

begin
  Sys := Detalj(DbNode, sTSystem, ikSystem, sTStatistikkValideringBackupBrukereO);
  TNodeInfo(Sys.Data).Handling := hnSystem;

  N := Detalj(Sys, sTStatistikk, ikStatistikk,
    sTDobbeltklikkForAKjoreGstatMed);
  TNodeInfo(N.Data).Handling := hnStatistikk;
  Valg(N, sTDatasider, '-d', StatValg, sTFyllingsgradOgAntallSiderForHver);
  Valg(N, sTIndekssider, '-i', StatValg, sTDybdeNoklerOgFordelingForHver);
  Valg(N, sTPostversjoner, '-r', StatValg, sTGamleVersjonerAvPosteneSoppelSom);
  Valg(N, sTSystemtabeller, '-s', StatValg, sTTaMedFirebirdsEgneTabeller);
  Valg(N, sTBareHeader, '-h', StatValg, sTBareHodesidenTransaksjonerSidestor);

  N := Detalj(Sys, sTValidering, ikValgPa,
    sTDobbeltklikkForAKjoreGfixMed);
  TNodeInfo(N.Data).Handling := hnValidering;
  Valg(N, sTValider, '-v', ValValg, sTSjekkSideneOgStrukturenIDatabasen);
  Valg(N, sTFullt, '-full', ValValg, sTSjekkOgsaPosteneOgBlobeneSammen);
  Valg(N, sTBareLesIkkeRett, '-n', ValValg, sTValiderUtenARetteNoe);
  Valg(N, sTIgnorerSjekksum, '-ignore', ValValg, sTSeBortFraSjekksumfeilPaSidene);
  Valg(N, sTReparer, '-mend', ValValg, sTMerkerOdelagtePosterSaEnSikkerhets);
  Valg(N, sTSweep, '-sweep', ValValg, sTRyddBortGamlePostversjoner);
  Valg(N, sTLimboTransaksjoner, '-list', ValValg, sTVisToFaseTransaksjonerSomHenger);
  Valg(N, sTFjernSkygger, '-kill', ValValg, sTFjernReferanserTilSkyggefilerSomMa);

  N := Detalj(Sys, sTBackupOgRestore, ikSikkerhet,
    sTSikkerhetskopiMedGbakDobbeltklikkP);
  TNodeInfo(N.Data).Handling := hnSikkerhet;
  V := Detalj(N, sTBackup, ikSikkerhet,
    sTTaEnSikkerhetskopiFbkAvDatabasen);
  TNodeInfo(V.Data).Handling := hnBackup;
  V := Detalj(N, sTRestoreOverDenneDatabasen, ikSikkerhet,
    sTErstattInnholdetIDatabasenMedEn);
  TNodeInfo(V.Data).Handling := hnRestore;
  V := Detalj(N, sTRestoreSomNyDatabase, ikSikkerhet,
    sTGjenopprettEnSikkerhetskopiTilEnNy);
  TNodeInfo(V.Data).Handling := hnRestoreNy;

  N := Detalj(Sys, sTBrukere, ikBrukere, sTBrukernePaServerenHoyreklikkForNy);
  TNodeInfo(N.Data).Handling := hnBrukere;
  Tre.Items.AddChild(N, '...');

  N := Detalj(Sys, sFOvervaking2, ikStatistikk,
    sTHvemSomErKobletTilApne);
  TNodeInfo(N.Data).Handling := hnOvervaking;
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
    ShowMessage(Format(sFFantIkkeInstallerFirebirdVerktoyen, [Navn, Navn]));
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
      Tittel := Format(sFStatistikkFor, [T.Navn]);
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
      Tittel := Format(sFValideringAv, [T.Navn]);
      Liste := ValValg;
      if Har('-mend') then
      begin
        if MessageDlg(Format(sFReparerEndrerDatabasenOdelagtePost, [T.Navn]), mtWarning, [mbYes, mbNo], 0) <> mrYes then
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
        ShowMessage(sFSlaPaMinstEttAvValgene);
        Exit;
      end;
      DelSti(T.Sti, Vert, DbFil);
      if not ErLokal(Vert) and (Har('-v') or Har('-mend')) then
        Merk := sFMerkValideringGirSikrestSvarNar;
      if Har('-v') and not Har('-mend') then
        Merk := Format(sFGfixSkriverIngentingNarDenIkke, [Merk]);
    end;

    { Lokal fil: Fbverktoy har databasen åpen med innebygd Firebird, så vi kobler
      fra mens verktøyet kjører, og til igjen etterpå (som ved sikkerhetskopi). }
    DelSti(T.Sti, Vert, DbFil);
    Gjenkoble := (T = Aktiv) and DB.Connected and ErLokal(Vert);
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
          Beskr := Format(sTBruker, [Q.FieldByName('BRUKERPLUGIN').AsString]);
          if Q.FieldByName('ER_ADMIN').AsBoolean then
            Beskr := Format(sTAdministrator, [Beskr]);
          if not Q.FieldByName('AKTIV').AsBoolean then
            Beskr := Format(sTInaktiv2, [Beskr]);
          if Fullt <> '' then
            N := Detalj(Node, Navn + '  (' + Fullt + ')', ikBruker, Beskr)
          else
            N := Detalj(Node, Navn, ikBruker, Beskr);
          BInfo := TNodeInfo(N.Data);
          BInfo.Navn := Navn;
          BInfo.Handling := hnBruker;
          BInfo.Definisjon := Format(sTBrukerFornavnMellomnavnEtternavnPl, [Navn, Q.FieldByName('FORNAVN').AsString, Q.FieldByName('MELLOMNAVN').AsString, Q.FieldByName('ETTERNAVN').AsString, Q.FieldByName('BRUKERPLUGIN').AsString, BoolToStr(Q.FieldByName('ER_ADMIN').AsBoolean, sTJa, sTNei), BoolToStr(Q.FieldByName('AKTIV').AsBoolean, sTJa, sTNei)]);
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
        Tre.Items.AddChild(Node, Format(sTFeil, [EnLinje(E.Message)]));
      end;
    end;
    if Node.Count = 0 then
      Tre.Items.AddChild(Node, sTIngen);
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
      Dialog.Caption := sFNyBruker
    else
      Dialog.Caption := Format(sFEndreBruker, [Navn]);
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
      EPassord.TextHint := sFUendret;
      EPassord2.TextHint := sFUendret;
    end;
    CAdmin := TCheckBox.Create(Dialog);
    CAdmin.Parent := Dialog;
    CAdmin.Caption := sFAdministratorKanStyreBrukere;
    CAdmin.SetBounds(136, 220, 320, 24);
    CAktiv := TCheckBox.Create(Dialog);
    CAktiv.Parent := Dialog;
    CAktiv.Caption := sFAktivKanLoggeInn;
    CAktiv.SetBounds(136, 248, 320, 24);
    ENavn.Text := Navn;
    EFornavn.Text := Fornavn;
    EMellomnavn.Text := Mellomnavn;
    EEtternavn.Text := Etternavn;
    CAdmin.Checked := Admin;
    CAktiv.Checked := Aktiv;
    Ok := TButton.Create(Dialog);
    Ok.Parent := Dialog;
    Ok.Caption := sFOK;
    Ok.ModalResult := mrOk;
    Ok.Default := True;
    Ok.SetBounds(276, 290, 88, 28);
    Avbryt := TButton.Create(Dialog);
    Avbryt.Parent := Dialog;
    Avbryt.Caption := sFAvbryt;
    Avbryt.ModalResult := mrCancel;
    Avbryt.Cancel := True;
    Avbryt.SetBounds(372, 290, 88, 28);
    repeat
      Result := Dialog.ShowModal = mrOk;
      if not Result then
        Exit;
      if Trim(ENavn.Text) = '' then
        ShowMessage(sFSkrivEtBrukernavn)
      else if EPassord.Text <> EPassord2.Text then
        ShowMessage(sFPassordeneErIkkeLike)
      else if Ny and (EPassord.Text = '') then
        ShowMessage(sFEnNyBrukerMaHaEt)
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
    SettStatus(Format(sFBrukerenErLaget, [Navn]));
  except
    on E: Exception do
      ShowMessage(Format(sFKunneIkkeLageBrukeren, [E.Message]));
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
    if MessageDlg(sFDuEndrerPassordetTilBrukerenDu, mtWarning, [mbYes, mbNo], 0) <> mrYes then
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
    SettStatus(Format(sFBrukerenErEndret, [Navn]));
  except
    on E: Exception do
      ShowMessage(Format(sFKunneIkkeEndreBrukeren, [E.Message]));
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
    ShowMessage(sFSYSDBAKanIkkeSlettes);
    Exit;
  end;
  if SameText(Navn, DB.Params.Values['user_name']) then
  begin
    ShowMessage(Format(sFDuErKobletTilSomOg, [Navn]));
    Exit;
  end;
  if MessageDlg(Format(sFSletteBrukerenFraServerenBrukerenK, [Navn]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  try
    BrukerSql('drop user ' + SqlNavn(Navn));
    SettStatus(Format(sFBrukerenErSlettet, [Navn]));
  except
    on E: Exception do
      ShowMessage(Format(sFKunneIkkeSletteBrukeren, [E.Message]));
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
      if Info.Extract in [eoTable, eoView, eoDomain, eoProcedure, eoFunction, eoTrigger, eoGenerator, eoException, eoPackage] then
        LastDetaljer(Node);
    naDetalj:
      if Info.Handling = hnBrukere then
        LastBrukere(Node)
      else if Info.Handling = hnOvervaking then
        LastOvervaking(Node);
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
          MetaTekst.Lines.Add(sQIngenMetadata);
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
      MetaTekst.Lines.Add('/* ' + Format(sQSisteVerdi, [IntToStr(Verdi)]) + ' */');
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
      MetaTekst.Lines.Add(sQIngenMetadata);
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
        SettStatus(Format(sFMetadataFor, [LowerCase(Info.Navn)]));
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
  if Info.Handling = hnAvhengighet then
    GaTil(Tre.Selected)
  else if (Info.Art = naObjekt) and (Info.Extract = eoGenerator) then
  begin
    Sider.ActivePage := SideSQL;
    SqlTekst.Text := 'select gen_id(' + Sitat(Info.Navn) + ', 0) from rdb$database';
    KjorSQL;
  end
  else if (Info.Art = naObjekt) and (Info.Extract in [eoTable, eoView]) then
    VisData(Info.Navn)
  else if Info.Handling in [hnStatistikk, hnValidering] then
    KjorSystem(Tre.Selected)
  else if Info.Handling in [hnOvervaking, hnTilkoblingMon, hnTransaksjonMon, hnSporringMon] then
    { Dobbeltklikk i overvåkingen tar et nytt øyeblikksbilde. }
    OppdaterOvervaking(Tre.Selected)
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

{ --------------------------------------------------------------------------
  Skript: deling i setninger og kjøring som i isql.
  -------------------------------------------------------------------------- }

function RaderTekst(N: Integer): string;
begin
  if N = 1 then
    Result := sF1Rad
  else
    Result := Format(sFRader, [IntToStr(N)]);
end;

function UtenLedendeKommentarer(const Tekst: string): string;
var
  P: Integer;
begin
  Result := TrimLeft(Tekst);
  repeat
    if Copy(Result, 1, 2) = '--' then
    begin
      P := Pos(#10, Result);
      if P = 0 then
        Exit('');
      Result := TrimLeft(Copy(Result, P + 1, MaxInt));
    end
    else if Copy(Result, 1, 2) = '/*' then
    begin
      P := Pos('*/', Result);
      if P = 0 then
        Exit('');
      Result := TrimLeft(Copy(Result, P + 2, MaxInt));
    end
    else
      Exit;
  until False;
end;

function Ordet(const Tekst: string; Nr: Integer): string;
var
  I, N: Integer;
begin
  { Ord nummer Nr (fra 1), med små bokstaver. Skilles av blanke, ( og ;. }
  Result := '';
  I := 1;
  N := 0;
  while I <= Length(Tekst) do
  begin
    while (I <= Length(Tekst)) and (Tekst[I] in [' ', #9, #10, #13, '(', ';']) do
      Inc(I);
    Result := '';
    while (I <= Length(Tekst)) and not (Tekst[I] in [' ', #9, #10, #13, '(', ';']) do
    begin
      Result := Result + Tekst[I];
      Inc(I);
    end;
    Inc(N);
    if N = Nr then
      Exit(LowerCase(Result));
  end;
  Result := '';
end;

function ErDdl(const Kjerne: string): Boolean;
var
  O1, O2: string;
begin
  { Endringer i metadata. Som AUTODDL i isql lagres de med en gang, både i
    skript og når én setning kjøres. CREATE/DROP DATABASE regnes ikke med. }
  O1 := Ordet(Kjerne, 1);
  O2 := Ordet(Kjerne, 2);
  Result := (((O1 = 'create') or (O1 = 'alter') or (O1 = 'recreate') or (O1 = 'drop')) and
      (O2 <> 'database')) or
    (O1 = 'declare') or (O1 = 'grant') or (O1 = 'revoke') or (O1 = 'comment') or
    ((O1 = 'set') and ((O2 = 'generator') or (O2 = 'statistics')));
end;

function DelSkript(Linjer: TStrings; Fra, Til: TPoint; out HarSetTerm: Boolean): TSetninger;
var
  S, Term, NyTerm, Kjerne: string;
  LS: array of Integer;
  I, Slutt, Start, N, Y, Antall: Integer;
  Innhold: Boolean;
  C, Lukk: Char;
  R: TRegExpr;
  B: TStringBuilder;

  function Pkt(Idx: Integer): TPoint;
  var
    Lav, Hoy, Midt: Integer;
  begin
    Lav := 1;
    Hoy := N;
    while Lav < Hoy do
    begin
      Midt := (Lav + Hoy + 1) div 2;
      if LS[Midt] <= Idx then
        Lav := Midt
      else
        Hoy := Midt - 1;
    end;
    Result := Point(Idx - LS[Lav] + 1, Lav);
  end;

  function Indeks(P: TPoint): Integer;
  begin
    if P.Y > N then
      Result := Length(S) + 1
    else if P.Y < 1 then
      Result := 1
    else
      Result := Min(LS[P.Y] + P.X - 1, LS[P.Y + 1] - 1);
  end;

  procedure Legg(TilIdx, NesteIdx: Integer);
  var
    Ny: TSetning;
  begin
    if Innhold and (Start > 0) then
    begin
      Ny.Tekst := TrimRight(Copy(S, Start, TilIdx - Start));
      Ny.Start := Pkt(Start);
      Ny.Slutt := Pkt(NesteIdx);
      Ny.SetTerm := False;
      Kjerne := Trim(UtenLedendeKommentarer(Ny.Tekst));
      if R.Exec(Kjerne) then
      begin
        Ny.SetTerm := True;
        NyTerm := R.Match[1];
        HarSetTerm := True;
      end;
      if Antall = Length(Result) then
        SetLength(Result, Antall * 2 + 16);
      Result[Antall] := Ny;
      Inc(Antall);
      if Ny.SetTerm then
        Term := NyTerm;
    end;
    Start := 0;
    Innhold := False;
  end;

begin
  HarSetTerm := False;
  Result := nil;
  Antall := 0;
  N := Linjer.Count;
  if N = 0 then
    Exit;
  { Hele teksten i én streng med #10, og hvor hver linje begynner. }
  SetLength(LS, N + 2);
  B := TStringBuilder.Create;
  try
    for Y := 1 to N do
    begin
      LS[Y] := B.Length + 1;
      B.Append(Linjer[Y - 1]);
      B.Append(#10);
    end;
    S := B.ToString;
  finally
    B.Free;
  end;
  LS[N + 1] := Length(S) + 1;
  R := TRegExpr.Create('^SET\s+TERM\s+(\S+)$');
  try
    R.ModifierI := True;
    Term := ';';
    I := Indeks(Fra);
    Slutt := Min(Indeks(Til), Length(S) + 1);
    Start := 0;
    Innhold := False;
    while I < Slutt do
    begin
      C := S[I];
      if (Start = 0) and not (C in [' ', #9, #10, #13]) then
        Start := I;
      if (C = '-') and (I + 1 < Slutt) and (S[I + 1] = '-') then
      begin
        while (I < Slutt) and (S[I] <> #10) do
          Inc(I);
        Continue;
      end;
      if (C = '/') and (I + 1 < Slutt) and (S[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I < Slutt) and not ((S[I] = '*') and (I + 1 < Slutt) and (S[I + 1] = '/')) do
          Inc(I);
        Inc(I, 2);
        Continue;
      end;
      if (C in ['q', 'Q']) and (I + 2 < Slutt) and (S[I + 1] = '''') and
         ((I = 1) or not (S[I - 1] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$'])) then
      begin
        // q-tekst fra Firebird 3, som q'[...]': alt fram til sluttegnet og ' er tekst.
        case S[I + 2] of
          '(': Lukk := ')';
          '[': Lukk := ']';
          '{': Lukk := '}';
          '<': Lukk := '>';
        else
          Lukk := S[I + 2];
        end;
        Inc(I, 3);
        while (I + 1 < Slutt) and not ((S[I] = Lukk) and (S[I + 1] = '''')) do
          Inc(I);
        Inc(I, 2);
        Innhold := True;
        Continue;
      end;
      if C in ['''', '"'] then
      begin
        Inc(I);
        while I < Slutt do
          if S[I] = C then
          begin
            if (I + 1 < Slutt) and (S[I + 1] = C) then
              Inc(I, 2)
            else
              Break;
          end
          else
            Inc(I);
        Inc(I);
        Innhold := True;
        Continue;
      end;
      if (C = Term[1]) and (I + Length(Term) <= Slutt) and
         (Copy(S, I, Length(Term)) = Term) then
      begin
        Legg(I, I + Length(Term));
        Inc(I, Length(Term));
        Continue;
      end;
      if not (C in [' ', #9, #10, #13]) then
        Innhold := True;
      Inc(I);
    end;
    Legg(Slutt, Slutt);
  finally
    R.Free;
  end;
  SetLength(Result, Antall);
end;

{ --------------------------------------------------------------------------
  Plan og statistikk: tid, reads, fetches, tall per tabell og planen.
  -------------------------------------------------------------------------- }

function TallTekst(N: Int64): string;
var
  S: string;
  I: Integer;
begin
  { Tusenskille med mellomrom, som på norsk. }
  S := IntToStr(Abs(N));
  Result := '';
  for I := Length(S) downto 1 do
  begin
    Result := S[I] + Result;
    if ((Length(S) - I + 1) mod 3 = 0) and (I > 1) then
      Result := ' ' + Result;
  end;
  if N < 0 then
    Result := '-' + Result;
end;

function SekunderTekst(Ms: Int64): string;
begin
  if Ms < 1000 then
    Result := IntToStr(Ms) + ' ms'
  else
    Result := StringReplace(Format('%.2f', [Ms / 1000]), '.', ',', []) + ' s';
end;

procedure THovedForm.TaTabellTall(var Tall: TTabellTall);
var
  Info: TIBDatabaseInfo;
  K: Integer;
begin
  { Teller per tabell for denne tilkoblingen, siden den ble åpnet:
    lest med indeks, lest uten indeks, satt inn, endret og slettet. }
  for K := 0 to High(Tall) do
  begin
    if Tall[K] = nil then
      Tall[K] := TStringList.Create;
    Tall[K].Clear;
  end;
  Info := TIBDatabaseInfo.Create(nil);
  try
    Info.Database := DB;
    try
      Tall[0].Assign(Info.ReadIdxCount);
      Tall[1].Assign(Info.ReadSeqCount);
      Tall[2].Assign(Info.InsertCount);
      Tall[3].Assign(Info.UpdateCount);
      Tall[4].Assign(Info.DeleteCount);
      Tall[5].Values['R'] := IntToStr(Info.Reads);
      Tall[5].Values['W'] := IntToStr(Info.Writes);
      Tall[5].Values['F'] := IntToStr(Info.Fetches);
      Tall[5].Values['M'] := IntToStr(Info.CurrentMemory);
      Tall[5].Values['T'] := IntToStr(GetTickCount64);
    except
      { Ikke alle servere svarer på dette. Da blir det ingen tabelltall. }
    end;
  finally
    Info.Free;
  end;
end;

function TellereFra(const Foer, Etter: TTabellTall; var Stats: TPerfCounters): Boolean;
  function D(const N: string): Int64;
  begin
    Result := StrToInt64Def(Etter[5].Values[N], 0) - StrToInt64Def(Foer[5].Values[N], 0);
  end;
begin
  { Når IBX ikke har tall for setningen (insert, update, delete), brukes
    tilkoblingens egne tellere før og etter. }
  Result := (Foer[5] <> nil) and (Etter[5] <> nil) and (Etter[5].Values['F'] <> '');
  if not Result then
    Exit;
  Stats[psReads] := D('R');
  Stats[psWrites] := D('W');
  Stats[psFetches] := D('F');
  Stats[psDeltaMemory] := D('M');
  Stats[psRealTime] := D('T');
end;

procedure FriTabellTall(var Tall: TTabellTall);
var
  K: Integer;
begin
  for K := 0 to High(Tall) do
    FreeAndNil(Tall[K]);
end;

function THovedForm.TabellNavn(Id: Integer): string;
var
  Q2: TIBSQL;
begin
  if TabellNavnListe.IndexOfName(IntToStr(Id)) < 0 then
  begin
    TabellNavnListe.Clear;
    try
      Q2 := Sporring('select rdb$relation_id, trim(rdb$relation_name) from rdb$relations');
      try
        while not Q2.EOF do
        begin
          TabellNavnListe.Add(Q2.Fields[0].AsString + '=' + Q2.Fields[1].AsString);
          Q2.Next;
        end;
      finally
        Q2.Free;
      end;
    except
    end;
  end;
  Result := TabellNavnListe.Values[IntToStr(Id)];
  if Result = '' then
    Result := '(tabell ' + IntToStr(Id) + ')';
end;

function THovedForm.TabellRapport(const Foer, Etter: TTabellTall; const Sql: string;
  out FullScan: string): string;
var
  Id: TStringList;
  I, K, Nr: Integer;
  D: array[0..4] of Int64;
  Navn, Linje: string;
  Linjer, Navner: TStringList;
  SqlStor: string;
  Bredde: Integer;
begin
  { Forskjellen mellom før og etter, per tabell. Firebirds egne tabeller
    (RDB$ og MON$) tas bare med når spørringen nevner dem. }
  Result := '';
  FullScan := '';
  if (Etter[0] = nil) or (Foer[0] = nil) then
    Exit;
  SqlStor := UpperCase(Sql);
  Id := TStringList.Create;
  Linjer := TStringList.Create;
  Navner := TStringList.Create;
  try
    Id.Sorted := True;
    Id.Duplicates := dupIgnore;
    for K := 0 to 4 do
      for I := 0 to Etter[K].Count - 1 do
        Id.Add(Etter[K].Names[I]);
    for I := 0 to Id.Count - 1 do
    begin
      Nr := StrToIntDef(Id[I], -1);
      for K := 0 to 4 do
        D[K] := StrToInt64Def(Etter[K].Values[Id[I]], 0) - StrToInt64Def(Foer[K].Values[Id[I]], 0);
      if (D[0] = 0) and (D[1] = 0) and (D[2] = 0) and (D[3] = 0) and (D[4] = 0) then
        Continue;
      Navn := TabellNavn(Nr);
      if ((Copy(Navn, 1, 4) = 'RDB$') or (Copy(Navn, 1, 4) = 'MON$') or
          (Copy(Navn, 1, 4) = 'SEC$')) and (Pos(Navn, SqlStor) = 0) then
        Continue;
      Navner.Add(Navn);
      Linje := Format(' %12s %12s %9s %9s %9s', [TallTekst(D[0]), TallTekst(D[1]),
        TallTekst(D[2]), TallTekst(D[3]), TallTekst(D[4])]);
      if D[1] > 0 then
      begin
        Linje := Linje + sPlanLeserHele;
        if FullScan <> '' then
          FullScan := FullScan + ', ';
        FullScan := FullScan + Navn;
      end;
      Linjer.Add(Linje);
    end;
    { Navnekolonnen så bred som det lengste navnet. }
    Bredde := 6;
    for I := 0 to Navner.Count - 1 do
      Bredde := Max(Bredde, Length(Navner[I]));
    if Linjer.Count > 0 then
    begin
      Result := '  ' + Format('%-*s', [Bredde, sPlanTabell]) + Format(' %12s %12s %9s %9s %9s',
        [sPlanMedIndeks, sPlanUtenIndeks, sPlanInn, sPlanEndret, sPlanSlettet]) + LineEnding;
      for I := 0 to Linjer.Count - 1 do
        Result := Result + '  ' + Format('%-*s', [Bredde, Navner[I]]) + Linjer[I] + LineEnding;
    end;
  finally
    Navner.Free;
    Linjer.Free;
    Id.Free;
  end;
end;

function MerkPlan(const Plan: string): string;
var
  L: TStringList;
  I: Integer;
begin
  { «Full Scan» og «Natural» betyr at hele tabellen leses uten indeks. }
  L := TStringList.Create;
  try
    L.Text := Plan;
    for I := 0 to L.Count - 1 do
      if ((Pos('Full Scan', L[I]) > 0) and (Pos('Table ', L[I]) > 0)) or
       (Pos(' NATURAL', UpperCase(L[I])) > 0) then
        L[I] := L[I] + sPlanHeleTabellen;
    Result := L.Text;
  finally
    L.Free;
  end;
end;

procedure THovedForm.VisPlan(const Sql, Plan: string; Kjort: Boolean;
  const Stats: TPerfCounters; HarStats: Boolean; Rader: Integer; const Tabeller: string);
var
  L: TStringList;
  Kort: string;
begin
  L := TStringList.Create;
  try
    Kort := EnLinje(UtenLedendeKommentarer(Sql));
    if UTF8Length(Kort) > 200 then
      Kort := UTF8Copy(Kort, 1, 199) + '…';
    if Kjort then
      L.Add(Format(sPlanKjort, [FormatDateTime('hh:nn:ss', Now), Kort]))
    else
      L.Add(Format(sPlanBarePlan, [FormatDateTime('hh:nn:ss', Now), Kort]));
    L.Add('');
    if Kjort and HarStats then
    begin
      L.Add(Format(sPlanTid, [SekunderTekst(Stats[psRealTime])]));
      if Rader >= 0 then
        L.Add(Format(sPlanRader, [TallTekst(Rader)]));
      L.Add(Format(sPlanFetches, [TallTekst(Stats[psFetches])]));
      L.Add(Format(sPlanReads, [TallTekst(Stats[psReads])]));
      L.Add(Format(sPlanWrites, [TallTekst(Stats[psWrites])]));
      L.Add(Format(sPlanMinne, [TallTekst(Stats[psDeltaMemory] div 1024) + ' kB']));
      L.Add('');
    end;
    if Tabeller <> '' then
    begin
      L.Add(sPlanRaderPerTabell);
      L.Add(TrimRight(Tabeller));
      L.Add('');
    end;
    if Plan <> '' then
    begin
      L.Add('Plan:');
      L.Add(TrimRight(MerkPlan(Plan)));
    end
    else
      L.Add(sPlanIngen);
    PlanTekst.Lines.Text := L.Text;
  finally
    L.Free;
  end;
end;

function PlanFra(St: IStatement): string;
begin
  Result := '';
  if St = nil then
    Exit;
  try
    Result := Trim(St.GetPlan);
  except
    Result := '';
  end;
end;

function THovedForm.HentPlan(S: TIBSQL): string;
begin
  Result := PlanFra(S.Statement);
end;

procedure THovedForm.VisPlanUtenAKjore;
var
  Liste: TSetninger;
  Nr: Integer;
  Psql: Boolean;
  Sql: string;
  S: TIBSQL;
  Tom: TPerfCounters;
begin
  { Planen for setningen ved markøren (eller det merkede), uten å kjøre den. }
  if not DB.Connected then
  begin
    ShowMessage(sFIngenDatabaseErKobletTil);
    Exit;
  end;
  if SqlTekst.SelAvail then
    Sql := Trim(SqlTekst.SelText)
  else if SetningVedMarkor(Liste, Nr, Psql) and not Psql then
    Sql := Liste[Nr].Tekst
  else
    Sql := Trim(SqlTekst.Text);
  if (Sql <> '') and (Sql[Length(Sql)] = ';') then
    Delete(Sql, Length(Sql), 1);
  if Sql = '' then
    Exit;
  if not TR.Active then
    TR.StartTransaction;
  S := TIBSQL.Create(nil);
  try
    S.Database := DB;
    S.Transaction := TR;
    S.ParamCheck := False;
    S.SQL.Text := Sql;
    try
      S.Prepare;
      FillChar(Tom, SizeOf(Tom), 0);
      VisPlan(Sql, HentPlan(S), False, Tom, False, -1, '');
      Sider.ActivePage := SidePlan;
      SettStatus(sFPlanenVisesIPlanFanenSetningen);
    except
      on E: Exception do
        ShowMessage(E.Message);
    end;
  finally
    S.Free;
  end;
end;

procedure THovedForm.VisPlanClick(Sender: TObject);
begin
  VisPlanUtenAKjore;
end;

{ --------------------------------------------------------------------------
  Eksport av resultatet: utklippstavlen, CSV og INSERT-setninger.
  -------------------------------------------------------------------------- }

type
  TRutenettTilgang = class(TDBGrid);

function FeltVerdi(F: TField; Art: TEksportArt; out ErNull: Boolean): string;
var
  M: TMemoryStream;
  B: PByte;
  I: Integer;
  Desimal: Char;
begin
  { Verdien som tekst. For SQL er den ferdig sitert, for de andre ikke. }
  ErNull := F.IsNull;
  Result := '';
  if ErNull then
  begin
    if Art = eaSql then
      Result := 'NULL';
    Exit;
  end;
  if Art in [eaTekst, eaCsvNorsk] then
    Desimal := ','
  else
    Desimal := '.';
  case F.DataType of
    ftSmallint, ftInteger, ftWord, ftLargeint, ftAutoInc:
      Result := F.AsString;
    ftFloat, ftCurrency, ftBCD, ftFMTBcd:
      begin
        Result := F.AsString;
        if DefaultFormatSettings.ThousandSeparator <> DefaultFormatSettings.DecimalSeparator then
          Result := StringReplace(Result, DefaultFormatSettings.ThousandSeparator, '', [rfReplaceAll]);
        Result := StringReplace(Result, DefaultFormatSettings.DecimalSeparator, Desimal, []);
      end;
    ftBoolean:
      if F.AsBoolean then
        Result := 'true'
      else
        Result := 'false';
    ftDate:
      Result := FormatDateTime('yyyy-mm-dd', F.AsDateTime);
    ftTime:
      if FormatDateTime('zzz', F.AsDateTime) <> '000' then
        Result := FormatDateTime('hh:nn:ss.zzz', F.AsDateTime)
      else
        Result := FormatDateTime('hh:nn:ss', F.AsDateTime);
    ftDateTime, ftTimeStamp:
      if Frac(F.AsDateTime) = 0 then
        Result := FormatDateTime('yyyy-mm-dd', F.AsDateTime)
      else if FormatDateTime('zzz', F.AsDateTime) <> '000' then
        Result := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', F.AsDateTime)
      else
        Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', F.AsDateTime);
    ftBlob, ftGraphic, ftTypedBinary, ftBytes, ftVarBytes:
      begin
        { Binærdata: hex i SQL (ikke for store), ellers bare en merknad. }
        M := TMemoryStream.Create;
        try
          if F is TBlobField then
            TBlobField(F).SaveToStream(M);
          if (Art = eaSql) and (M.Size <= 16000) then
          begin
            Result := 'x''';
            B := M.Memory;
            for I := 0 to M.Size - 1 do
              Result := Result + IntToHex(B[I], 2);
            Result := Result + '''';
            Exit;
          end
          else if Art = eaSql then
            Exit('NULL /* ' + Format(sQBinarForStor, [IntToStr(M.Size)]) + ' */')
          else
            Result := Format(sQBinar, [IntToStr(M.Size)]);
        finally
          M.Free;
        end;
      end;
  else
    Result := F.AsString;
  end;
  if Art = eaSql then
  begin
    if not (F.DataType in [ftSmallint, ftInteger, ftWord, ftLargeint, ftAutoInc,
      ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftBoolean]) then
      Result := SqlStreng(Result);
  end
  else if Art = eaTekst then
  begin
    { En celle i regnearket: tabulator og linjeskift blir mellomrom. }
    Result := StringReplace(Result, #13#10, ' ', [rfReplaceAll]);
    for I := 1 to Length(Result) do
      if Result[I] in [#9, #10, #13] then
        Result[I] := ' ';
  end;
end;

function CsvFelt(const S: string; Skille: Char): string;
begin
  if (Pos(Skille, S) > 0) or (Pos('"', S) > 0) or (Pos(#10, S) > 0) or (Pos(#13, S) > 0) or
     ((S <> '') and ((S[1] = ' ') or (S[Length(S)] = ' '))) then
    Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"'
  else
    Result := S;
end;

function THovedForm.LagEksport(Art: TEksportArt; BareDenne: Boolean; const Tabell: string;
  out Antall: Integer): string;
var
  B: TStringBuilder;
  I: Integer;
  Merke: TBookmark;
  Skille, Ny: string;
  Null: Boolean;
  Kolonner: string;

  procedure Rad;
  var
    J: Integer;
    V: string;
  begin
    if Art = eaSql then
    begin
      B.Append('insert into ' + Tabell + ' (' + Kolonner + ') values (');
      for J := 0 to Q.Fields.Count - 1 do
      begin
        if J > 0 then
          B.Append(', ');
        B.Append(FeltVerdi(Q.Fields[J], Art, Null));
      end;
      B.Append(');' + LineEnding);
    end
    else
    begin
      for J := 0 to Q.Fields.Count - 1 do
      begin
        if J > 0 then
          B.Append(Skille);
        V := FeltVerdi(Q.Fields[J], Art, Null);
        if Art in [eaCsvNorsk, eaCsv] then
          V := CsvFelt(V, Skille[1]);
        B.Append(V);
      end;
      B.Append(Ny);
    end;
    Inc(Antall);
  end;

begin
  Antall := 0;
  Result := '';
  if not Q.Active then
    Exit;
  case Art of
    eaTekst: begin Skille := #9; Ny := LineEnding; end;
    eaCsvNorsk: begin Skille := ';'; Ny := #13#10; end;
    eaCsv: begin Skille := ','; Ny := #13#10; end;
    eaSql: begin Skille := ''; Ny := LineEnding; end;
  end;
  Kolonner := '';
  for I := 0 to Q.Fields.Count - 1 do
  begin
    if I > 0 then
      Kolonner := Kolonner + ', ';
    Kolonner := Kolonner + SqlNavn(Q.Fields[I].FieldName);
  end;
  B := TStringBuilder.Create;
  try
    { Overskrift: kolonnenavnene. }
    if Art = eaSql then
      B.Append('-- ' + Format(sQRaderFra, [IntToStr(Q.RecordCount), FormatDateTime('yyyy-mm-dd hh:nn', Now)]) + LineEnding)
    else if not BareDenne or (Art <> eaTekst) then
    begin
      for I := 0 to Q.Fields.Count - 1 do
      begin
        if I > 0 then
          B.Append(Skille);
        if Art = eaTekst then
          B.Append(Q.Fields[I].FieldName)
        else
          B.Append(CsvFelt(Q.Fields[I].FieldName, Skille[1]));
      end;
      B.Append(Ny);
    end;
    if BareDenne then
      Rad
    else
    begin
      Q.DisableControls;
      Merke := Q.GetBookmark;
      try
        Q.First;
        while not Q.EOF do
        begin
          Rad;
          Q.Next;
        end;
        Q.GotoBookmark(Merke);
      finally
        Q.FreeBookmark(Merke);
        Q.EnableControls;
      end;
    end;
    if Art = eaSql then
      B.Append('commit;' + LineEnding);
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

function THovedForm.ValgtFelt: TField;
begin
  Result := nil;
  if not Q.Active then
    Exit;
  if (ValgtKolonne <> '') then
    Result := Q.FindField(ValgtKolonne);
  if Result = nil then
    Result := Rutenett.SelectedField;
  if (Result = nil) and (Q.Fields.Count > 0) then
    Result := Q.Fields[0];
end;

procedure THovedForm.RutenettMus(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  C: TPoint;
  Kol: Integer;
begin
  { Husk kolonnen det ble klikket i. Høyreklikk velger også raden. }
  C := Rutenett.MouseCoord(X, Y);
  if C.Y < 1 then
    Exit;
  Kol := C.X;
  if dgIndicator in Rutenett.Options then
    Dec(Kol);
  if (Kol >= 0) and (Kol < Rutenett.Columns.Count) and (Rutenett.Columns[Kol].Field <> nil) then
    ValgtKolonne := Rutenett.Columns[Kol].Field.FieldName;
  { Row er skjult i TDBGrid, men nås via en avledet klasse i samme enhet. }
  if (Button = mbRight) and Q.Active and (C.Y <> TRutenettTilgang(Rutenett).Row) then
    Q.MoveBy(C.Y - TRutenettTilgang(Rutenett).Row);
end;

procedure THovedForm.RutenettMenyVises(Sender: TObject);
var
  I: Integer;
  Data: Boolean;
begin
  Data := Q.Active and not Q.IsEmpty;
  for I := 0 to RutenettMeny.Items.Count - 1 do
    if RutenettMeny.Items[I].Tag = 1 then
      RutenettMeny.Items[I].Enabled := Q.Active and (RedigerTabell <> '')
    else if RutenettMeny.Items[I].Tag = 2 then
      RutenettMeny.Items[I].Enabled := Data and (RedigerTabell <> '')
    else
      RutenettMeny.Items[I].Enabled := Data;
end;

procedure THovedForm.KopierCelleClick(Sender: TObject);
var
  F: TField;
  Null: Boolean;
begin
  F := ValgtFelt;
  if F = nil then
    Exit;
  Clipboard.AsText := FeltVerdi(F, eaTekst, Null);
  SettStatus(Format(sFKopiert, [F.FieldName]));
end;

procedure THovedForm.KopierRadClick(Sender: TObject);
var
  N: Integer;
begin
  Clipboard.AsText := LagEksport(eaTekst, True, '', N);
  SettStatus(sFKopiertRaden);
end;

procedure THovedForm.KopierAltClick(Sender: TObject);
var
  N: Integer;
begin
  Screen.Cursor := crHourGlass;
  try
    Clipboard.AsText := LagEksport(eaTekst, False, '', N);
  finally
    Screen.Cursor := crDefault;
  end;
  SettStatus(Format(sFKopiertMedOverskrifterLimInnI, [RaderTekst(N)]));
end;

function THovedForm.GjettTabell: string;
var
  R: TRegExpr;
begin
  { Første tabell etter FROM i spørringen, ellers ingenting. }
  Result := '';
  R := TRegExpr.Create('\bfrom\s+("[^"]+"|[A-Za-z_$][A-Za-z0-9_$]*)');
  try
    R.ModifierI := True;
    if R.Exec(UtenLedendeKommentarer(Q.SQL.Text)) then
      Result := R.Match[1];
  finally
    R.Free;
  end;
  if (Result <> '') and (Result[1] <> '"') then
    Result := UpperCase(Result);
end;

function THovedForm.SporTabell(out Tabell: string): Boolean;
begin
  Tabell := GjettTabell;
  if Tabell = '' then
    Tabell := 'TABELL';
  Result := InputQuery('INSERT-setninger', sFHvilkenTabellSkalRadeneSettesInn, Tabell);
  Tabell := Trim(Tabell);
  Result := Result and (Tabell <> '');
end;

procedure THovedForm.LagreEksport(Sql: Boolean);
var
  Dialog: TSaveDialog;
  Tabell, Tekst, Navn: string;
  Art: TEksportArt;
  N: Integer;
  F: TFileStream;
begin
  Tabell := '';
  if Sql and not SporTabell(Tabell) then
    Exit;
  Dialog := TSaveDialog.Create(Self);
  try
    Navn := GjettTabell;
    if Navn = '' then
      Navn := sQResultat;
    Navn := LowerCase(StringReplace(Navn, '"', '', [rfReplaceAll]));
    if Sql then
    begin
      Dialog.Title := sFLagreSomINSERTSetninger;
      Dialog.Filter := sFSQLSqlSqlAlleFiler;
      Dialog.DefaultExt := 'sql';
      Dialog.FileName := Navn + '.sql';
    end
    else
    begin
      Dialog.Title := sFLagreSomCSV;
      Dialog.Filter := sFCSVForNorskRegnearkSemikolonOg;
      Dialog.DefaultExt := 'csv';
      Dialog.FileName := Navn + '.csv';
    end;
    if SisteEksport <> '' then
      Dialog.InitialDir := SisteEksport
    else
      Dialog.InitialDir := GetUserDir;
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if not Dialog.Execute then
      Exit;
    if Sql then
      Art := eaSql
    else if Dialog.FilterIndex = 2 then
      Art := eaCsv
    else
      Art := eaCsvNorsk;
    Screen.Cursor := crHourGlass;
    try
      Tekst := LagEksport(Art, False, Tabell, N);
      F := TFileStream.Create(Dialog.FileName, fmCreate);
      try
        { CSV med BOM, så regneark skjønner at det er UTF-8. }
        if Art in [eaCsvNorsk, eaCsv] then
          F.WriteBuffer(PChar(#$EF#$BB#$BF)^, 3);
        if Tekst <> '' then
          F.WriteBuffer(Tekst[1], Length(Tekst));
      finally
        F.Free;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    SisteEksport := ExtractFilePath(Dialog.FileName);
    SettStatus(Format(sFLagretI2, [RaderTekst(N), Dialog.FileName]));
  finally
    Dialog.Free;
  end;
end;

procedure THovedForm.LagreCsvClick(Sender: TObject);
begin
  LagreEksport(False);
end;

procedure THovedForm.LagreInsertClick(Sender: TObject);
begin
  LagreEksport(True);
end;

procedure THovedForm.KopierSqlClick(Sender: TObject);
var
  Tabell: string;
  N: Integer;
begin
  if not SporTabell(Tabell) then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    Clipboard.AsText := LagEksport(eaSql, False, Tabell, N);
  finally
    Screen.Cursor := crDefault;
  end;
  SettStatus(Format(sFKopiertSomINSERTSetninger, [RaderTekst(N)]));
end;

procedure THovedForm.LagRutenettMeny;
  procedure Punkt(const Tittel: string; Hendelse: TNotifyEvent);
  var
    M: TMenuItem;
  begin
    M := TMenuItem.Create(RutenettMeny);
    M.Caption := Tittel;
    M.OnClick := Hendelse;
    RutenettMeny.Items.Add(M);
  end;
begin
  RutenettMeny := TPopupMenu.Create(Self);
  RutenettMeny.OnPopup := RutenettMenyVises;
  Punkt(sMKopierCellenCtrlC, KopierCelleClick);
  Punkt(sMKopierRaden, KopierRadClick);
  Punkt(sMKopierAltForRegnearkCtrlShiftC, KopierAltClick);
  Punkt('-', nil);
  Punkt(sMLagreSomCSV, LagreCsvClick);
  Punkt(sMLagreSomINSERTSetninger, LagreInsertClick);
  Punkt(sMKopierSomINSERTSetninger, KopierSqlClick);
  Punkt('-', nil);
  Punkt(sMNyRadInsert, NyRadClick);
  RutenettMeny.Items[RutenettMeny.Items.Count - 1].Tag := 1;
  Punkt(sMSlettRadenCtrlDelete, SlettRadClick);
  RutenettMeny.Items[RutenettMeny.Items.Count - 1].Tag := 2;
  Rutenett.PopupMenu := RutenettMeny;
end;

{ --------------------------------------------------------------------------
  Autofullføring i SQL-vinduet: Ctrl+Mellomrom, og av seg selv etter punktum.
  Elementene i listen er «NAVN», tab, art (f, t, n) og en beskrivelse.
  -------------------------------------------------------------------------- }

const
  Nokkelord: array[0..73] of string = (
    'select', 'from', 'where', 'join', 'left join', 'inner join', 'right join', 'full join',
    'cross join', 'on', 'group by', 'order by', 'having', 'distinct', 'first', 'skip', 'rows',
    'union', 'union all', 'as', 'and', 'or', 'not', 'null', 'is null', 'is not null', 'like',
    'containing', 'starting with', 'between', 'in', 'exists', 'case', 'when', 'then', 'else',
    'end', 'insert into', 'values', 'update', 'set', 'delete from', 'update or insert into',
    'merge into', 'returning', 'commit', 'rollback', 'execute block', 'execute procedure',
    'begin', 'declare variable', 'suspend', 'coalesce', 'cast', 'iif', 'nullif', 'count',
    'sum', 'avg', 'min', 'max', 'list', 'upper', 'lower', 'trim', 'substring', 'extract',
    'current_date', 'current_timestamp', 'gen_id', 'next value for', 'asc', 'desc', 'with');

function ErIdentTegn(C: Char): Boolean;
begin
  Result := C in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$'];
end;

procedure THovedForm.LastForslagsdata;
var
  Q2: TIBSQL;
  Tab: string;
  Felter: TStringList;
begin
  { Alle tabeller, views, prosedyrer, funksjoner og generatorer, og feltene
    med type. Lastes første gang og etter endringer i metadata. }
  if ForslagLastet or not DB.Connected then
    Exit;
  ForslagObjekter.Clear;
  ForslagFelter.Clear;
  try
    Q2 := Sporring('select trim(rdb$relation_name), iif(rdb$view_blr is null, ''tabell'', ''view''), ' +
      'coalesce(rdb$system_flag, 0) from rdb$relations ' +
      'union all select trim(rdb$procedure_name), ''prosedyre'', coalesce(rdb$system_flag, 0) ' +
      'from rdb$procedures where rdb$package_name is null ' +
      'union all select trim(rdb$function_name), ''funksjon'', coalesce(rdb$system_flag, 0) ' +
      'from rdb$functions where rdb$package_name is null ' +
      'union all select trim(rdb$generator_name), ''generator'', coalesce(rdb$system_flag, 0) ' +
      'from rdb$generators order by 3, 1');
    try
      while not Q2.EOF do
      begin
        { Firebirds egne objekter merkes, så de kommer etter dine egne. }
        if Q2.Fields[2].AsInteger <> 0 then
          ForslagObjekter.Add(Q2.Fields[0].AsString + #9 + 's' + #9 + Trim(Q2.Fields[1].AsString) + ', system')
        else
          ForslagObjekter.Add(Q2.Fields[0].AsString + #9 + 'o' + #9 + Trim(Q2.Fields[1].AsString));
        Q2.Next;
      end;
    finally
      Q2.Free;
    end;
    Q2 := Sporring('select trim(rf.rdb$relation_name) tabell, trim(rf.rdb$field_name) felt, ' +
      TypeFelter + 'from rdb$relation_fields rf ' +
      'join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' + TypeKobling +
      'order by 1, rf.rdb$field_position');
    try
      Tab := '';
      Felter := nil;
      while not Q2.EOF do
      begin
        if Q2.FieldByName('TABELL').AsString <> Tab then
        begin
          Tab := Q2.FieldByName('TABELL').AsString;
          Felter := TStringList.Create;
          ForslagFelter.AddObject(Tab, Felter);
        end;
        Felter.Add(Q2.FieldByName('FELT').AsString + #9 + 'f' + #9 + TypeTekst(LesType(Q2)));
        Q2.Next;
      end;
    finally
      Q2.Free;
    end;
    ForslagFelter.Sorted := True;
    ForslagLastet := True;
  except
    on E: Exception do
      SettStatus(Format(sFFantIkkeNavnTilForslagene, [EnLinje(E.Message)]));
  end;
end;

function THovedForm.FelterFor(const Tabell: string): TStringList;
var
  I: Integer;
begin
  Result := nil;
  I := ForslagFelter.IndexOf(Tabell);
  if I >= 0 then
    Result := TStringList(ForslagFelter.Objects[I]);
end;

function UtenSitat(const Navn: string): string;
begin
  { "Navn" blir Navn, navn uten anførselstegn blir NAVN, som Firebird lagrer dem. }
  if (Length(Navn) >= 2) and (Navn[1] = '"') then
    Result := StringReplace(Copy(Navn, 2, Length(Navn) - 2), '""', '"', [rfReplaceAll])
  else
    Result := UpperCase(Navn);
end;

procedure THovedForm.FinnTabellerISetning(Alias, Tabeller: TStringList);
var
  Liste: TSetninger;
  Nr, I, N: Integer;
  Psql, IFrom: Boolean;
  Tekst, T, Navn, Kalle: string;
  Ord: TStringList;
  C: Char;
const
  IkkeAlias = ',WHERE,JOIN,LEFT,RIGHT,INNER,OUTER,FULL,CROSS,ON,ORDER,GROUP,HAVING,SET,' +
    'VALUES,UNION,PLAN,ROWS,NATURAL,USING,FOR,WITH,RETURNING,AS,SELECT,FROM,INTO,DEFAULT,' +
    'MATCHING,LIMIT,FETCH,OFFSET,';
  SlutterFrom = ',WHERE,GROUP,ORDER,HAVING,UNION,PLAN,ROWS,SELECT,SET,VALUES,RETURNING,ON,';

  function ErNavn(const S: string): Boolean;
  begin
    Result := (S <> '') and ((S[1] = '"') or (S[1] in ['A'..'Z', 'a'..'z', '_', '$']));
  end;

begin
  { Tabellene i setningen markøren står i, og aliasene deres:
    from KUNDE k, join FAKTURA as f, update KUNDE k, insert into KUNDE,
    og from A a, B b. Leses ord for ord, uten tekst og kommentarer. }
  if SetningVedMarkor(Liste, Nr, Psql) and not Psql then
    Tekst := Liste[Nr].Tekst
  else
    Tekst := SqlTekst.Text;
  Ord := TStringList.Create;
  try
    I := 1;
    N := Length(Tekst);
    while I <= N do
    begin
      C := Tekst[I];
      if (C = '-') and (I < N) and (Tekst[I + 1] = '-') then
      begin
        while (I <= N) and (Tekst[I] <> #10) do
          Inc(I);
      end
      else if (C = '/') and (I < N) and (Tekst[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I < N) and not ((Tekst[I] = '*') and (Tekst[I + 1] = '/')) do
          Inc(I);
        Inc(I, 2);
      end
      else if C = '''' then
      begin
        Inc(I);
        while (I <= N) and (Tekst[I] <> '''') do
          Inc(I);
        Inc(I);
        Ord.Add('''');
      end
      else if C = '"' then
      begin
        T := '"';
        Inc(I);
        while (I <= N) and (Tekst[I] <> '"') do
        begin
          T := T + Tekst[I];
          Inc(I);
        end;
        Ord.Add(T + '"');
        Inc(I);
      end
      else if ErIdentTegn(C) then
      begin
        T := '';
        while (I <= N) and ErIdentTegn(Tekst[I]) do
        begin
          T := T + Tekst[I];
          Inc(I);
        end;
        Ord.Add(T);
      end
      else
      begin
        if not (C in [' ', #9, #10, #13]) then
          Ord.Add(C);
        Inc(I);
      end;
    end;
    IFrom := False;
    for I := 0 to Ord.Count - 2 do
    begin
      T := UpperCase(Ord[I]);
      if Pos(',' + T + ',', SlutterFrom) > 0 then
        IFrom := False;
      if (T = 'FROM') or (T = 'JOIN') or (T = 'UPDATE') or (T = 'INTO') or ((T = ',') and IFrom) then
      begin
        if T = 'FROM' then
          IFrom := True;
        if not ErNavn(Ord[I + 1]) then
          Continue;
        Navn := UtenSitat(Ord[I + 1]);
        if FelterFor(Navn) = nil then
          Continue;
        if Tabeller.IndexOf(Navn) < 0 then
          Tabeller.Add(Navn);
        Alias.Values[Navn] := Navn;
        Kalle := '';
        if I + 2 < Ord.Count then
        begin
          Kalle := Ord[I + 2];
          if (UpperCase(Kalle) = 'AS') and (I + 3 < Ord.Count) then
            Kalle := Ord[I + 3];
        end;
        if ErNavn(Kalle) and (Pos(',' + UpperCase(Kalle) + ',', IkkeAlias) = 0) then
          Alias.Values[UtenSitat(Kalle)] := Navn;
      end;
    end;
  finally
    Ord.Free;
  end;
end;

procedure THovedForm.FyllForslag(Sender: TObject);
var
  Linje, Foran, Kval, Tab, Navn: string;
  P, I, J: Integer;
  Alias, Tabeller, Felter: TStringList;
begin
  LastForslagsdata;
  ForslagAlle.Clear;
  Linje := SqlTekst.LineText;
  P := SqlTekst.LogicalCaretXY.X - 1;
  if P > Length(Linje) then
    P := Length(Linje);
  Foran := Copy(Linje, 1, P);
  { Hopp over det som er skrevet av navnet, og se om det står et punktum foran. }
  I := Length(Foran);
  while (I > 0) and (ErIdentTegn(Foran[I]) or (Foran[I] = '"')) do
    Dec(I);
  Kval := '';
  if (I > 0) and (Foran[I] = '.') then
  begin
    J := I - 1;
    if (J > 0) and (Foran[J] = '"') then
    begin
      Dec(J);
      while (J > 0) and (Foran[J] <> '"') do
        Dec(J);
      Kval := Copy(Foran, J, I - J);
    end
    else
    begin
      while (J > 0) and ErIdentTegn(Foran[J]) do
        Dec(J);
      Kval := Copy(Foran, J + 1, I - J - 1);
    end;
  end;
  { Små bokstaver hvis du skriver med små: ser på navnet foran punktum eller første ord. }
  if Kval <> '' then
    ForslagSmaa := (Kval[1] <> '"') and (Kval = LowerCase(Kval))
  else
    ForslagSmaa := ForsteOrd(UtenLedendeKommentarer(SqlTekst.Text)) =
      LowerCase(ForsteOrd(UtenLedendeKommentarer(SqlTekst.Text)));
  Alias := TStringList.Create;
  Tabeller := TStringList.Create;
  try
    FinnTabellerISetning(Alias, Tabeller);
    if Kval <> '' then
    begin
      { Etter «alias.»: bare feltene i den tabellen. }
      Tab := Alias.Values[UtenSitat(Kval)];
      if Tab = '' then
        Tab := UtenSitat(Kval);
      Felter := FelterFor(Tab);
      if Felter <> nil then
        for J := 0 to Felter.Count - 1 do
          ForslagAlle.Add(Felter[J]);
    end
    else
    begin
      for I := 0 to Tabeller.Count - 1 do
      begin
        Felter := FelterFor(Tabeller[I]);
        if Felter <> nil then
          for J := 0 to Felter.Count - 1 do
            ForslagAlle.Add(StringReplace(Felter[J], #9'f'#9, #9'f'#9 + Tabeller[I] + ', ', []));
      end;
      for I := 0 to ForslagObjekter.Count - 1 do
        if Pos(#9'o'#9, ForslagObjekter[I]) > 0 then
          ForslagAlle.Add(ForslagObjekter[I]);
      for I := 0 to High(Nokkelord) do
        ForslagAlle.Add(Nokkelord[I] + #9 + 'n' + #9 + sQNokkelord);
      for I := 0 to ForslagObjekter.Count - 1 do
        if Pos(#9's'#9, ForslagObjekter[I]) > 0 then
          ForslagAlle.Add(ForslagObjekter[I]);
    end;
  finally
    Alias.Free;
    Tabeller.Free;
  end;
  Navn := '';
  FiltrerForslag(Navn);
end;

procedure THovedForm.FiltrerForslag(var Valgt: string);
var
  Start, Navn: string;
  I: Integer;
begin
  Start := Fullforing.CurrentString;
  if (Start <> '') and (Start[1] = '"') then
    Delete(Start, 1, 1);
  Fullforing.ItemList.BeginUpdate;
  try
    Fullforing.ItemList.Clear;
    for I := 0 to ForslagAlle.Count - 1 do
    begin
      Navn := Copy(ForslagAlle[I], 1, Pos(#9, ForslagAlle[I]) - 1);
      if (Start = '') or (CompareText(Copy(Navn, 1, Length(Start)), Start) = 0) then
        Fullforing.ItemList.Add(ForslagAlle[I]);
    end;
  finally
    Fullforing.ItemList.EndUpdate;
  end;
end;

procedure THovedForm.ForslagSok(var APosition: Integer);
var
  S: string;
begin
  S := '';
  FiltrerForslag(S);
  if Fullforing.ItemList.Count > 0 then
    APosition := 0
  else
    APosition := -1;
end;

procedure THovedForm.ForslagValgt(var Value: string; SourceValue: string;
  var SourceStart, SourceEnd: TPoint; KeyChar: TUTF8Char; Shift: TShiftState);
var
  Navn, Art, Linje: string;
  Smaa: Boolean;
begin
  Navn := Copy(Value, 1, Pos(#9, Value) - 1);
  Art := Copy(Value, Pos(#9, Value) + 1, 1);
  if SourceValue <> '' then
    Smaa := SourceValue = LowerCase(SourceValue)
  else
    Smaa := ForslagSmaa;
  if Art = 'n' then
  begin
    if Smaa then
      Value := Navn
    else
      Value := UpperCase(Navn);
  end
  else
  begin
    Value := SqlNavn(Navn);
    if Smaa and (Value[1] <> '"') then
      Value := LowerCase(Value);
  end;
  { Et anførselstegn som allerede er skrevet foran, erstattes. }
  Linje := SqlTekst.Lines[SourceStart.Y - 1];
  if (SourceStart.X > 1) and (SourceStart.X - 1 <= Length(Linje)) and
     (Linje[SourceStart.X - 1] = '"') and (Value[1] = '"') then
    Dec(SourceStart.X);
end;

function THovedForm.ForslagTegn(const AKey: string; ACanvas: TCanvas; X, Y: Integer;
  Selected: Boolean; Index: Integer): Boolean;
var
  Navn, Beskrivelse: string;
  P: Integer;
begin
  { Navnet til venstre, art og type i grått til høyre. }
  P := Pos(#9, AKey);
  Navn := Copy(AKey, 1, P - 1);
  Beskrivelse := Copy(AKey, P + 3, MaxInt);
  ACanvas.TextOut(X + 2, Y, Navn);
  if not Selected then
    ACanvas.Font.Color := clGrayText;
  ACanvas.TextOut(X + Max(ACanvas.TextWidth(Navn) + 16, 230), Y, Beskrivelse);
  Result := True;
end;

procedure THovedForm.ForslagEtterPunktum(Data: PtrInt);
var
  P: TPoint;
begin
  if not SqlTekst.Focused or not DB.Connected or Fullforing.IsActive then
    Exit;
  FyllForslag(nil);
  { Bare når navnet foran punktum er en tabell eller et alias med felter. }
  if ForslagAlle.Count = 0 then
    Exit;
  P := SqlTekst.ClientToScreen(Point(SqlTekst.CaretXPix, SqlTekst.CaretYPix + SqlTekst.LineHeight + 1));
  Fullforing.Execute('', P.X, P.Y);
end;

procedure THovedForm.SqlKommando(Sender: TObject; var Command: TSynEditorCommand;
  var AChar: TUTF8Char; Data: Pointer);
var
  Linje: string;
  X: Integer;
begin
  if (Command = ecChar) and (AChar = '.') then
  begin
    { Ikke etter et tall, som 1.5. }
    Linje := SqlTekst.LineText;
    X := SqlTekst.LogicalCaretXY.X - 2;
    if (X >= 1) and (X <= Length(Linje)) and (ErIdentTegn(Linje[X]) or (Linje[X] = '"')) and
       not (Linje[X] in ['0'..'9']) then
      Application.QueueAsyncCall(ForslagEtterPunktum, 0);
  end;
end;

procedure THovedForm.GlemForslag;
begin
  ForslagLastet := False;
end;

procedure THovedForm.LagFullforing;
begin
  ForslagAlle := TStringList.Create;
  ForslagObjekter := TStringList.Create;
  ForslagFelter := TStringList.Create;
  ForslagFelter.OwnsObjects := True;
  Fullforing := TSynCompletion.Create(Self);
  Fullforing.Editor := SqlTekst;
  Fullforing.ShortCut := Menus.ShortCut(VK_SPACE, [ssCtrl]);
  Fullforing.EndOfTokenChr := '()[].,;=<>+-*/|:''';
  Fullforing.Width := 560;
  Fullforing.LinesInWindow := 14;
  Fullforing.OnExecute := FyllForslag;
  Fullforing.OnSearchPosition := ForslagSok;
  Fullforing.OnCodeCompletion := ForslagValgt;
  Fullforing.OnPaintItem := ForslagTegn;
  SqlTekst.RegisterCommandHandler(SqlKommandoHandler, nil, [hcfPostExec]);
end;

procedure THovedForm.SqlKommandoHandler(Sender: TObject; AfterProcessing: Boolean;
  var Handled: Boolean; var Command: TSynEditorCommand; var AChar: TUTF8Char;
  Data: Pointer; HandlerData: Pointer);
begin
  if AfterProcessing then
    SqlKommando(Sender, Command, AChar, Data);
end;

{ --------------------------------------------------------------------------
  Avhengigheter: «Brukes av» og «Bruker» under objektene i treet.
  -------------------------------------------------------------------------- }

procedure THovedForm.LeggAvhengighet(Forelder: TTreeNode; const Navn: string; Typ: Integer;
  const Felter, Beregnet, Sjekk, SjekkTabell: string; Legacy, ErView: Boolean);
var
  N: TTreeNode;
  B: TNodeInfo;
  Tekst, Beskr: string;
  Ext: TExtractObjectTypes;
  Ikon: Integer;
  Objekt: Boolean;
begin
  Objekt := True;
  Ext := eoTable;
  Ikon := ikTabell;
  Beskr := '';
  case Typ of
    0, 1:
      if ErView or (Typ = 1) then
      begin
        Ext := eoView;
        Ikon := ikView;
        Beskr := sTView;
      end
      else
        Beskr := sTTabell;
    2:
      if Sjekk <> '' then
      begin
        { Sjekker lagres som systemtriggere: vis sjekken og tabellen i stedet. }
        Objekt := False;
        Ikon := ikSjekk;
        Tekst := Format(sTSjekkPa, [Sjekk, SjekkTabell]);
        Beskr := Format(sTSjekkCheckPaTabellen, [SjekkTabell]);
      end
      else
      begin
        Ext := eoTrigger;
        Ikon := ikTrigger;
        Beskr := sTTrigger;
      end;
    3:
      begin
        Objekt := False;
        Ikon := ikBeregnet;
        Tekst := Format(sTBeregnetFelt, [Beregnet]);
        Beskr := sTBeregnetFeltComputedBy;
      end;
    4, 9:
      begin
        Ext := eoDomain;
        Ikon := ikType;
        Beskr := sTDomene2;
      end;
    5:
      begin
        Ext := eoProcedure;
        Ikon := ikProsedyre;
        Beskr := sTProsedyre;
      end;
    6, 10:
      begin
        Objekt := False;
        Ikon := ikIndeksStig;
        Tekst := Format(sTIndeks2, [Navn]);
        Beskr := sTIndeksMedUttrykk;
      end;
    7:
      begin
        Ext := eoException;
        Ikon := ikUnntak;
        Beskr := sTUnntak2;
      end;
    14:
      begin
        Ext := eoGenerator;
        Ikon := ikGenerator;
        Beskr := sTGenerator;
      end;
    15:
      if Legacy then
      begin
        Ext := eoFunction;
        Ikon := ikEkstern;
        Beskr := sTEksternFunksjonUDF;
      end
      else
      begin
        Ext := eoProcedure;
        Ikon := ikFunksjon;
        Beskr := sTFunksjon;
      end;
    18, 19:
      begin
        Ext := eoPackage;
        Ikon := ikPakke;
        Beskr := sTPakke;
      end;
  else
    Exit;
  end;
  if Objekt then
    Tekst := Navn;
  if Felter <> '' then
  begin
    if UTF8Length(Felter) > 70 then
      Tekst := Tekst + '   (' + UTF8Copy(Felter, 1, 69) + '…)'
    else
      Tekst := Tekst + '   (' + Felter + ')';
    Beskr := Format(sTFelter2, [Beskr, Felter]);
  end;
  if Objekt then
  begin
    { Et vanlig objekt: metadata ved klikk. }
    N := NyNode(Forelder, Tekst, naObjekt, Ikon);
    B := TNodeInfo(N.Data);
    B.Extract := Ext;
    B.Navn := Navn;
    B.Beskrivelse := Format(sTDobbeltklikkForAGaTilI, [Beskr, Navn]);
    { Ingen pil her: avhengigheter går ofte i ring (A bruker B, B brukes av A),
      og da ville «fold ut alt» aldri bli ferdig. Dobbeltklikk hopper i stedet. }
    B.Handling := hnAvhengighet;
  end
  else
    Detalj(Forelder, Tekst, Ikon, Beskr);
end;

{ --------------------------------------------------------------------------
  SQL-forslag i høyreklikkmenyen i treet. Forslaget legges nederst i
  SQL-vinduet, og det første du bør fylle inn er markert. Ingenting kjøres.
  I malene markerer ¤…¤ det som skal være valgt etterpå.
  -------------------------------------------------------------------------- }

function AvhengighetOrd(Typ: Integer): string;
begin
  case Typ of
    0: Result := sTTabell;
    1: Result := sTView;
    2: Result := sTTrigger;
    3: Result := sQAvhBeregnetFelt;
    4: Result := sTDomene2;
    5: Result := sTProsedyre;
    6: Result := sQAvhIndeks;
    7: Result := sTUnntak2;
    14: Result := sTGenerator;
    15: Result := sTFunksjon;
    18, 19: Result := sTPakke;
  else
    Result := sQObjekt;
  end;
end;

function KommentarLinjer(const Forspann: string; Navn: TStrings): string;
var
  Linje: string;
  I: Integer;
begin
  { «-- Forspann: a, b, c», brutt før 100 tegn. }
  Result := '';
  if Navn.Count = 0 then
    Exit;
  Linje := '-- ' + Forspann + ': ';
  for I := 0 to Navn.Count - 1 do
  begin
    if (I > 0) and (UTF8Length(Linje) + UTF8Length(Navn[I]) > 98) then
    begin
      Result := Result + TrimRight(Linje) + LineEnding;
      Linje := '--   ';
    end;
    Linje := Linje + Navn[I];
    if I < Navn.Count - 1 then
      Linje := Linje + ', ';
  end;
  Result := Result + Linje + LineEnding;
end;

function THovedForm.BrukesAvKommentar(const Navn, Typer, Felt: string): string;
var
  Q2: TIBSQL;
  Liste: TStringList;
  Sql: string;
begin
  { Hvem som bruker objektet (eller feltet), som kommentarlinjer. }
  Result := '';
  Sql := 'select trim(rdb$dependent_name), rdb$dependent_type, ' +
    'max(trim(t.rdb$relation_name)) from rdb$dependencies d ' +
    'left join rdb$check_constraints cc on d.rdb$dependent_type = 2 and cc.rdb$trigger_name = d.rdb$dependent_name ' +
    'left join rdb$triggers t on cc.rdb$trigger_name is not null and t.rdb$trigger_name = d.rdb$dependent_name ' +
    'where d.rdb$depended_on_name = ' + SqlStreng(Navn) +
    ' and d.rdb$depended_on_type in (' + Typer + ') and d.rdb$dependent_type not in (11, 17)';
  if Felt <> '' then
    Sql := Sql + ' and d.rdb$field_name = ' + SqlStreng(Felt);
  Sql := Sql + ' and d.rdb$dependent_name <> d.rdb$depended_on_name group by 1, 2 order by 2, 1';
  Liste := TStringList.Create;
  try
    try
      Q2 := Sporring(Sql);
      try
        while not Q2.EOF do
        begin
          if Q2.Fields[2].AsString <> '' then
            Liste.Add(Format(sQSjekkPa, [Q2.Fields[2].AsString]))
          else
            Liste.Add(AvhengighetOrd(Q2.Fields[1].AsInteger) + ' ' + Q2.Fields[0].AsString);
          Q2.Next;
        end;
      finally
        Q2.Free;
      end;
    except
      on E: Exception do
        Liste.Add(Format(sQKunneIkkeLeseAvh, [EnLinje(E.Message)]));
    end;
    if Felt <> '' then
      Result := KommentarLinjer(Format(sQBrukesAv, [Felt]), Liste)
    else
      Result := KommentarLinjer(Format(sQBrukesAv, [Navn]), Liste);
  finally
    Liste.Free;
  end;
end;

function THovedForm.ListeFraSql(const Sql: string): TStringList;
var
  Q2: TIBSQL;
begin
  Result := TStringList.Create;
  try
    Q2 := Sporring(Sql);
    try
      while not Q2.EOF do
      begin
        Result.Add(Q2.Fields[0].AsString);
        Q2.Next;
      end;
    finally
      Q2.Free;
    end;
  except
    { Et forslag skal ikke stoppe fordi en hjelpeliste ikke kunne leses. }
  end;
end;

function THovedForm.EnVerdi(const Sql: string): string;
var
  Q2: TIBSQL;
begin
  Result := '';
  try
    Q2 := Sporring(Sql);
    try
      if not Q2.EOF then
        Result := Q2.Fields[0].AsString;
    finally
      Q2.Free;
    end;
  except
    Result := '';
  end;
end;

function THovedForm.KildeSomEndring(Ext: TExtractObjectTypes; const Navn: string): string;
var
  Linjer: TStringList;
  I, Start: Integer;
  L, U, Ut: string;
  Psql: Boolean;
begin
  { Henter definisjonen fra metadata og gjør CREATE om til CREATE OR ALTER. }
  Result := '';
  Extract.Items.Clear;
  Extract.ExtractObject(Ext, Navn, []);
  Linjer := TStringList.Create;
  try
    Linjer.Assign(Extract.Items);
    Linjer.Text := Linjer.Text;
    Start := -1;
    for I := 0 to Linjer.Count - 1 do
    begin
      U := UpperCase(TrimLeft(Linjer[I]));
      if (Pos('CREATE ', U) = 1) or (Pos('ALTER PROCEDURE', U) = 1) or (Pos('ALTER TRIGGER', U) = 1) then
      begin
        Start := I;
        Break;
      end;
    end;
    if Start < 0 then
      Exit;
    Psql := Ext in [eoProcedure, eoTrigger, eoFunction, eoPackage];
    Ut := '';
    for I := Start to Linjer.Count - 1 do
    begin
      L := Linjer[I];
      U := UpperCase(Trim(L));
      if (U = 'SET TERM ; ^') or (U = 'SET TERM ;^') or (Pos('COMMIT WORK', U) = 1) then
        Break;
      if (U = 'SET TERM ^ ;') or (U = 'SET TERM ^;') then
        Continue;
      if I = Start then
      begin
        { Første linje: CREATE … eller ALTER … blir CREATE OR ALTER … }
        U := UpperCase(TrimLeft(L));
        if Pos('CREATE OR ALTER ', U) = 1 then
          L := 'create or alter ' + Copy(TrimLeft(L), 17, MaxInt)
        else if Pos('CREATE ', U) = 1 then
          L := 'create or alter ' + Copy(TrimLeft(L), 8, MaxInt)
        else if Pos('ALTER ', U) = 1 then
          L := 'create or alter ' + Copy(TrimLeft(L), 7, MaxInt);
      end;
      Ut := Ut + L + LineEnding;
      { Et view slutter ved første semikolon på slutten av en linje. }
      if (not Psql) and (Length(TrimRight(L)) > 0) and (TrimRight(L)[Length(TrimRight(L))] = ';') then
        Break;
    end;
    Ut := TrimRight(Ut);
    if Psql then
    begin
      if (Ut <> '') and (Ut[Length(Ut)] <> '^') then
        Ut := Ut + '^';
      Result := 'set term ^ ;' + LineEnding + Ut + LineEnding + 'set term ; ^' + LineEnding;
    end
    else
      Result := Ut + LineEnding;
  finally
    Linjer.Free;
  end;
end;

function THovedForm.ObjektNode(Node: TTreeNode): TNodeInfo;
begin
  { Objektet (tabell, view, …) som noden står under, eller noden selv. }
  Result := nil;
  while Node <> nil do
  begin
    if (Node.Data <> nil) and (TNodeInfo(Node.Data).Art = naObjekt) then
    begin
      Result := TNodeInfo(Node.Data);
      Exit;
    end;
    Node := Node.Parent;
  end;
end;

function THovedForm.ErFeltNode(Node: TTreeNode): Boolean;
var
  O: TNodeInfo;
begin
  Result := False;
  if (Node = nil) or (Node.Data = nil) or (Node.Parent = nil) or (Node.Parent.Data = nil) then
    Exit;
  if (TNodeInfo(Node.Data).Art <> naDetalj) or (TNodeInfo(Node.Parent.Data).Ikon <> ikFelter) then
    Exit;
  if Node.Text = sTIngen then
    Exit;
  O := ObjektNode(Node);
  Result := (O <> nil) and (O.Extract = eoTable) and (O.Handling <> hnAvhengighet);
end;

function THovedForm.ErIndeksNode(Node: TTreeNode): Boolean;
begin
  Result := (Node <> nil) and (Node.Data <> nil) and (Node.Parent <> nil) and
    (Node.Parent.Data <> nil) and (TNodeInfo(Node.Data).Art = naDetalj) and
    (TNodeInfo(Node.Parent.Data).Ikon = ikIndeks) and (Node.Parent.Text = sTIndekser);
end;

function THovedForm.LagForslag(Art: TForslag; Node: TTreeNode): string;
var
  Info, O: TNodeInfo;
  T, Tn, F, Fn, Typ, S, Pk, Ny: string;
  Felter, Liste: TStringList;
  I, Antall: Integer;
  Q2: TIBSQL;
  Verdi: Int64;

  function FeltNavn(const Linje: string): string;
  begin
    Result := Copy(Linje, 1, Pos(#9, Linje) - 1);
  end;

  function FeltType(const Linje: string): string;
  begin
    Result := Copy(Linje, Pos(#9, Linje) + 3, MaxInt);
  end;

  function Kommaliste(L: TStrings; Kvoter: Boolean): string;
  var
    J: Integer;
  begin
    Result := '';
    for J := 0 to L.Count - 1 do
    begin
      if J > 0 then
        Result := Result + ', ';
      if Kvoter then
        Result := Result + SqlNavn(L[J])
      else
        Result := Result + L[J];
    end;
  end;

  function NavnFraFelter: TStringList;
  var
    J: Integer;
  begin
    Result := TStringList.Create;
    if Felter <> nil then
      for J := 0 to Felter.Count - 1 do
        Result.Add(FeltNavn(Felter[J]));
  end;

  function PrimFelter(const Tab: string): TStringList;
  begin
    Result := ListeFraSql('select trim(s.rdb$field_name) from rdb$relation_constraints rc ' +
      'join rdb$index_segments s on s.rdb$index_name = rc.rdb$index_name ' +
      'where rc.rdb$relation_name = ' + SqlStreng(Tab) +
      ' and rc.rdb$constraint_type = ''PRIMARY KEY'' order by s.rdb$field_position');
  end;

  function Domener: string;
  begin
    Liste := ListeFraSql('select trim(rdb$field_name) from rdb$fields ' +
      'where coalesce(rdb$system_flag, 0) = 0 and rdb$field_name not starting with ''RDB$'' order by 1');
    try
      Result := KommentarLinjer(sQDomener, Liste);
    finally
      Liste.Free;
    end;
  end;

  function Parametre(const Proc: string; Ut: Integer; MedKommentar: Boolean): string;
  var
    P: TIBSQL;
    Linjer: TStringList;
    J: Integer;
  begin
    { Inn-parametre som null-verdier, hver med navn og type i en kommentar. }
    Result := '';
    Linjer := TStringList.Create;
    try
      P := Sporring('select trim(pp.rdb$parameter_name) navn, ' + TypeFelter +
        'from rdb$procedure_parameters pp join rdb$fields f on f.rdb$field_name = pp.rdb$field_source ' +
        TypeKobling + 'where pp.rdb$procedure_name = ' + SqlStreng(Proc) +
        ' and pp.rdb$package_name is null and pp.rdb$parameter_type = ' + IntToStr(Ut) +
        ' order by pp.rdb$parameter_number');
      try
        while not P.EOF do
        begin
          Linjer.Add(P.FieldByName('NAVN').AsString + ' ' + TypeTekst(LesType(P)));
          P.Next;
        end;
      finally
        P.Free;
      end;
      if Linjer.Count = 0 then
        Exit;
      if not MedKommentar then
      begin
        Result := Kommaliste(Linjer, False);
        Exit;
      end;
      Result := '(' + LineEnding;
      for J := 0 to Linjer.Count - 1 do
      begin
        if J = 0 then
          Result := Result + '  ¤null¤'
        else
          Result := Result + '  null';
        if J < Linjer.Count - 1 then
          Result := Result + ',';
        Result := Result + '  -- ' + Linjer[J] + LineEnding;
      end;
      Result := Result + ')';
    finally
      Linjer.Free;
    end;
  end;

begin
  Result := '';
  Info := TNodeInfo(Node.Data);
  O := ObjektNode(Node);
  T := '';
  Tn := '';
  if O <> nil then
  begin
    T := O.Navn;
    Tn := SqlNavn(T);
  end;
  LastForslagsdata;
  Felter := nil;
  if T <> '' then
    Felter := FelterFor(T);
  case Art of
    fsNyTabell:
      Result := 'create table ¤NY_TABELL¤ (' + LineEnding +
        '  ID integer generated by default as identity primary key,' + LineEnding +
        '  NAVN varchar(100) not null,' + LineEnding +
        '  OPPRETTET timestamp default current_timestamp' + LineEnding +
        ');' + LineEnding + Domener;
    fsNyttView:
      Result := 'create view ¤NYTT_VIEW¤ as' + LineEnding +
        'select *' + LineEnding + 'from TABELL;' + LineEnding;
    fsNyProsedyre:
      Result := 'set term ^ ;' + LineEnding +
        'create or alter procedure ¤NY_PROSEDYRE¤ (' + LineEnding +
        '  INN integer)' + LineEnding +
        'returns (' + LineEnding + '  UT varchar(100))' + LineEnding +
        'as' + LineEnding + 'begin' + LineEnding +
        '  for select NAVN from TABELL where ID = :INN into :UT do' + LineEnding +
        '    suspend;' + LineEnding + 'end^' + LineEnding + 'set term ; ^' + LineEnding;
    fsNyFunksjon:
      Result := 'set term ^ ;' + LineEnding +
        'create or alter function ¤NY_FUNKSJON¤ (' + LineEnding +
        '  INN integer)' + LineEnding +
        'returns varchar(100)' + LineEnding +
        'as' + LineEnding + 'begin' + LineEnding +
        '  return (select NAVN from TABELL where ID = :INN);' + LineEnding +
        'end^' + LineEnding + 'set term ; ^' + LineEnding;
    fsNyGenerator:
      Result := 'create sequence ¤NY_GENERATOR¤;' + LineEnding;
    fsNyttUnntak:
      Result := Format(sQNyttUnntak, [SqlStreng(sQMeldingenSomVises)]) + LineEnding;
    fsNyttDomene:
      Result := 'create domain ¤NYTT_DOMENE¤ as varchar(100)' + LineEnding +
        '  -- default ''''' + LineEnding +
        '  -- not null' + LineEnding +
        '  -- check (value in (''A'', ''B''))' + LineEnding + ';' + LineEnding;
    fsNyTrigger, fsTabellTrigger:
      begin
        if T = '' then
          T := 'TABELL';
        { Med én heltalls primærnøkkel foreslås nummerering fra en generator. }
        Pk := '';
        Liste := PrimFelter(T);
        try
          if (Liste.Count = 1) and (Felter <> nil) then
            for I := 0 to Felter.Count - 1 do
              if (FeltNavn(Felter[I]) = Liste[0]) and
                 ((FeltType(Felter[I]) = 'INTEGER') or (FeltType(Felter[I]) = 'BIGINT') or
                  (FeltType(Felter[I]) = 'SMALLINT')) then
                Pk := SqlNavn(Liste[0]);
          if (Pk = '') and (Art = fsNyTrigger) then
            Pk := 'ID';
        finally
          Liste.Free;
        end;
        if Pk <> '' then
          S := '  if (new.' + Pk + ' is null) then' + LineEnding +
            '    new.' + Pk + ' = next value for GEN_' + T + ';' + LineEnding
        else
          S := '  -- new.FELT = …;' + LineEnding;
        Result := 'set term ^ ;' + LineEnding +
          'create or alter trigger ¤' + T + '_BI¤ for ' + SqlNavn(T) + LineEnding +
          'active before insert position 0' + LineEnding +
          'as' + LineEnding + 'begin' + LineEnding + S +
          'end^' + LineEnding + 'set term ; ^' + LineEnding +
          sQTriggerValg + LineEnding;
      end;
    fsSelect:
      begin
        Liste := NavnFraFelter;
        try
          Result := 'select' + LineEnding;
          for I := 0 to Liste.Count - 1 do
          begin
            Result := Result + '  ' + SqlNavn(Liste[I]);
            if I < Liste.Count - 1 then
              Result := Result + ',';
            Result := Result + LineEnding;
          end;
          if Liste.Count = 0 then
            Result := Result + '  *' + LineEnding;
          Result := Result + 'from ' + Tn + LineEnding + 'where ¤1 = 1¤;' + LineEnding;
        finally
          Liste.Free;
        end;
      end;
    fsInsert:
      begin
        Liste := ListeFraSql('select trim(rf.rdb$field_name) from rdb$relation_fields rf ' +
          'join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' +
          'where rf.rdb$relation_name = ' + SqlStreng(T) +
          ' and f.rdb$computed_blr is null order by rf.rdb$field_position');
        try
          Result := 'insert into ' + Tn + ' (' + LineEnding;
          for I := 0 to Liste.Count - 1 do
          begin
            Result := Result + '  ' + SqlNavn(Liste[I]);
            if I < Liste.Count - 1 then
              Result := Result + ',';
            Result := Result + LineEnding;
          end;
          Result := Result + ') values (' + LineEnding;
          for I := 0 to Liste.Count - 1 do
          begin
            if I = 0 then
              Result := Result + '  ¤null¤'
            else
              Result := Result + '  null';
            if I < Liste.Count - 1 then
              Result := Result + ',';
            Typ := '';
            if Felter <> nil then
              for Antall := 0 to Felter.Count - 1 do
                if FeltNavn(Felter[Antall]) = Liste[I] then
                  Typ := ' ' + FeltType(Felter[Antall]);
            Result := Result + '  -- ' + Liste[I] + Typ + LineEnding;
          end;
          Result := Result + ');' + LineEnding;
        finally
          Liste.Free;
        end;
      end;
    fsLeggTilFelt:
      Result := 'alter table ' + Tn + ' add ¤NYTT_FELT¤ varchar(100);' + LineEnding +
        sQMedStandardverdi + LineEnding +
        Domener;
    fsNyIndeks:
      begin
        Liste := NavnFraFelter;
        try
          Result := 'create index ¤IX_' + T + '_1¤ on ' + Tn + ' (FELT);' + LineEnding +
            '-- create unique index … / create descending index …' + LineEnding +
            KommentarLinjer(sQFelter, Liste);
        finally
          Liste.Free;
        end;
      end;
    fsNyFremmed:
      begin
        Liste := NavnFraFelter;
        try
          Result := 'alter table ' + Tn + ' add constraint ¤FK_' + T + '_1¤' + LineEnding +
            '  foreign key (FELT) references ANNEN_TABELL (ID)' + LineEnding +
            '  on update cascade on delete no action;' + LineEnding +
            '-- on update / on delete: no action | cascade | set null | set default' + LineEnding +
            KommentarLinjer(sQFelter, Liste);
        finally
          Liste.Free;
        end;
      end;
    fsNySjekk:
      begin
        Liste := NavnFraFelter;
        try
          Result := 'alter table ' + Tn + ' add constraint ¤CHK_' + T + '_1¤' + LineEnding +
            '  check (FELT > 0);' + LineEnding + KommentarLinjer(sQFelter, Liste);
        finally
          Liste.Free;
        end;
      end;
    fsPrimar:
      begin
        Liste := PrimFelter(T);
        try
          if Liste.Count > 0 then
            Result := Format(sQHarPrimaernokkel, [T, Kommaliste(Liste, False)]) + LineEnding;
        finally
          Liste.Free;
        end;
        Liste := NavnFraFelter;
        try
          if Liste.Count = 0 then
            Liste.Add('ID');
          Result := Result + 'alter table ' + Tn + ' add constraint ¤PK_' + T + '¤' + LineEnding +
            '  primary key (' + SqlNavn(Liste[0]) + ');' + LineEnding +
            sQFelteneNotNull + LineEnding;
        finally
          Liste.Free;
        end;
      end;
    fsSlettTabell:
      Result := BrukesAvKommentar(T, '0, 1', '') +
        '¤drop table ' + Tn + ';¤' + LineEnding;
    fsFeltType, fsFeltNavn, fsFeltNull, fsFeltStandard, fsFeltPosisjon, fsFeltSlett:
      begin
        F := Info.Navn;
        Fn := SqlNavn(F);
        S := BrukesAvKommentar(T, '0', F);
        Q2 := Sporring('select coalesce(rf.rdb$null_flag, f.rdb$null_flag, 0) ikkenull, ' +
          'rf.rdb$field_position + 1 pos, coalesce(rf.rdb$default_source, f.rdb$default_source) std, ' +
          'trim(rf.rdb$field_source) kilde, ' + TypeFelter +
          'from rdb$relation_fields rf join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' +
          TypeKobling + 'where rf.rdb$relation_name = ' + SqlStreng(T) +
          ' and rf.rdb$field_name = ' + SqlStreng(F));
        try
          case Art of
            fsFeltType:
              begin
                if Pos('RDB$', Q2.FieldByName('KILDE').AsString) = 1 then
                  Typ := LowerCase(TypeTekst(LesType(Q2)))
                else
                  Typ := Q2.FieldByName('KILDE').AsString;
                Result := S + 'alter table ' + Tn + ' alter column ' + Fn + ' type ¤' + Typ + '¤;' + LineEnding;
                if S <> '' then
                  Result := Result + sQNekterType + LineEnding;
              end;
            fsFeltNavn:
              begin
                Result := S + 'alter table ' + Tn + ' alter column ' + Fn + ' to ¤' + F + '_NY¤;' + LineEnding;
                if S <> '' then
                  Result := Result + sQObjekteneNyttNavn + LineEnding;
              end;
            fsFeltNull:
              if Q2.FieldByName('IKKENULL').AsInteger = 1 then
                Result := '¤alter table ' + Tn + ' alter column ' + Fn + ' drop not null;¤' + LineEnding
              else
                Result := sQSjekkForst + LineEnding +
                  'select count(*) from ' + Tn + ' where ' + Fn + ' is null;' + LineEnding +
                  '¤alter table ' + Tn + ' alter column ' + Fn + ' set not null;¤' + LineEnding;
            fsFeltStandard:
              begin
                Ny := Trim(Q2.FieldByName('STD').AsString);
                if Ny <> '' then
                  Result := Format(sQNa, [Ny]) + LineEnding;
                Ny := Trim(UtenOrd(Ny, 'DEFAULT'));
                if Ny = '' then
                  Ny := 'null';
                Result := Result + 'alter table ' + Tn + ' alter column ' + Fn + ' set default ¤' + Ny + '¤;' + LineEnding +
                  Format(sQFjerneStandard, [Tn, Fn]) + LineEnding;
              end;
            fsFeltPosisjon:
              Result := Format(sQErNaNr, [F, Q2.FieldByName('POS').AsString, IntToStr(Felter.Count)]) + LineEnding +
                'alter table ' + Tn + ' alter column ' + Fn + ' position ¤' + Q2.FieldByName('POS').AsString + '¤;' + LineEnding;
            fsFeltSlett:
              begin
                Result := S + '¤alter table ' + Tn + ' drop ' + Fn + ';¤' + LineEnding;
                if S <> '' then
                  Result := Result + sQNekterSlette + LineEnding;
              end;
          end;
        finally
          Q2.Free;
        end;
      end;
    fsIndeksAktiv:
      if EnVerdi('select coalesce(rdb$index_inactive, 0) from rdb$indices where rdb$index_name = ' +
        SqlStreng(Info.Navn)) = '1' then
        Result := '¤alter index ' + SqlNavn(Info.Navn) + ' active;¤' + LineEnding +
          sQAktivering + LineEnding
      else
        Result := '¤alter index ' + SqlNavn(Info.Navn) + ' inactive;¤' + LineEnding +
          sQIkkeInaktive + LineEnding;
    fsIndeksStatistikk:
      Result := Format(sQSelektivitet, [EnVerdi('select cast(rdb$statistics as numeric(18, 8)) from rdb$indices ' +
        'where rdb$index_name = ' + SqlStreng(Info.Navn))]) + LineEnding +
        '¤set statistics index ' + SqlNavn(Info.Navn) + ';¤' + LineEnding;
    fsIndeksSlett:
      Result := '¤drop index ' + SqlNavn(Info.Navn) + ';¤' + LineEnding;
    fsTriggerAktiv:
      if EnVerdi('select coalesce(rdb$trigger_inactive, 0) from rdb$triggers where rdb$trigger_name = ' +
        SqlStreng(Info.Navn)) = '1' then
        Result := '¤alter trigger ' + SqlNavn(Info.Navn) + ' active;¤' + LineEnding
      else
        Result := '¤alter trigger ' + SqlNavn(Info.Navn) + ' inactive;¤' + LineEnding +
          Format(sQHuskAktiv, [SqlNavn(Info.Navn)]) + LineEnding;
    fsEndre:
      begin
        Result := KildeSomEndring(Info.Extract, Info.Navn);
        if Result = '' then
          Result := Format(sQFantIkkeDefinisjon, [Info.Navn]) + LineEnding
        else
          Result := BrukesAvKommentar(Info.Navn, '0, 1, 5, 15', '') + Result;
      end;
    fsSlett:
      begin
        case Info.Extract of
          eoView: S := 'drop view';
          eoProcedure:
            if Info.Ikon = ikFunksjon then
              S := 'drop function'
            else
              S := 'drop procedure';
          eoFunction: S := 'drop external function';
          eoTrigger: S := 'drop trigger';
          eoGenerator: S := 'drop sequence';
          eoException: S := 'drop exception';
          eoDomain: S := 'drop domain';
          eoPackage: S := 'drop package';
        else
          S := 'drop';
        end;
        case Info.Extract of
          eoView: Typ := '0, 1';
          eoProcedure, eoFunction: Typ := '5, 15';
          eoGenerator: Typ := '14';
          eoException: Typ := '7';
          eoDomain: Typ := '9';
          eoPackage: Typ := '18, 19';
        else
          Typ := '';
        end;
        if Typ <> '' then
          Result := BrukesAvKommentar(Info.Navn, Typ, '');
        if Info.Extract = eoDomain then
        begin
          Liste := ListeFraSql('select trim(rdb$relation_name) || ''.'' || trim(rdb$field_name) ' +
            'from rdb$relation_fields where rdb$field_source = ' + SqlStreng(Info.Navn) + ' order by 1');
          try
            Result := Result + KommentarLinjer(sQFelterMedDomenet, Liste);
          finally
            Liste.Free;
          end;
        end;
        Result := Result + '¤' + S + ' ' + SqlNavn(Info.Navn) + ';¤' + LineEnding;
      end;
    fsGeneratorVerdi:
      begin
        Verdi := GeneratorVerdi(Info.Navn);
        Result := Format(sQNa, [IntToStr(Verdi)]) + LineEnding;
        { Høyeste nøkkel i tabellene der en trigger bruker generatoren. }
        Liste := ListeFraSql('select distinct trim(t.rdb$relation_name) from rdb$dependencies d ' +
          'join rdb$triggers t on t.rdb$trigger_name = d.rdb$dependent_name ' +
          'where d.rdb$depended_on_name = ' + SqlStreng(Info.Navn) +
          ' and d.rdb$depended_on_type = 14 and d.rdb$dependent_type = 2');
        try
          for I := 0 to Liste.Count - 1 do
          begin
            Felter := PrimFelter(Liste[I]);
            try
              if Felter.Count = 1 then
                Result := Result + Format(sQHoyeste, [Felter[0], Liste[I],
                  EnVerdi('select max(' + SqlNavn(Felter[0]) + ') from ' + SqlNavn(Liste[I]))]) + LineEnding;
            finally
              Felter.Free;
            end;
          end;
        finally
          Liste.Free;
        end;
        Felter := nil;
        { Fra Firebird 4 er tallet i restart with den neste verdien som deles ut;
          i Firebird 3 og eldre er det verdien før den neste. }
        S := EnVerdi('select rdb$get_context(''SYSTEM'', ''ENGINE_VERSION'') from rdb$database');
        if (S <> '') and (S[1] in ['4'..'9']) then
          Result := Result + 'alter sequence ' + SqlNavn(Info.Navn) + ' restart with ¤' + IntToStr(Verdi + 1) + '¤;' + LineEnding +
            Format(sQNesteVerdi, [S]) + LineEnding
        else
          Result := Result + 'alter sequence ' + SqlNavn(Info.Navn) + ' restart with ¤' + IntToStr(Verdi) + '¤;' + LineEnding +
            Format(sQNesteVerdiPluss, [S]) + LineEnding;
      end;
    fsKjorProsedyre:
      if Info.Ikon = ikFunksjon then
      begin
        Liste := TStringList.Create;
        try
          Q2 := Sporring('select trim(a.rdb$argument_name) navn from rdb$function_arguments a ' +
            'where a.rdb$function_name = ' + SqlStreng(Info.Navn) +
            ' and a.rdb$package_name is null and a.rdb$argument_name is not null order by a.rdb$argument_position');
          try
            while not Q2.EOF do
            begin
              Liste.Add('null');
              Q2.Next;
            end;
          finally
            Q2.Free;
          end;
          if Liste.Count > 0 then
            Liste[0] := '¤null¤';
          Result := 'select ' + SqlNavn(Info.Navn) + '(' + Kommaliste(Liste, False) + ')' + LineEnding +
            'from rdb$database;' + LineEnding;
        finally
          Liste.Free;
        end;
      end
      else
      begin
        S := Parametre(Info.Navn, 0, True);
        if EnVerdi('select coalesce(rdb$procedure_type, 1) from rdb$procedures where rdb$procedure_name = ' +
          SqlStreng(Info.Navn) + ' and rdb$package_name is null') = '2' then
          Result := 'execute procedure ' + SqlNavn(Info.Navn) + S + ';' + LineEnding
        else
          Result := 'select *' + LineEnding + 'from ' + SqlNavn(Info.Navn) + S + ';' + LineEnding;
        S := Parametre(Info.Navn, 1, False);
        if S <> '' then
          Result := Result + Format(sQGir, [S]) + LineEnding;
      end;
    fsDomeneType:
      begin
        Q2 := Sporring('select ' + TypeFelter + 'from rdb$fields f ' + TypeKobling +
          'where f.rdb$field_name = ' + SqlStreng(Info.Navn));
        try
          Typ := LowerCase(TypeTekst(LesType(Q2)));
        finally
          Q2.Free;
        end;
        Liste := ListeFraSql('select trim(rdb$relation_name) || ''.'' || trim(rdb$field_name) ' +
          'from rdb$relation_fields where rdb$field_source = ' + SqlStreng(Info.Navn) + ' order by 1');
        try
          Result := KommentarLinjer(sQFelterMedDomenet, Liste);
        finally
          Liste.Free;
        end;
        Result := Result + 'alter domain ' + SqlNavn(Info.Navn) + ' type ¤' + Typ + '¤;' + LineEnding +
          sQOgsaDomene + LineEnding;
      end;
    fsUnntakMelding:
      Result := 'alter exception ' + SqlNavn(Info.Navn) + ' ¤' +
        SqlStreng(EnVerdi('select rdb$message from rdb$exceptions where rdb$exception_name = ' +
        SqlStreng(Info.Navn))) + '¤;' + LineEnding;
  end;
end;

procedure THovedForm.SettInnForslag(const Tekst: string);
var
  Ren, Foran: string;
  Merk1, Merk2, I: Integer;
  Slutt, Start, Fra, Til: TPoint;

  function Punkt(Byte: Integer): TPoint;
  var
    J, Linje, Kol: Integer;
  begin
    { Posisjon i den innsatte teksten (1-basert byte) som punkt i editoren. }
    Linje := Start.Y;
    Kol := Start.X;
    J := 1;
    while J < Byte do
    begin
      if Copy(Foran + Ren, J, Length(LineEnding)) = LineEnding then
      begin
        Inc(Linje);
        Kol := 1;
        Inc(J, Length(LineEnding));
      end
      else
      begin
        Inc(Kol);
        Inc(J);
      end;
    end;
    Result := Point(Kol, Linje);
  end;

begin
  { Legges til nederst etter en tom linje, så ingenting du har skrevet forsvinner. }
  Sider.ActivePage := SideSQL;
  { ¤ er to byte i UTF-8; byttes til ett kontrolltegn før posisjonene regnes ut. }
  Ren := StringReplace(Tekst, '¤', #1, [rfReplaceAll]);
  Merk1 := Pos(#1, Ren);
  Merk2 := 0;
  if Merk1 > 0 then
  begin
    Delete(Ren, Merk1, 1);
    Merk2 := Pos(#1, Ren);
    if Merk2 > 0 then
      Delete(Ren, Merk2, 1);
  end;
  I := SqlTekst.Lines.Count;
  if I = 0 then
    Slutt := Point(1, 1)
  else
    Slutt := Point(Length(SqlTekst.Lines[I - 1]) + 1, I);
  Foran := '';
  if Trim(SqlTekst.Text) <> '' then
  begin
    if SqlTekst.Lines[I - 1] <> '' then
      Foran := LineEnding + LineEnding
    else if (I < 2) or (SqlTekst.Lines[I - 2] <> '') then
      Foran := LineEnding;
  end;
  Start := Slutt;
  SqlTekst.TextBetweenPointsEx[Slutt, Slutt, scamEnd] := Foran + Ren;
  if (Merk1 > 0) and (Merk2 > Merk1) then
  begin
    Fra := Punkt(Length(Foran) + Merk1);
    Til := Punkt(Length(Foran) + Merk2);
  end
  else
  begin
    Fra := Punkt(Length(Foran) + 1);
    Til := Fra;
  end;
  SqlTekst.LogicalCaretXY := Til;
  SqlTekst.BlockBegin := Fra;
  SqlTekst.BlockEnd := Til;
  SqlTekst.EnsureCursorPosVisible;
  if SqlTekst.CanFocus then
    SqlTekst.SetFocus;
  SettStatus(sFSQLForslagetErLagtNederstI);
end;

procedure THovedForm.SqlForslagClick(Sender: TObject);
var
  Tekst: string;
begin
  if (MenyNode = nil) or (MenyNode.Data = nil) or not DB.Connected then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    try
      Tekst := LagForslag(TForslag(TMenuItem(Sender).Tag), MenyNode);
    except
      on E: Exception do
      begin
        Screen.Cursor := crDefault;
        MessageDlg(Format(sFKunneIkkeLageForslaget, [E.Message]), mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  if Tekst <> '' then
    SettInnForslag(Tekst);
end;

procedure THovedForm.LeggForslagMeny(Node: TTreeNode);
var
  Info: TNodeInfo;
  Under: TMenuItem;

  procedure F(const Tittel: string; Art: TForslag);
  var
    M: TMenuItem;
  begin
    M := TMenuItem.Create(Meny);
    M.Caption := Tittel;
    M.Tag := Ord(Art);
    M.OnClick := SqlForslagClick;
    Under.Add(M);
  end;

  procedure Strek;
  var
    M: TMenuItem;
  begin
    M := TMenuItem.Create(Meny);
    M.Caption := '-';
    Under.Add(M);
  end;

begin
  { Undermenyen «SQL-forslag», etter hva det er klikket på. }
  if (Node = nil) or (Node.Data = nil) or not DB.Connected or
     (TilkoblingFor(Node) <> Aktiv) then
    Exit;
  Info := TNodeInfo(Node.Data);
  if Info.Handling = hnAvhengighet then
    Exit;
  Under := TMenuItem.Create(Meny);
  Under.Caption := sMSQLForslag;
  case Info.Art of
    naGruppe:
      case Info.Extract of
        eoTable: F(sMNyTabell, fsNyTabell);
        eoView: F(sMNyttView, fsNyttView);
        eoProcedure:
          if Info.Ikon = ikFunksjon then
            F(sMNyFunksjon, fsNyFunksjon)
          else
            F(sMNyProsedyre, fsNyProsedyre);
        eoGenerator: F(sMNyGenerator, fsNyGenerator);
        eoException: F(sMNyttUnntak, fsNyttUnntak);
        eoTrigger: F(sMNyTrigger, fsNyTrigger);
        eoDomain: F(sMNyttDomene, fsNyttDomene);
      end;
    naObjekt:
      case Info.Extract of
        eoTable:
          begin
            F(sMSelectMedAlleFelter, fsSelect);
            F(sMInsertMedAlleFelter, fsInsert);
            Strek;
            F(sMLeggTilFelt, fsLeggTilFelt);
            F(sMNyIndeks, fsNyIndeks);
            F(sMNyFremmednokkel, fsNyFremmed);
            F(sMNySjekkCheck, fsNySjekk);
            F(sMPrimaernokkel, fsPrimar);
            F(sMNyTrigger, fsTabellTrigger);
            Strek;
            F(sMSlettTabellen, fsSlettTabell);
          end;
        eoView:
          begin
            F(sMSelectMedAlleFelter, fsSelect);
            F(sMEndre2, fsEndre);
            Strek;
            F(sMSlettViewet, fsSlett);
          end;
        eoProcedure:
          begin
            F(sMKjor, fsKjorProsedyre);
            F(sMEndre2, fsEndre);
            Strek;
            F(sMSlett, fsSlett);
          end;
        eoTrigger:
          begin
            F(sMAktivInaktiv, fsTriggerAktiv);
            F(sMEndre2, fsEndre);
            Strek;
            F(sMSlettTriggeren, fsSlett);
          end;
        eoGenerator:
          begin
            F(sMSettNyVerdi, fsGeneratorVerdi);
            Strek;
            F(sMSlettGeneratoren, fsSlett);
          end;
        eoException:
          begin
            F(sMEndreMeldingen, fsUnntakMelding);
            Strek;
            F(sMSlettUnntaket, fsSlett);
          end;
        eoDomain:
          begin
            F(sMEndreType, fsDomeneType);
            Strek;
            F(sMSlettDomenet, fsSlett);
          end;
        eoFunction, eoPackage:
          F(sMSlett, fsSlett);
      end;
    naDetalj:
      if ErFeltNode(Node) then
      begin
        F(sMEndreType, fsFeltType);
        F(sMGiNyttNavn, fsFeltNavn);
        F(sMPakrevdNotNullAvPa, fsFeltNull);
        F(sMStandardverdi, fsFeltStandard);
        F(sMFlyttPosisjon, fsFeltPosisjon);
        Strek;
        F(sMSlettFeltet, fsFeltSlett);
      end
      else if ErIndeksNode(Node) then
      begin
        F(sMAktivInaktiv, fsIndeksAktiv);
        F(sMBeregnStatistikkPaNytt, fsIndeksStatistikk);
        Strek;
        F(sMSlettIndeksen, fsIndeksSlett);
      end;
  end;
  if Under.Count = 0 then
  begin
    Under.Free;
    Exit;
  end;
  if Meny.Items.Count > 0 then
    Meny.Items.Add(NewLine);
  Meny.Items.Add(Under);
end;

procedure THovedForm.GaTil(Node: TTreeNode);
var
  Info, GInfo: TNodeInfo;
  DbNode, Gruppe, Barn: TTreeNode;
begin
  { Finner objektet i sin vanlige gruppe under databasen og velger det. }
  Info := TNodeInfo(Node.Data);
  DbNode := Node;
  while (DbNode <> nil) and not ((DbNode.Data <> nil) and (TNodeInfo(DbNode.Data).Art = naDatabase)) do
    DbNode := DbNode.Parent;
  if DbNode = nil then
    Exit;
  Gruppe := DbNode.GetFirstChild;
  while Gruppe <> nil do
  begin
    GInfo := TNodeInfo(Gruppe.Data);
    if (GInfo <> nil) and (GInfo.Art = naGruppe) and (GInfo.Extract = Info.Extract) and
       ((Info.Extract <> eoProcedure) or (GInfo.Ikon = Info.Ikon)) then
    begin
      LastGruppe(Gruppe);
      Barn := Gruppe.GetFirstChild;
      while Barn <> nil do
      begin
        if (Barn.Data <> nil) and (TNodeInfo(Barn.Data).Navn = Info.Navn) then
        begin
          Gruppe.Expanded := True;
          Tre.Selected := Barn;
          Barn.MakeVisible;
          Tre.SetFocus;
          Exit;
        end;
        Barn := Barn.GetNextSibling;
      end;
    end;
    Gruppe := Gruppe.GetNextSibling;
  end;
  SettStatus(Format(sFFantIkkeITreet, [Info.Navn]));
end;

procedure THovedForm.GaTilClick(Sender: TObject);
begin
  if MenyNode <> nil then
    GaTil(MenyNode);
end;

procedure THovedForm.LeggAvhengigheter(Node: TTreeNode; Info: TNodeInfo);
var
  Navn, Typer, EgenTyper: string;
  Gruppe: TTreeNode;
  Q2: TIBSQL;
  Antall: Integer;
const
  Grunn =
    'select trim(d.%0:s) navn, d.%1:s typ, ' +
    'list(distinct trim(d.rdb$field_name), '', '') felter, ' +
    'max(trim(rf.rdb$relation_name) || ''.'' || trim(rf.rdb$field_name)) beregnet, ' +
    'max(trim(cc.rdb$constraint_name)) sjekk, max(trim(t.rdb$relation_name)) sjekktabell, ' +
    'max(coalesce(f.rdb$legacy_flag, 0)) legacy, max(iif(r.rdb$view_blr is null, 0, 1)) erview ' +
    'from rdb$dependencies d ' +
    'left join rdb$relation_fields rf on d.%1:s = 3 and rf.rdb$field_source = d.%0:s ' +
    'left join rdb$check_constraints cc on d.%1:s = 2 and cc.rdb$trigger_name = d.%0:s ' +
    'left join rdb$triggers t on d.%1:s = 2 and t.rdb$trigger_name = d.%0:s ' +
    'left join rdb$functions f on d.%1:s = 15 and f.rdb$function_name = d.%0:s and f.rdb$package_name is null ' +
    'left join rdb$relations r on d.%1:s in (0, 1) and r.rdb$relation_name = d.%0:s ' +
    'where d.%2:s = %3:s and d.%4:s in (%5:s) and d.%1:s not in (11, 17) ' +
    'and trim(d.%0:s) <> '''' and d.%0:s <> d.%2:s ' +
    'group by 1, 2 order by 2, 1';

  procedure Fyll(Gruppe: TTreeNode; const Sql: string);
  begin
    Q2 := Sporring(Sql);
    try
      while not Q2.EOF do
      begin
        LeggAvhengighet(Gruppe, Q2.FieldByName('NAVN').AsString, Q2.FieldByName('TYP').AsInteger,
          Q2.FieldByName('FELTER').AsString, Q2.FieldByName('BEREGNET').AsString,
          Q2.FieldByName('SJEKK').AsString, Q2.FieldByName('SJEKKTABELL').AsString,
          Q2.FieldByName('LEGACY').AsInteger = 1, Q2.FieldByName('ERVIEW').AsInteger = 1);
        Q2.Next;
      end;
    finally
      Q2.Free;
    end;
  end;

  procedure FyllEnkel(Gruppe: TTreeNode; const Sql: string; Typ: Integer);
  begin
    Q2 := Sporring(Sql);
    try
      while not Q2.EOF do
      begin
        LeggAvhengighet(Gruppe, Q2.Fields[0].AsString, Typ, Q2.Fields[1].AsString, '', '', '',
          False, False);
        Q2.Next;
      end;
    finally
      Q2.Free;
    end;
  end;

begin
  Navn := SqlStreng(Info.Navn);
  { Hvilke typer objektet har i RDB$DEPENDENCIES, som avhengig og som brukt. }
  case Info.Extract of
    eoTable, eoView: begin Typer := '0, 1'; EgenTyper := '1'; end;
    eoProcedure: begin Typer := '5, 15'; EgenTyper := '5, 15'; end;
    eoFunction: begin Typer := '15'; EgenTyper := '15'; end;
    eoTrigger: begin Typer := ''; EgenTyper := '2'; end;
    eoGenerator: begin Typer := '14'; EgenTyper := ''; end;
    eoException: begin Typer := '7'; EgenTyper := ''; end;
    eoDomain: begin Typer := '9'; EgenTyper := ''; end;
    eoPackage: begin Typer := '18, 19'; EgenTyper := '18, 19'; end;
  else
    Exit;
  end;
  if Info.Extract = eoTable then
    EgenTyper := '';

  if (Typer <> '') or (Info.Extract = eoDomain) then
  begin
    Gruppe := Detalj(Node, sTBrukesAv, ikFremmedGruppe,
      Format(sTObjekterSomBrukerFelteneDeBruker, [Info.Navn]));
    if Typer <> '' then
      Fyll(Gruppe, Format(Grunn, ['rdb$dependent_name', 'rdb$dependent_type',
        'rdb$depended_on_name', Navn, 'rdb$depended_on_type', Typer]));
    if Info.Extract = eoDomain then
    begin
      { Felter og parametre som har domenet som type, står ikke i RDB$DEPENDENCIES. }
      FyllEnkel(Gruppe, 'select trim(rdb$relation_name), list(trim(rdb$field_name), '', '') ' +
        'from rdb$relation_fields where rdb$field_source = ' + Navn + ' group by 1 order by 1', 0);
      FyllEnkel(Gruppe, 'select trim(rdb$procedure_name), list(trim(rdb$parameter_name), '', '') ' +
        'from rdb$procedure_parameters where rdb$field_source = ' + Navn +
        ' and rdb$package_name is null group by 1 order by 1', 5);
    end;
    Antall := Gruppe.Count;
    Gruppe.Text := Format(sFBrukesAv, [Antall]);
    if Antall = 0 then
      Gruppe.Delete;
  end;

  if EgenTyper <> '' then
  begin
    Gruppe := Detalj(Node, sFBruker, ikReferanse,
      Format(sTObjekterSomBrukerFelteneStarI, [Info.Navn]));
    Fyll(Gruppe, Format(Grunn, ['rdb$depended_on_name', 'rdb$depended_on_type',
      'rdb$dependent_name', Navn, 'rdb$dependent_type', EgenTyper]));
    Antall := Gruppe.Count;
    Gruppe.Text := Format(sFBrukerAntall, [Antall]);
    if Antall = 0 then
      Gruppe.Delete;
  end;

  if Node.Count = 0 then
    Detalj(Node, sTIngenAvhengigheter, ikReferanse, sTIngenAndreObjekterBrukerDetteOg);
end;

{ --------------------------------------------------------------------------
  Redigere data i rutenettet. Resultatet av en select fra én tabell kan
  endres direkte. Endringene ligger i transaksjonen til Commit, og Commit
  viser først hva som er endret i rutenettet.
  -------------------------------------------------------------------------- }

function ErEnkeltNavn(const S: string): Boolean;
var
  I: Integer;
begin
  Result := (S <> '') and (S[1] in ['A'..'Z', 'a'..'z', '_']);
  if Result then
    for I := 2 to Length(S) do
      if not (S[I] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) then
        Exit(False);
end;

function THovedForm.DbKeySql(const Sql: string; out Tabell: string): string;
type
  TTok = record
    T: string;
    P, D: Integer;
  end;
var
  Tok: array of TTok;
  I, N, D, F, S, Start: Integer;
  C: Char;
  Ord, Kval, Ut: string;
  Stjerne: Integer;
const
  Forbudt = ',UNION,JOIN,GROUP,HAVING,DISTINCT,WITH,INTO,';
  EtterTabell = ',WHERE,ORDER,ROWS,PLAN,FOR,FETCH,OFFSET,WITH,';

  procedure Legg(const T: string; P: Integer);
  begin
    SetLength(Tok, Length(Tok) + 1);
    Tok[High(Tok)].T := T;
    Tok[High(Tok)].P := P;
    Tok[High(Tok)].D := D;
  end;

  function U(K: Integer): string;
  begin
    if (K >= 0) and (K <= High(Tok)) then
      Result := UpperCase(Tok[K].T)
    else
      Result := '';
  end;

  function ErNavnTok(K: Integer): Boolean;
  begin
    Result := (K <= High(Tok)) and (Tok[K].T <> '') and
      ((Tok[K].T[1] = '"') or (Tok[K].T[1] in ['A'..'Z', 'a'..'z', '_']));
  end;

  procedure HoppVerdi(var K: Integer);
  var
    Dy: Integer;
  begin
    { FIRST n / SKIP n: et tall, en parameter eller et uttrykk i parentes. }
    if (K <= High(Tok)) and (Tok[K].T = '(') then
    begin
      Dy := Tok[K].D;
      Inc(K);
      while (K <= High(Tok)) and not ((Tok[K].T = ')') and (Tok[K].D = Dy + 1)) do
        Inc(K);
    end;
    Inc(K);
  end;

begin
  { Legger til RDB$DB_KEY sist i select-listen, så IBX vet hvilken rad hver
    linje i rutenettet er. Bare for en enkel select fra én tabell; ellers ''. }
  Result := '';
  Tabell := '';
  SetLength(Tok, 0);
  N := Length(Sql);
  I := 1;
  D := 0;
  while I <= N do
  begin
    C := Sql[I];
    if (C = '-') and (I < N) and (Sql[I + 1] = '-') then
    begin
      while (I <= N) and (Sql[I] <> #10) do
        Inc(I);
    end
    else if (C = '/') and (I < N) and (Sql[I + 1] = '*') then
    begin
      Inc(I, 2);
      while (I < N) and not ((Sql[I] = '*') and (Sql[I + 1] = '/')) do
        Inc(I);
      Inc(I, 2);
    end
    else if (C = '''') or (C = '"') then
    begin
      Start := I;
      Inc(I);
      while I <= N do
      begin
        if Sql[I] = C then
        begin
          if (I < N) and (Sql[I + 1] = C) then
            Inc(I)
          else
            Break;
        end;
        Inc(I);
      end;
      Legg(Copy(Sql, Start, I - Start + 1), Start);
      Inc(I);
    end
    else if C in ['A'..'Z', 'a'..'z', '_', '$', '0'..'9'] then
    begin
      Start := I;
      while (I <= N) and (Sql[I] in ['A'..'Z', 'a'..'z', '_', '$', '0'..'9']) do
        Inc(I);
      Legg(Copy(Sql, Start, I - Start), Start);
    end
    else
    begin
      if C = '(' then
      begin
        Legg(C, I);
        Inc(D);
      end
      else if C = ')' then
      begin
        Dec(D);
        Legg(C, I);
      end
      else if not (C in [' ', #9, #10, #13]) then
        Legg(C, I);
      Inc(I);
    end;
  end;
  if (Length(Tok) < 4) or (U(0) <> 'SELECT') then
    Exit;
  F := -1;
  for I := 0 to High(Tok) do
    if Tok[I].D = 0 then
    begin
      Ord := U(I);
      if Pos(',' + Ord + ',', Forbudt) > 0 then
      begin
        { WITH LOCK etter tabellen er lov; WITH først er en CTE. }
        if not ((Ord = 'WITH') and (F >= 0)) then
          Exit;
      end;
      if (Ord = 'FROM') and (F < 0) then
        F := I;
    end;
  if (F < 0) or not ErNavnTok(F + 1) then
    Exit;
  I := F + 2;
  if U(I) = '(' then
    Exit;  { en prosedyre som gir rader }
  Kval := Tok[F + 1].T;
  if U(I) = 'AS' then
  begin
    if not ErNavnTok(I + 1) then
      Exit;
    Kval := Tok[I + 1].T;
    Inc(I, 2);
  end
  else if ErNavnTok(I) and (Pos(',' + U(I) + ',', EtterTabell) = 0) then
  begin
    Kval := Tok[I].T;
    Inc(I);
  end;
  if (I <= High(Tok)) and (Tok[I].T = ',') then
    Exit;  { flere tabeller }
  if (I <= High(Tok)) and (Tok[I].T <> ';') and (Pos(',' + U(I) + ',', EtterTabell) = 0) then
    Exit;
  { Select-listen: hopp over FIRST, SKIP og ALL. }
  S := 1;
  if U(S) = 'FIRST' then
  begin
    Inc(S);
    HoppVerdi(S);
  end;
  if U(S) = 'SKIP' then
  begin
    Inc(S);
    HoppVerdi(S);
  end;
  if U(S) = 'ALL' then
    Inc(S);
  if S >= F then
    Exit;
  Stjerne := 0;
  if (F - S = 1) and (Tok[S].T = '*') then
    Stjerne := Tok[S].P;
  Ut := TrimRight(Copy(Sql, 1, Tok[F].P - 1)) + ', ' + Kval + '.rdb$db_key as IBX_INTERNAL_DBKEY ' +
    Copy(Sql, Tok[F].P, MaxInt);
  if Stjerne > 0 then
    Ut := Copy(Ut, 1, Stjerne - 1) + Kval + '.*' + Copy(Ut, Stjerne + 1, MaxInt);
  Tabell := UtenSitat(Tok[F + 1].T);
  Result := Ut;
end;

procedure THovedForm.IkkeRedigerbar;
var
  I: Integer;
begin
  { Vanlig visning: hele rader velges, ingenting kan endres. }
  RedigerTabell := '';
  RedigerKolonner.Clear;
  RedigerNokler.Clear;
  { Fargene hører til radene i dette resultatet; tellerne for Commit beholdes. }
  EndredeCeller.Clear;
  NyeRader.Clear;
  ForPost.Clear;
  if Q.UpdateObject <> nil then
    Q.UpdateObject := nil;
  Rutenett.ReadOnly := True;
  Rutenett.Options := Rutenett.Options + [dgRowSelect] - [dgEditing];
  if Q.Active then
    for I := 0 to Q.FieldCount - 1 do
      Q.Fields[I].OnChange := nil;
end;

procedure THovedForm.SlippSporringer;
begin
  { Før DDL: en forberedt spørring holder tabellen «in use» selv når den er
    lukket. Ny tekst frigjør den, både i resultatet og i redigerings-SQL-ene. }
  Q.Close;
  IkkeRedigerbar;
  Q.SQL.Clear;
  Oppdatering.ModifySQL.Clear;
  Oppdatering.InsertSQL.Clear;
  Oppdatering.DeleteSQL.Clear;
  { En åpen transaksjon som har lest tabellen, hindrer DDL i en annen
    transaksjon («object in use»). Uten ulagrede endringer avsluttes den. }
  if TR.Active and not Ulagret then
    TR.Commit;
end;

function TypeKlasse(const T: TTypeInfo): string;
begin
  { For gjetting av relasjoner: et felt kan peke på en nøkkel av samme slag. }
  if (T.Typ in [7, 8, 16, 26]) and (T.Skala = 0) then
    Result := 'heltall'
  else if T.Typ in [14, 37] then
    Result := 'tekst'
  else
    Result := IntToStr(T.Typ) + '/' + IntToStr(T.Skala);
end;

procedure THovedForm.LagDiagram;
var
  Tr: TIBTransaction;
  S: TIBSQL;
  D: TDiagram;
  I, Nye: Integer;
  Plass: string;
begin
  if not DB.Connected then
    Exit;
  Screen.Cursor := crHourGlass;
  D := DiagramVis.Diagram;
  D.Tom;
  Tr := nil;
  try
    try
      Tr := NyOvTransaksjon;
      S := OvSporring(Tr, 'select trim(rf.rdb$relation_name) tabell, trim(rf.rdb$field_name) felt, ' +
        TypeFelter + 'from rdb$relation_fields rf ' +
        'join rdb$relations r on r.rdb$relation_name = rf.rdb$relation_name ' +
        'join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' + TypeKobling +
        'where coalesce(r.rdb$system_flag, 0) = 0 and r.rdb$view_blr is null ' +
        'order by rf.rdb$relation_name, rf.rdb$field_position');
      try
        while not S.EOF do
        begin
          D.LeggFelt(S.FieldByName('TABELL').AsString, S.FieldByName('FELT').AsString,
            LowerCase(TypeTekst(LesType(S))), TypeKlasse(LesType(S)));
          S.Next;
        end;
      finally
        S.Free;
      end;
      S := OvSporring(Tr, 'select trim(rc.rdb$relation_name) tabell, trim(s.rdb$field_name) felt ' +
        'from rdb$relation_constraints rc ' +
        'join rdb$index_segments s on s.rdb$index_name = rc.rdb$index_name ' +
        'where rc.rdb$constraint_type = ''PRIMARY KEY'' ' +
        'order by rc.rdb$relation_name, s.rdb$field_position');
      try
        while not S.EOF do
        begin
          D.SettPK(S.FieldByName('TABELL').AsString, S.FieldByName('FELT').AsString);
          S.Next;
        end;
      finally
        S.Free;
      end;
      S := OvSporring(Tr, 'select trim(rc.rdb$constraint_name) navn, trim(rc.rdb$relation_name) fra, ' +
        '(select list(trim(x.rdb$field_name), '','') from (select s.rdb$field_name from rdb$index_segments s ' +
        ' where s.rdb$index_name = rc.rdb$index_name order by s.rdb$field_position) x) frafelt, ' +
        'trim(uq.rdb$relation_name) til, ' +
        '(select list(trim(x.rdb$field_name), '','') from (select s.rdb$field_name from rdb$index_segments s ' +
        ' where s.rdb$index_name = uq.rdb$index_name order by s.rdb$field_position) x) tilfelt ' +
        'from rdb$relation_constraints rc ' +
        'join rdb$ref_constraints ref on ref.rdb$constraint_name = rc.rdb$constraint_name ' +
        'join rdb$relation_constraints uq on uq.rdb$constraint_name = ref.rdb$const_name_uq ' +
        'where rc.rdb$constraint_type = ''FOREIGN KEY'' order by 2, 1');
      try
        while not S.EOF do
        begin
          D.LeggEkte(S.FieldByName('NAVN').AsString, S.FieldByName('FRA').AsString,
            S.FieldByName('FRAFELT').AsString, S.FieldByName('TIL').AsString,
            S.FieldByName('TILFELT').AsString);
          S.Next;
        end;
      finally
        S.Free;
      end;
      Tr.Commit;
      D.Gjett;
      DiagramVis.DbNavn := StringReplace(Aktiv.Navn, PathDelim, '-', [rfReplaceAll]);
      DiagramVis.Oppdater(DiagramFil(Aktiv));
      DiagramVis.TilpassVindu;
      DiagramFor := Aktiv;
      Nye := 0;
      for I := 0 to D.Tabeller.Count - 1 do
        if FileExists(DiagramFil(Aktiv)) and not D.Tabell(I).Plassert then
          Inc(Nye);
      if not FileExists(DiagramFil(Aktiv)) or (Nye = D.Tabeller.Count) then
        Plass := sFPlassertAutomatiskFlytterDuBokserH
      else if Nye > 0 then
        Plass := Format(BoolToStr(Nye = 1, sFLagretPlasseringEnNy, sFLagretPlasseringNye), [Nye])
      else
        Plass := sFLagretPlassering;
      SettStatus(Format(sFDiagramTabellerFremmednoklerHelStr,
        [D.Tabeller.Count, D.Antall(raEkte), D.Antall(raGjettet), D.Antall(raEnTilEn), Plass]));
    except
      on E: Exception do
      begin
        D.Tom;
        DiagramVis.Tilpass;
        MessageDlg(Format(sFKunneIkkeLageDiagrammet, [E.Message]), mtError, [mbOK], 0);
      end;
    end;
  finally
    if (Tr <> nil) and Tr.InTransaction then
      Tr.Rollback;
    Tr.Free;
    Screen.Cursor := crDefault;
  end;
end;

function THovedForm.DiagramFil(T: TTilkobling): string;
begin
  { Ved siden av SQL-boken for databasen, med samme navn. }
  Result := '';
  if T <> nil then
    Result := ChangeFileExt(DbEksempelFil(T), '.diagram');
end;

procedure THovedForm.DiagramEndret(Sender: TObject);
begin
  if (Aktiv = nil) or (DiagramFor <> Aktiv) then
    Exit;
  try
    DiagramVis.Diagram.SkrivFil(DiagramFil(Aktiv));
  except
    on E: Exception do
      SettStatus(Format(sFKunneIkkeLagrePlasseringen, [EnLinje(E.Message)]));
  end;
end;

procedure THovedForm.FyllSammenlign;
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    for I := 0 to Tilkoblinger.Count - 1 do
      L.Add(TTilkobling(Tilkoblinger[I]).Navn);
    SammenlignVis.SettTilkoblinger(L);
  finally
    L.Free;
  end;
  if (SammenlignVis.KomboA.ItemIndex < 0) and (Aktiv <> nil) then
    SammenlignVis.VelgA(Aktiv.Navn);
end;

function THovedForm.SammenlignKoble(Indeks: Integer; MaalDb: TIBDatabase): Boolean;
var
  T: TTilkobling;
begin
  { Sammenligningen kobler til selv, uten å røre tilkoblingen i treet. }
  Result := False;
  if (Indeks < 0) or (Indeks >= Tilkoblinger.Count) then
    Exit;
  T := TTilkobling(Tilkoblinger[Indeks]);
  if T.Passord = '' then
  begin
    if not RedigerTilkobling(T, Format(sFPassordFor, [T.Navn])) then
      Exit;
    SkrivTilkoblinger;
  end;
  MaalDb.DatabaseName := T.Sti;
  MaalDb.Params.Clear;
  MaalDb.Params.Add('user_name=' + T.Bruker);
  MaalDb.Params.Add('password=' + T.Passord);
  if T.Tegnsett <> '' then
    MaalDb.Params.Add('lc_ctype=' + T.Tegnsett);
  Result := True;
end;

procedure THovedForm.SammenlignSkript(const Tekst, NavnB: string; Antall: Integer);
var
  Hvor: string;
begin
  { Skriptet merkes, så F9 kjører bare det, ikke resten av SQL-vinduet. }
  if Pos('¤', Tekst) = 0 then
    SettInnForslag('¤' + Tekst + '¤')
  else
    SettInnForslag(Tekst);
  if (Aktiv <> nil) and (Aktiv.Navn = NavnB) and DB.Connected then
    Hvor := Format(sFDuErKobletTilSaF9, [NavnB])
  else
    Hvor := Format(sFKobleTilForDuKjorerDet, [NavnB]);
  SettStatus(Format(sFSkriptetSetningerErLagtNederstI,
    [Antall, Hvor]));
end;

procedure THovedForm.SammenlignClick(Sender: TObject);
begin
  if MenyTilkobling = nil then
    Exit;
  Sider.ActivePage := SideSammenlign;
  FyllSammenlign;
  SammenlignVis.VelgA(MenyTilkobling.Navn);
  SettStatus(Format(sFVelgDatabasenSkalSammenlignesMedB, [MenyTilkobling.Navn]));
end;

procedure THovedForm.DiagramLesInn(Sender: TObject);
begin
  LagDiagram;
end;

procedure THovedForm.DiagramFkSql(const Fra, FraFelt, Til, TilFelt: string);
var
  Navn, Tekst: string;
begin
  { En gjettet relasjon gjøres til en ekte fremmednøkkel. Ingenting kjøres. }
  Navn := Copy('FK_' + Fra + '_' + FraFelt, 1, 31);
  Tekst := '-- ' + Format(sQFkFraDiagram, [Fra + '.' + FraFelt, Til + '.' + TilFelt]) +
    LineEnding + LineEnding +
    '-- ' + sQFkSteg1 +
    LineEnding +
    'select f.' + SqlNavn(FraFelt) + ', count(*) from ' + SqlNavn(Fra) + ' f' + LineEnding +
    'where f.' + SqlNavn(FraFelt) + ' is not null' + LineEnding +
    '  and not exists (select 1 from ' + SqlNavn(Til) + ' t where t.' + SqlNavn(TilFelt) +
    ' = f.' + SqlNavn(FraFelt) + ')' + LineEnding +
    'group by 1;' + LineEnding + LineEnding +
    '-- ' + sQFkSteg2 +
    LineEnding +
    'alter table ' + SqlNavn(Fra) + ' add constraint ¤' + Navn + '¤' + LineEnding +
    '  foreign key (' + SqlNavn(FraFelt) + ') references ' + SqlNavn(Til) + ' (' +
    SqlNavn(TilFelt) + ');';
  Sider.ActivePage := SideSQL;
  SettInnForslag(Tekst);
end;

procedure THovedForm.VisIDiagramClick(Sender: TObject);
var
  Navn: string;
begin
  if (MenyNode = nil) or (MenyNode.Data = nil) or not DB.Connected then
    Exit;
  Navn := TNodeInfo(MenyNode.Data).Navn;
  Sider.ActivePage := SideDiagram;
  if DiagramFor <> Aktiv then
    LagDiagram;
  if DiagramVis.Diagram.Finn(Navn) <> nil then
    DiagramVis.VisUtsnitt(Navn)
  else
    SettStatus(Format(sFFinnesIkkeIDiagrammet, [Navn]));
end;

procedure THovedForm.DiagramClick(Sender: TObject);
begin
  { Fra menyen: tegn på nytt, for eksempel etter endringer i tabellene. }
  if MenyTilkobling <> Aktiv then
    Exit;
  Sider.ActivePage := SideDiagram;
  LagDiagram;
end;

procedure THovedForm.GjorRedigerbar(const Tabell: string);
var
  I: Integer;
  Md: IMetaData;
  Kol: IColumnMetaData;
  Felt: TField;
  Info, Pk: TStringList;
  Navn, Sql, Hvor: string;
  Q2: TIBSQL;
  Alle: Boolean;
begin
  IkkeRedigerbar;
  if (Tabell = '') or not Q.Active or (Q.StmtHandle = nil) then
    Exit;
  { Bare vanlige tabeller, ikke views eller systemtabeller. }
  if EnVerdi('select iif(rdb$view_blr is null and coalesce(rdb$system_flag, 0) = 0, 1, 0) ' +
    'from rdb$relations where rdb$relation_name = ' + SqlStreng(Tabell)) <> '1' then
    Exit;
  Info := TStringList.Create;
  Pk := nil;
  try
    { Felter som ikke kan skrives: beregnede og «generated always as identity». }
    try
      Q2 := Sporring('select trim(rf.rdb$field_name), iif(f.rdb$computed_blr is not null or ' +
        'rf.rdb$identity_type = 0, 1, 0) from rdb$relation_fields rf ' +
        'join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' +
        'where rf.rdb$relation_name = ' + SqlStreng(Tabell));
    except
      { Eldre Firebird uten identity-kolonner. }
      Q2 := Sporring('select trim(rf.rdb$field_name), iif(f.rdb$computed_blr is not null, 1, 0) ' +
        'from rdb$relation_fields rf join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' +
        'where rf.rdb$relation_name = ' + SqlStreng(Tabell));
    end;
    try
      while not Q2.EOF do
      begin
        Info.Values[Q2.Fields[0].AsString] := Q2.Fields[1].AsString;
        Q2.Next;
      end;
    finally
      Q2.Free;
    end;
    Md := Q.StmtHandle.MetaData;
    for I := 0 to Md.Count - 1 do
    begin
      Kol := Md[I];
      Navn := Kol.GetName;
      if Navn = 'IBX_INTERNAL_DBKEY' then
        Continue;
      Felt := Q.FindField(Navn);
      if Felt = nil then
        Continue;
      if (Kol.GetRelationName = Tabell) and (Kol.GetSQLName <> '') and
         (Info.Values[Kol.GetSQLName] = '0') and ErEnkeltNavn(Navn) and
         (RedigerKolonner.IndexOfName(Navn) < 0) then
      begin
        RedigerKolonner.Values[Navn] := Kol.GetSQLName;
        Felt.ReadOnly := False;
        Felt.OnChange := FeltEndret;
      end
      else
        Felt.ReadOnly := True;
    end;
    if RedigerKolonner.Count = 0 then
      Exit;
    { Raden finnes med primærnøkkelen hvis alle feltene i den er med,
      ellers med Firebirds radnummer (RDB$DB_KEY). }
    Pk := ListeFraSql('select trim(s.rdb$field_name) from rdb$relation_constraints rc ' +
      'join rdb$index_segments s on s.rdb$index_name = rc.rdb$index_name ' +
      'where rc.rdb$relation_name = ' + SqlStreng(Tabell) +
      ' and rc.rdb$constraint_type = ''PRIMARY KEY'' order by s.rdb$field_position');
    Alle := Pk.Count > 0;
    Hvor := '';
    for I := 0 to Pk.Count - 1 do
    begin
      Navn := '';
      if RedigerKolonner.IndexOfName(Pk[I]) >= 0 then
        Navn := Pk[I]
      else
      begin
        { Feltet kan ha et annet navn i resultatet (alias). }
        for Felt in Q.Fields do
          if RedigerKolonner.Values[Felt.FieldName] = Pk[I] then
            Navn := Felt.FieldName;
      end;
      if Navn = '' then
      begin
        Alle := False;
        Break;
      end;
      RedigerNokler.Values[Navn] := Pk[I];
      if Hvor <> '' then
        Hvor := Hvor + ' and ';
      Hvor := Hvor + SqlNavn(Pk[I]) + ' = :OLD_' + Navn;
    end;
    if not Alle then
    begin
      RedigerNokler.Clear;
      for I := 0 to Pk.Count - 1 do
        RedigerNokler.Values[Pk[I]] := Pk[I];
      if Q.FieldDefs.IndexOf('IBX_INTERNAL_DBKEY') < 0 then
      begin
        { Uten primærnøkkel i resultatet trengs radnummeret. Det er med når
          Fbverktoy har lagt det til (DbKeySql). }
        if Pos('IBX_INTERNAL_DBKEY', UpperCase(Q.SQL.Text)) = 0 then
          Exit;
      end;
      Hvor := 'rdb$db_key = :IBX_INTERNAL_DBKEY';
      BrukerDbKey := True;
    end
    else
      BrukerDbKey := False;
    RedigerHvor := Hvor;
    RedigerTabell := Tabell;
    Sql := 'delete from ' + SqlNavn(Tabell) + ' where ' + Hvor;
    Oppdatering.DeleteSQL.Text := Sql;
    Oppdatering.ModifySQL.Text := 'update ' + SqlNavn(Tabell) + ' set ' +
      SqlNavn(RedigerKolonner.ValueFromIndex[0]) + ' = :' + RedigerKolonner.Names[0] + ' where ' + Hvor;
    Oppdatering.InsertSQL.Text := 'insert into ' + SqlNavn(Tabell) + ' default values';
    Q.UpdateObject := Oppdatering;
    Rutenett.ReadOnly := False;
    Rutenett.Options := Rutenett.Options - [dgRowSelect, dgConfirmDelete] + [dgEditing];
  finally
    Info.Free;
    Pk.Free;
  end;
end;

procedure THovedForm.FeltEndret(Sender: TField);
begin
  if ForPost.IndexOf(Sender.FieldName) < 0 then
    ForPost.Add(Sender.FieldName);
end;

procedure THovedForm.QForPost(DataSet: TDataSet);
var
  I: Integer;
  Navn, Kol, Mal, Verdier, Retur, Gml, Ny: string;
begin
  { Lager setningen for akkurat denne lagringen: bare feltene som er endret
    (update), eller som har verdi (insert), så standardverdier, identity og
    triggere virker som når du skriver SQL selv. }
  if RedigerTabell = '' then
    Exit;
  Retur := '';
  for I := 0 to RedigerKolonner.Count - 1 do
  begin
    if Retur <> '' then
      Retur := Retur + ', ';
    Retur := Retur + SqlNavn(RedigerKolonner.ValueFromIndex[I]) + ' as ' + RedigerKolonner.Names[I];
  end;
  if DataSet.State = dsInsert then
  begin
    PostArt := 1;
    Mal := '';
    Verdier := '';
    for I := 0 to RedigerKolonner.Count - 1 do
    begin
      Navn := RedigerKolonner.Names[I];
      if not DataSet.FieldByName(Navn).IsNull then
      begin
        if Mal <> '' then
        begin
          Mal := Mal + ', ';
          Verdier := Verdier + ', ';
        end;
        Mal := Mal + SqlNavn(RedigerKolonner.ValueFromIndex[I]);
        Verdier := Verdier + ':' + Navn;
      end;
    end;
    if Mal = '' then
      Oppdatering.InsertSQL.Text := 'insert into ' + SqlNavn(RedigerTabell) + ' default values returning ' + Retur
    else
      Oppdatering.InsertSQL.Text := 'insert into ' + SqlNavn(RedigerTabell) + ' (' + Mal + ') values (' +
        Verdier + ') returning ' + Retur;
  end
  else if DataSet.State = dsEdit then
  begin
    PostArt := 0;
    if BrukerDbKey and (NyeRader.IndexOf(IntToStr(DataSet.RecNo)) >= 0) then
    begin
      MessageDlg(Format(sFDenneRadenBleLagtTilNa, [RedigerTabell]), mtInformation, [mbOK], 0);
      DataSet.Cancel;
      Abort;
    end;
    Mal := '';
    for I := 0 to ForPost.Count - 1 do
    begin
      Kol := RedigerKolonner.Values[ForPost[I]];
      if Kol = '' then
        Continue;
      if Mal <> '' then
        Mal := Mal + ', ';
      Mal := Mal + SqlNavn(Kol) + ' = :' + ForPost[I];
      { Nøkkelfelt som endres, vises ved Commit. }
      if RedigerNokler.IndexOfName(ForPost[I]) >= 0 then
      begin
        Gml := VarToStr(DataSet.FieldByName(ForPost[I]).OldValue);
        Ny := DataSet.FieldByName(ForPost[I]).AsString;
        if Gml <> Ny then
          NokkelEndringer.Add(RedigerTabell + '.' + Kol + ': ' + Gml + ' → ' + Ny);
      end;
    end;
    if Mal = '' then
      Mal := SqlNavn(RedigerKolonner.ValueFromIndex[0]) + ' = :' + RedigerKolonner.Names[0];
    Oppdatering.ModifySQL.Text := 'update ' + SqlNavn(RedigerTabell) + ' set ' + Mal +
      ' where ' + RedigerHvor;
  end;
end;

procedure THovedForm.QEtterPost(DataSet: TDataSet);
var
  I: Integer;
  Nr: string;
begin
  if RedigerTabell = '' then
    Exit;
  Nr := IntToStr(DataSet.RecNo);
  if PostArt = 1 then
  begin
    NyeRader.Add(Nr);
    for I := 0 to DataSet.FieldCount - 1 do
      EndredeCeller.Add(Nr + '|' + DataSet.Fields[I].FieldName);
    TellEndring(RedigerTabell, 1);
  end
  else
  begin
    for I := 0 to ForPost.Count - 1 do
      if EndredeCeller.IndexOf(Nr + '|' + ForPost[I]) < 0 then
        EndredeCeller.Add(Nr + '|' + ForPost[I]);
    if ForPost.Count > 0 then
      TellEndring(RedigerTabell, 0);
  end;
  ForPost.Clear;
  Ulagret := True;
  Rutenett.Invalidate;
  OppdaterKnapper;
  SettStatus(EndringsLinje);
end;

procedure THovedForm.QEtterAvbryt(DataSet: TDataSet);
begin
  ForPost.Clear;
end;

procedure THovedForm.QForSletting(DataSet: TDataSet);
begin
  if RedigerTabell = '' then
    Abort;
  if BrukerDbKey and (NyeRader.IndexOf(IntToStr(DataSet.RecNo)) >= 0) then
  begin
    MessageDlg(sFDenneRadenBleLagtTilNa2, mtInformation, [mbOK], 0);
    Abort;
  end;
  if MessageDlg(Format(sFSletteDenneRadenIDenEr, [RedigerTabell]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Abort;
  SlettetNr := DataSet.RecNo;
end;

procedure THovedForm.QEtterSletting(DataSet: TDataSet);
var
  I, P, Nr: Integer;
  Ny: TStringList;
begin
  { Radnumrene under den slettede raden flyttes én opp. }
  Ny := TStringList.Create;
  try
    for I := 0 to EndredeCeller.Count - 1 do
    begin
      P := Pos('|', EndredeCeller[I]);
      Nr := StrToIntDef(Copy(EndredeCeller[I], 1, P - 1), 0);
      if Nr = SlettetNr then
        Continue;
      if Nr > SlettetNr then
        Dec(Nr);
      Ny.Add(IntToStr(Nr) + Copy(EndredeCeller[I], P, MaxInt));
    end;
    EndredeCeller.Assign(Ny);
    Ny.Clear;
    for I := 0 to NyeRader.Count - 1 do
    begin
      Nr := StrToIntDef(NyeRader[I], 0);
      if Nr = SlettetNr then
        Continue;
      if Nr > SlettetNr then
        Dec(Nr);
      Ny.Add(IntToStr(Nr));
    end;
    NyeRader.Assign(Ny);
  finally
    Ny.Free;
  end;
  TellEndring(RedigerTabell, 2);
  Ulagret := True;
  Rutenett.Invalidate;
  OppdaterKnapper;
  SettStatus(EndringsLinje);
end;

procedure THovedForm.QForLukking(DataSet: TDataSet);
begin
  { En celle som er under redigering, lagres før resultatet lukkes. }
  if DataSet.State in [dsEdit, dsInsert] then
  begin
    if DataSet.Modified then
      DataSet.Post
    else
      DataSet.Cancel;
  end;
end;

procedure THovedForm.TellEndring(const Tabell: string; Art: Integer);
var
  Deler: TStringList;
  I: Integer;
begin
  { GridEndringer: TABELL=endret,ny,slettet }
  Deler := TStringList.Create;
  try
    Deler.CommaText := GridEndringer.Values[Tabell];
    while Deler.Count < 3 do
      Deler.Add('0');
    I := StrToIntDef(Deler[Art], 0) + 1;
    Deler[Art] := IntToStr(I);
    GridEndringer.Values[Tabell] := Deler.CommaText;
  finally
    Deler.Free;
  end;
end;

function THovedForm.EndringsLinje: string;
var
  I: Integer;
  Deler: TStringList;
  Del: string;
begin
  Result := '';
  Deler := TStringList.Create;
  try
    for I := 0 to GridEndringer.Count - 1 do
    begin
      Deler.CommaText := GridEndringer.ValueFromIndex[I];
      while Deler.Count < 3 do
        Deler.Add('0');
      Del := '';
      if Deler[0] <> '0' then
        Del := Format(sQEndret, [Deler[0]]);
      if Deler[1] <> '0' then
      begin
        if Del <> '' then
          Del := Del + ', ';
        if Deler[1] = '1' then
          Del := Del + Format(sQNy, [Deler[1]])
        else
          Del := Del + Format(sQNye, [Deler[1]]);
      end;
      if Deler[2] <> '0' then
      begin
        if Del <> '' then
          Del := Del + ', ';
        Del := Del + Format(sQSlettet, [Deler[2]]);
      end;
      if Result <> '' then
        Result := Result + LineEnding;
      Result := Result + GridEndringer.Names[I] + ': ' + Del;
    end;
  finally
    Deler.Free;
  end;
  if Result <> '' then
    Result := StringReplace(Result, LineEnding, ';  ', [rfReplaceAll]) + sQIkkeLagret;
end;

function THovedForm.Henvisninger(const Tabell: string; Slettet, NokkelEndret: Boolean): string;
var
  Q2: TIBSQL;
  Regel: string;
begin
  { Fremmednøkler i andre tabeller som peker på Tabell, og hva som skjer med dem. }
  Result := '';
  Q2 := Sporring('select trim(fk.rdb$relation_name) tabell, trim(fk.rdb$constraint_name) navn, ' +
    'trim(rc.rdb$update_rule) oppd, trim(rc.rdb$delete_rule) slett ' +
    'from rdb$relation_constraints pk ' +
    'join rdb$ref_constraints rc on rc.rdb$const_name_uq = pk.rdb$constraint_name ' +
    'join rdb$relation_constraints fk on fk.rdb$constraint_name = rc.rdb$constraint_name ' +
    'where pk.rdb$relation_name = ' + SqlStreng(Tabell) + ' order by 1, 2');
  try
    while not Q2.EOF do
    begin
      if NokkelEndret then
      begin
        Regel := Q2.FieldByName('OPPD').AsString;
        if Regel = 'CASCADE' then
          Result := Result + '  ' + Q2.FieldByName('TABELL').AsString + ' (' + Q2.FieldByName('NAVN').AsString +
            '): ' + sQOnUpdateCascade + LineEnding
        else if (Regel = 'SET NULL') or (Regel = 'SET DEFAULT') then
          Result := Result + '  ' + Q2.FieldByName('TABELL').AsString + ' (' + Q2.FieldByName('NAVN').AsString +
            '): on update ' + LowerCase(Regel) + LineEnding;
      end;
      if Slettet then
      begin
        Regel := Q2.FieldByName('SLETT').AsString;
        if Regel = 'CASCADE' then
          Result := Result + '  ' + Q2.FieldByName('TABELL').AsString + ' (' + Q2.FieldByName('NAVN').AsString +
            '): ' + sQOnDeleteCascade + LineEnding
        else if (Regel = 'SET NULL') or (Regel = 'SET DEFAULT') then
          Result := Result + '  ' + Q2.FieldByName('TABELL').AsString + ' (' + Q2.FieldByName('NAVN').AsString +
            '): on delete ' + LowerCase(Regel) + LineEnding;
      end;
      Q2.Next;
    end;
  finally
    Q2.Free;
  end;
end;

function THovedForm.SporForCommit: Boolean;
var
  Tekst, Hvorfor, Tab: string;
  I: Integer;
  Deler: TStringList;
begin
  { Advarsel ved Commit når data er endret i rutenettet. True = gå videre. }
  Result := True;
  if GridEndringer.Count = 0 then
    Exit;
  Tekst := sQEndretData + LineEnding;
  Deler := TStringList.Create;
  try
    Tekst := Tekst + '  ' + StringReplace(EndringsLinje, sQIkkeLagret, '', []);
    Tekst := StringReplace(Tekst, ';  ', LineEnding + '  ', [rfReplaceAll]) + LineEnding;
    if NokkelEndringer.Count > 0 then
    begin
      Tekst := Tekst + LineEnding + sQNokkelfelt + LineEnding;
      for I := 0 to NokkelEndringer.Count - 1 do
        Tekst := Tekst + '  ' + NokkelEndringer[I] + LineEnding;
    end;
    Hvorfor := '';
    for I := 0 to GridEndringer.Count - 1 do
    begin
      Tab := GridEndringer.Names[I];
      Deler.CommaText := GridEndringer.ValueFromIndex[I];
      while Deler.Count < 3 do
        Deler.Add('0');
      try
        Hvorfor := Hvorfor + Henvisninger(Tab, Deler[2] <> '0',
          Pos(Tab + '.', NokkelEndringer.Text) > 0);
      except
      end;
    end;
    if Hvorfor <> '' then
      Tekst := Tekst + LineEnding + sQPavirker + LineEnding + Hvorfor;
  finally
    Deler.Free;
  end;
  Tekst := Tekst + LineEnding + sQCommitOgsaSql;
  Result := QuestionDlg(sFLagreEndringene, Tekst, mtConfirmation,
    [mrYes, sKnappCommit, 'IsDefault', mrCancel, sFAvbryt], 0) = mrYes;
end;

procedure THovedForm.GlemEndringer;
begin
  GridEndringer.Clear;
  NokkelEndringer.Clear;
  EndredeCeller.Clear;
  NyeRader.Clear;
  ForPost.Clear;
end;

procedure THovedForm.RutenettTegnCelle(Sender: TObject; const Rect: TRect; DataCol: Integer;
  Column: TColumn; State: TGridDrawState);
begin
  { Endrede celler får gul bakgrunn til Commit eller Rollback. }
  if (RedigerTabell <> '') and (EndredeCeller.Count > 0) and (Column.Field <> nil) and
     not (gdSelected in State) and
     (EndredeCeller.IndexOf(IntToStr(Q.RecNo) + '|' + Column.FieldName) >= 0) then
  begin
    { Cellen er allerede tegnet; fyll bakgrunnen og tegn teksten på nytt. }
    Rutenett.Canvas.Brush.Color := TColor($A0F0FF);
    Rutenett.Canvas.FillRect(Rect);
    Rutenett.DefaultDrawColumnCell(Rect, DataCol, Column, State);
  end;
end;

procedure THovedForm.NyRadClick(Sender: TObject);
begin
  if (RedigerTabell <> '') and Q.Active then
  begin
    Q.Append;
    Rutenett.SetFocus;
  end;
end;

procedure THovedForm.SlettRadClick(Sender: TObject);
begin
  if (RedigerTabell <> '') and Q.Active and not Q.IsEmpty then
    Q.Delete;
end;

function THovedForm.LagrePagaende: Boolean;
begin
  { Lagrer en rad som er under redigering. False hvis Firebird nekter. }
  Result := True;
  if Q.Active and (Q.State in [dsEdit, dsInsert]) then
    try
      if Q.Modified then
        Q.Post
      else
        Q.Cancel;
    except
      on E: Exception do
      begin
        MessageDlg(Format(sFRadenKunneIkkeLagres, [E.Message]), mtError, [mbOK], 0);
        Result := False;
      end;
    end;
end;

{ --------------------------------------------------------------------------
  Overvåking under System: hvem som er koblet til, åpne transaksjoner og
  spørringer som kjører, fra Firebirds MON$-tabeller. MON$-dataene står
  stille gjennom en transaksjon, så hver lesing får sin egen.
  -------------------------------------------------------------------------- }

function TidTekst(Sek: Int64): string;
begin
  if Sek < 0 then
    Sek := 0;
  if Sek < 60 then
    Result := IntToStr(Sek) + ' s'
  else if Sek < 3600 then
    Result := IntToStr(Sek div 60) + ' min'
  else if Sek < 86400 then
    Result := Format(sQTimerMin, [Sek div 3600, (Sek mod 3600) div 60])
  else
    Result := Format(sQDogner, [Sek div 86400, (Sek mod 86400) div 3600]);
end;

function IsolasjonTekst(Iso: Integer): string;
begin
  case Iso of
    0: Result := 'consistency';
    1: Result := 'snapshot';
    2: Result := 'read committed';
    3: Result := 'read committed no record_version';
    4: Result := 'read committed read consistency';
  else
    Result := Format(sQIsolasjon, [Iso]);
  end;
end;

function THovedForm.NyOvTransaksjon: TIBTransaction;
begin
  Result := TIBTransaction.Create(nil);
  Result.DefaultDatabase := DB;
  Result.Params.Add('read_committed');
  Result.Params.Add('rec_version');
  Result.Params.Add('nowait');
  Result.StartTransaction;
end;

function THovedForm.OvSporring(Tr: TIBTransaction; const Sql: string): TIBSQL;
begin
  Result := TIBSQL.Create(nil);
  try
    Result.Database := DB;
    Result.Transaction := Tr;
    Result.SQL.Text := Sql;
    Result.ExecQuery;
  except
    Result.Free;
    raise;
  end;
end;

procedure THovedForm.LastOvervaking(Node: TTreeNode);
var
  Info, AInfo: TNodeInfo;
  Tr: TIBTransaction;
  S: TIBSQL;
  Tilk, ANode, N, DbN: TTreeNode;
  Noder: TStringList;
  Navn, Hvor, Tekst, Def, Eldste, Hvem: string;
  Antall, Interne, Neste, Oat, Ost, Ot, Sek: Int64;
  Ny: Boolean;

  function Felt(const F: string): string;
  begin
    if S.FieldByName(F).IsNull then
      Result := ''
    else
      Result := Trim(S.FieldByName(F).AsString);
  end;

  function Tid(const F: string): string;
  begin
    if S.FieldByName(F).IsNull then
      Result := ''
    else
      Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', S.FieldByName(F).AsDateTime);
  end;

  function Linje(const Etikett, Verdi: string): string;
  begin
    { Tomme verdier (lokal tilkobling har verken adresse eller program) utelates. }
    if (Verdi = '') or (Verdi = 'NONE') then
      Result := ''
    else
      Result := Etikett + Verdi + LineEnding;
  end;

begin
  Info := TNodeInfo(Node.Data);
  if Info.Lastet then
    Exit;
  Screen.Cursor := crHourGlass;
  Tre.Items.BeginUpdate;
  Noder := TStringList.Create;
  Tr := nil;
  try
    Node.DeleteChildren;
    try
      Tr := NyOvTransaksjon;
      { Databasen: transaksjonstellere og innstillinger. }
      S := OvSporring(Tr, 'select * from mon$database');
      try
        Neste := S.FieldByName('MON$NEXT_TRANSACTION').AsInt64;
        Oat := S.FieldByName('MON$OLDEST_ACTIVE').AsInt64;
        Ost := S.FieldByName('MON$OLDEST_SNAPSHOT').AsInt64;
        Ot := S.FieldByName('MON$OLDEST_TRANSACTION').AsInt64;
        Def := Format(sTDatabaseNesteTransaksjonEldsteAkti, [Felt('MON$DATABASE_NAME'), IntToStr(Neste), IntToStr(Oat), IntToStr(Neste - Oat), IntToStr(Ost), IntToStr(Ot), Felt('MON$SWEEP_INTERVAL'), Felt('MON$PAGE_SIZE'), Felt('MON$PAGES'), Felt('MON$PAGE_BUFFERS'), Felt('MON$ODS_MAJOR'), Felt('MON$ODS_MINOR'), BoolToStr(Felt('MON$FORCED_WRITES') = '1', sTPa, sTAv), BoolToStr(Felt('MON$READ_ONLY') = '1', sTJa, sTNei), Tid('MON$CREATION_DATE')]);
      finally
        S.Free;
      end;
      { Hvem holder den eldste aktive transaksjonen? Den hindrer opprydding. }
      Eldste := '';
      try
        S := OvSporring(Tr, 'select trim(a.mon$user) bruker, coalesce(a.mon$remote_process, '''') prosess, ' +
          'coalesce(a.mon$remote_address, '''') adresse, ' +
          'datediff(second from t.mon$timestamp to current_timestamp) sek ' +
          'from mon$transactions t join mon$attachments a on a.mon$attachment_id = t.mon$attachment_id ' +
          'where t.mon$transaction_id = ' + IntToStr(Oat));
        try
          if not S.EOF then
          begin
            Hvem := Felt('BRUKER');
            if Felt('PROSESS') <> '' then
              Hvem := Hvem + ' i ' + ExtractFileName(StringReplace(Felt('PROSESS'), '\', '/', [rfReplaceAll]));
            if Felt('ADRESSE') <> '' then
              Hvem := Format(sTFra, [Hvem, Felt('ADRESSE')]);
            Eldste := Format(sTEldsteAktiveTransaksjonErApnetAv, [IntToStr(Oat), Hvem, TidTekst(S.FieldByName('SEK').AsInt64)]);
          end;
        finally
          S.Free;
        end;
      except
      end;
      if Eldste <> '' then
        Def := Def + LineEnding + Eldste + LineEnding;
      if Neste - Oat > 20000 then
        Def := Format(sTAvstandenMellomNesteOgEldsteAktive, [Def]);
      Tekst := Format(sTTransaksjonerNesteEldsteAktiveBak, [IntToStr(Neste), IntToStr(Oat), IntToStr(Neste - Oat)]);
      if Neste - Oat > 20000 then
        Tekst := Tekst + '  ⚠';
      DbN := Detalj(Node, Tekst, ikDatabase,
        sTTransaksjonstellerneStorAvstandBet, Def);

      { Tilkoblingene. Ny Firebird har flere felter; eldre får færre. }
      Tilk := Detalj(Node, sTTilkoblinger, ikBrukere, sTHvemSomErKobletTilDatabasen);
      Antall := 0;
      Interne := 0;
      try
        S := OvSporring(Tr, 'select a.*, iif(a.mon$attachment_id = current_connection, 1, 0) meg, ' +
          'datediff(second from a.mon$timestamp to current_timestamp) sek, ' +
          'io.mon$page_reads lesinger, io.mon$page_writes skrivinger, io.mon$page_fetches fetches ' +
          'from mon$attachments a left join mon$io_stats io on io.mon$stat_id = a.mon$stat_id ' +
          'order by 1');
      except
        S := OvSporring(Tr, 'select a.*, iif(a.mon$attachment_id = current_connection, 1, 0) meg, ' +
          'datediff(second from a.mon$timestamp to current_timestamp) sek, ' +
          'cast(null as bigint) lesinger, cast(null as bigint) skrivinger, cast(null as bigint) fetches ' +
          'from mon$attachments a order by 1');
      end;
      try
        while not S.EOF do
        begin
          { Firebirds egne (garbage collector, cache writer) telles bare. }
          if (S.FieldIndex['MON$SYSTEM_FLAG'] >= 0) and (Felt('MON$SYSTEM_FLAG') = '1') then
          begin
            Inc(Interne);
            S.Next;
            Continue;
          end;
          Inc(Antall);
          Navn := Felt('MON$USER');
          Hvor := Felt('MON$REMOTE_ADDRESS');
          if Hvor = '' then
            Hvor := sTLokal;
          Tekst := Navn + '  ·  ' + Hvor;
          if Felt('MON$REMOTE_PROCESS') <> '' then
            Tekst := Tekst + '  ·  ' + ExtractFileName(StringReplace(Felt('MON$REMOTE_PROCESS'), '\', '/', [rfReplaceAll]));
          Tekst := Tekst + '  ·  ' + TidTekst(S.FieldByName('SEK').AsInt64);
          Ny := Felt('MEG') = '1';
          if Ny then
            Tekst := Format(sTDeg, [Tekst]);
          Def := Linje(sTTilkobling, Felt('MON$ATTACHMENT_ID')) +
            Linje(sTBruker2, Navn) +
            Linje(sTRolle, Felt('MON$ROLE')) +
            Linje(sTAdresse, Felt('MON$REMOTE_ADDRESS'));
          if S.FieldIndex['MON$REMOTE_HOST'] >= 0 then
            Def := Def + Linje(sTMaskin, Felt('MON$REMOTE_HOST')) +
              Linje(sTOSBruker, Felt('MON$REMOTE_OS_USER'));
          Def := Def + Linje(sTProgram, Felt('MON$REMOTE_PROCESS')) +
            Linje(sTProsessID, Felt('MON$REMOTE_PID')) +
            Linje(sTProtokoll, Felt('MON$REMOTE_PROTOCOL'));
          if S.FieldIndex['MON$CLIENT_VERSION'] >= 0 then
            Def := Def + Linje(sTKlient, Felt('MON$CLIENT_VERSION'));
          if Felt('MON$REMOTE_ADDRESS') = '' then
            Def := Format(sTTilkoblingLokalFilInnebygdFirebird, [Def]);
          Def := Format(sTKobletTilSidenTilstand, [Def, Tid('MON$TIMESTAMP'), TidTekst(S.FieldByName('SEK').AsInt64), BoolToStr(Felt('MON$STATE') = '1', sTAktiv, sTVenter), Linje(sTSiderLest, Felt('LESINGER')), Linje(sTSiderSkrevet, Felt('SKRIVINGER')), Linje(sTFetches, Felt('FETCHES'))]);
          if Ny then
            Def := Format(sTDetteErFbverktoySinEgenTilkobling, [Def]);
          if Ny then
            ANode := Detalj(Tilk, Tekst, ikBrukere, sTDinEgenTilkobling, Def)
          else
            ANode := Detalj(Tilk, Tekst, ikBruker, sTHoyreklikkForAKobleDenFra, Def);
          AInfo := TNodeInfo(ANode.Data);
          AInfo.Handling := hnTilkoblingMon;
          AInfo.Verdi := S.FieldByName('MON$ATTACHMENT_ID').AsInt64;
          AInfo.HarVerdi := Ny;
          AInfo.Navn := Tekst;
          Noder.AddObject(Felt('MON$ATTACHMENT_ID'), ANode);
          S.Next;
        end;
      finally
        S.Free;
      end;
      Tekst := Format(sTTilkoblinger2, [IntToStr(Antall)]);
      if Interne > 0 then
        Tekst := Format(sTInterne, [Tekst, IntToStr(Interne)]);
      Tilk.Text := Tekst;

      { Åpne transaksjoner under tilkoblingen sin. Vår egen lesing hoppes over. }
      S := OvSporring(Tr, 'select t.mon$transaction_id id, t.mon$attachment_id tilk, ' +
        't.mon$isolation_mode iso, t.mon$read_only lese, t.mon$state tilstand, ' +
        't.mon$timestamp startet, datediff(second from t.mon$timestamp to current_timestamp) sek ' +
        'from mon$transactions t where t.mon$transaction_id <> current_transaction ' +
        'order by t.mon$timestamp');
      try
        while not S.EOF do
        begin
          ANode := nil;
          if Noder.IndexOf(Felt('TILK')) >= 0 then
            ANode := TTreeNode(Noder.Objects[Noder.IndexOf(Felt('TILK'))]);
          if ANode <> nil then
          begin
            Sek := S.FieldByName('SEK').AsInt64;
            Tekst := Format(sTTransaksjonApenI, [Felt('ID'), TidTekst(Sek), IsolasjonTekst(S.FieldByName('ISO').AsInteger)]);
            if Felt('LESE') = '1' then
              Tekst := Format(sTBareLesing, [Tekst]);
            if StrToInt64Def(Felt('ID'), 0) = Oat then
              Tekst := Format(sTEldsteAktive, [Tekst]);
            N := Detalj(ANode, Tekst, ikCommit, sTApenTransaksjon,
              Format(sTTransaksjonStartetSidenIsolasjonBa, [Felt('ID'), Tid('STARTET'), TidTekst(Sek), IsolasjonTekst(S.FieldByName('ISO').AsInteger), BoolToStr(Felt('LESE') = '1', sTJa, sTNei), BoolToStr(Felt('TILSTAND') = '1', sTAktiv, sTVenter)]));
            TNodeInfo(N.Data).Handling := hnTransaksjonMon;
          end;
          S.Next;
        end;
      finally
        S.Free;
      end;

      { Spørringer som kjører, og åpne spørringer der programmet ikke har hentet
        alle radene ennå (tilstand 2). }
      S := OvSporring(Tr, 'select s.mon$statement_id id, s.mon$attachment_id tilk, ' +
        's.mon$transaction_id tr, s.mon$state tilstand, ' +
        'datediff(second from s.mon$timestamp to current_timestamp) sek, s.mon$sql_text tekst ' +
        'from mon$statements s where s.mon$state <> 0 ' +
        'and not (s.mon$attachment_id = current_connection and s.mon$transaction_id = current_transaction) ' +
        'order by s.mon$timestamp');
      try
        while not S.EOF do
        begin
          ANode := nil;
          if Noder.IndexOf(Felt('TILK')) >= 0 then
            ANode := TTreeNode(Noder.Objects[Noder.IndexOf(Felt('TILK'))]);
          if ANode <> nil then
          begin
            Sek := S.FieldByName('SEK').AsInt64;
            if Felt('TILSTAND') = '2' then
              Tekst := sTApenVenterPaProgrammet
            else
              Tekst := sTKjorer;
            Tekst := Tekst + TidTekst(Sek) + ':  ' + EnLinje(UTF8Copy(S.FieldByName('TEKST').AsString, 1, 90));
            if Felt('TILSTAND') = '2' then
              N := Detalj(ANode, Tekst, ikKjor, sTSporringenErApenMenProgrammetHar, S.FieldByName('TEKST').AsString)
            else
              N := Detalj(ANode, Tekst, ikKjor, sTSporringenKjorerNaHoyreklikkForA,
                S.FieldByName('TEKST').AsString);
            TNodeInfo(N.Data).Handling := hnSporringMon;
            TNodeInfo(N.Data).Verdi := S.FieldByName('ID').AsInt64;
            ANode.Expanded := True;
          end;
          S.Next;
        end;
      finally
        S.Free;
      end;
      Tr.Commit;
      Tilk.Expanded := True;
      Info.Lastet := True;
      Info.Definisjon := Format(sTOvervakingTilkoblinger, [FormatDateTime('hh:nn:ss', Now), TNodeInfo(DbN.Data).Definisjon, IntToStr(Antall)]);
      if Interne > 0 then
        Info.Definisjon := Format(sTPlussInterneGarbageCollectorOgLign, [Info.Definisjon, IntToStr(Interne)]);
      Info.Definisjon := Format(sTBrukereSomIkkeErSYSDBAEller, [Info.Definisjon]);
      { Tidspunktet i noden viser at dette er et øyeblikksbilde. }
      Node.Text := Format(sFOvervaking, [FormatDateTime('hh:nn:ss', Now)]);
      SettStatus(Format(sFOvervakingTilkoblingerDobbeltklikk, [FormatDateTime('hh:nn:ss', Now), IntToStr(Antall)]));
    except
      on E: Exception do
      begin
        Node.DeleteChildren;
        Tre.Items.AddChild(Node, Format(sTFeil, [EnLinje(E.Message)]));
      end;
    end;
  finally
    if (Tr <> nil) and Tr.InTransaction then
      Tr.Rollback;
    Tr.Free;
    Noder.Free;
    Tre.Items.EndUpdate;
    Screen.Cursor := crDefault;
  end;
end;

procedure THovedForm.OppdaterOvervaking(Node: TTreeNode);
begin
  { Finn Overvåking-noden over og les den på nytt. }
  while (Node <> nil) and not ((Node.Data <> nil) and (TNodeInfo(Node.Data).Handling = hnOvervaking)) do
    Node := Node.Parent;
  if Node = nil then
    Exit;
  TNodeInfo(Node.Data).Lastet := False;
  Node.DeleteChildren;
  Tre.Items.AddChild(Node, '...');
  Node.Expand(False);
  Tre.Selected := Node;
end;

procedure THovedForm.KobleFraMonClick(Sender: TObject);
var
  Info: TNodeInfo;
  Tr: TIBTransaction;
  S: TIBSQL;
begin
  if (MenyNode = nil) or (MenyNode.Data = nil) then
    Exit;
  Info := TNodeInfo(MenyNode.Data);
  if Info.HarVerdi then
  begin
    ShowMessage(sFDetteErFbverktoySinEgenTilkobling);
    Exit;
  end;
  if QuestionDlg(sMKobleFra, Format(sFKobleFraDenneTilkoblingenArbeidSom, [Info.Navn]), mtWarning,
    [mrYes, sMKobleFra, mrCancel, sFAvbryt, 'IsDefault'], 0) <> mrYes then
    Exit;
  Tr := NyOvTransaksjon;
  try
    try
      S := OvSporring(Tr, 'delete from mon$attachments where mon$attachment_id = ' + IntToStr(Info.Verdi));
      S.Free;
      Tr.Commit;
      SettStatus(Format(sFTilkoblingErKobletFra, [IntToStr(Info.Verdi)]));
    except
      on E: Exception do
        MessageDlg(Format(sFKunneIkkeKobleFra, [E.Message]), mtError, [mbOK], 0);
    end;
  finally
    if Tr.InTransaction then
      Tr.Rollback;
    Tr.Free;
  end;
  OppdaterOvervaking(MenyNode);
end;

procedure THovedForm.AvbrytSporringClick(Sender: TObject);
var
  Info: TNodeInfo;
  Tr: TIBTransaction;
  S: TIBSQL;
begin
  if (MenyNode = nil) or (MenyNode.Data = nil) then
    Exit;
  Info := TNodeInfo(MenyNode.Data);
  if QuestionDlg(sFAvbrytSporringen, Format(sFAvbryteDenneSporringenProgrammetSo, [MenyNode.Text]), mtWarning,
    [mrYes, sFAvbrytSporringen, mrCancel, sFNei, 'IsDefault'], 0) <> mrYes then
    Exit;
  Tr := NyOvTransaksjon;
  try
    try
      S := OvSporring(Tr, 'delete from mon$statements where mon$statement_id = ' + IntToStr(Info.Verdi));
      S.Free;
      Tr.Commit;
      if Pos(sTApenVenterPaProgrammet, MenyNode.Text) = 1 then
        SettStatus(sFSporringenErAvbruttDenBlirStaende)
      else
        SettStatus(sFSporringenErAvbrutt);
    except
      on E: Exception do
        MessageDlg(Format(sFKunneIkkeAvbryte, [E.Message]), mtError, [mbOK], 0);
    end;
  finally
    if Tr.InTransaction then
      Tr.Rollback;
    Tr.Free;
  end;
  OppdaterOvervaking(MenyNode);
end;

procedure THovedForm.TreLukket(Sender: TObject; Node: TTreeNode);
begin
  { Overvåking leses på nytt hver gang den åpnes. }
  if (Node <> nil) and (Node.Data <> nil) and (TNodeInfo(Node.Data).Handling = hnOvervaking) and
     TNodeInfo(Node.Data).Lastet then
  begin
    TNodeInfo(Node.Data).Lastet := False;
    Node.DeleteChildren;
    Tre.Items.AddChild(Node, '...');
    Node.Text := sFOvervaking2;
  end;
end;

procedure THovedForm.OppdaterOvervakingClick(Sender: TObject);
begin
  OppdaterOvervaking(MenyNode);
end;

function ErPsqlKropp(const Tekst: string): Boolean;
var
  R: TRegExpr;
begin
  { Prosedyre, trigger, funksjon, pakke eller execute block med kropp. Uten
    SET TERM deles slike opp ved første ; inne i kroppen. }
  R := TRegExpr.Create('^((create\s+or\s+alter|create|alter|recreate)\s+' +
    '(procedure|trigger|function|package)\b|execute\s+block\b)');
  try
    R.ModifierI := True;
    Result := R.Exec(Trim(UtenLedendeKommentarer(Tekst)));
    if Result then
    begin
      R.Expression := '\b(as|begin)\b';
      Result := R.Exec(Tekst);
    end;
  finally
    R.Free;
  end;
end;

function FoerPunkt(A, B: TPoint): Boolean;
begin
  Result := (A.Y < B.Y) or ((A.Y = B.Y) and (A.X < B.X));
end;

function THovedForm.HeleTeksten(out Fra, Til: TPoint): Boolean;
var
  N: Integer;
begin
  { Det merkede, eller hele SQL-vinduet. True når noe er merket. }
  Result := SqlTekst.SelAvail;
  if Result then
  begin
    Fra := SqlTekst.BlockBegin;
    Til := SqlTekst.BlockEnd;
  end
  else
  begin
    N := SqlTekst.Lines.Count;
    Fra := Point(1, 1);
    if N = 0 then
      Til := Point(1, 1)
    else
      Til := Point(Length(SqlTekst.Lines[N - 1]) + 1, N);
  end;
end;

function THovedForm.SetningVedMarkor(out Liste: TSetninger; out Nr: Integer;
  out Psql: Boolean): Boolean;
var
  Fra, Til, P: TPoint;
  HarTerm: Boolean;
  I: Integer;
begin
  { Setningen markøren står i (eller rett etter). Teller hele vinduet. }
  Result := False;
  Nr := -1;
  Psql := False;
  Fra := Point(1, 1);
  if SqlTekst.Lines.Count = 0 then
    Exit;
  Til := Point(Length(SqlTekst.Lines[SqlTekst.Lines.Count - 1]) + 1, SqlTekst.Lines.Count);
  Liste := DelSkript(SqlTekst.Lines, Fra, Til, HarTerm);
  if Length(Liste) = 0 then
    Exit;
  { PSQL uten SET TERM: setningene kan ikke skilles sikkert. }
  if not HarTerm then
    for I := 0 to High(Liste) do
      if ErPsqlKropp(Liste[I].Tekst) then
        Psql := True;
  P := SqlTekst.LogicalCaretXY;
  Nr := High(Liste);
  for I := 0 to High(Liste) do
    if FoerPunkt(P, Liste[I].Slutt) then
    begin
      Nr := I;
      Break;
    end;
  { Markøren i blanke foran en setning hører til den forrige, hvis det finnes en. }
  if (Nr > 0) and FoerPunkt(P, Liste[Nr].Start) then
    Dec(Nr);
  Result := True;
end;

procedure THovedForm.KjorSQL;
var
  Fra, Til: TPoint;
  Liste: TSetninger;
  HarTerm, Psql: Boolean;
  I: Integer;
  Sql: string;
begin
  if Kjorer then
    Exit;
  if not DB.Connected then
  begin
    ShowMessage(sFIngenDatabaseErKobletTil);
    Exit;
  end;
  HeleTeksten(Fra, Til);
  Liste := DelSkript(SqlTekst.Lines, Fra, Til, HarTerm);
  if Length(Liste) = 0 then
    Exit;
  Psql := False;
  if not HarTerm then
    for I := 0 to High(Liste) do
      if ErPsqlKropp(Liste[I].Tekst) then
        Psql := True;
  if Psql then
  begin
    { PSQL uten SET TERM: hele teksten er én setning, som før. }
    if SqlTekst.SelAvail then
      Sql := SqlTekst.SelText
    else
      Sql := SqlTekst.Text;
    Sql := Trim(Sql);
    if (Sql <> '') and (Sql[Length(Sql)] = ';') then
      Delete(Sql, Length(Sql), 1);
    KjorEn(Trim(Sql), SqlStart);
  end
  else if (Length(Liste) = 1) and not Liste[0].SetTerm then
    KjorEn(Liste[0].Tekst, Liste[0].Start)
  else
    KjorSkript(Liste);
end;

procedure THovedForm.KjorSetningVedMarkor;
var
  Liste: TSetninger;
  Nr: Integer;
  Psql: Boolean;
begin
  if Kjorer then
    Exit;
  if not DB.Connected then
  begin
    ShowMessage(sFIngenDatabaseErKobletTil);
    Exit;
  end;
  if not SetningVedMarkor(Liste, Nr, Psql) then
    Exit;
  if Psql then
  begin
    { PSQL uten SET TERM: hele vinduet er én setning, som med F9. }
    KjorSQL;
    Exit;
  end;
  if Liste[Nr].SetTerm then
  begin
    SettStatus('SET TERM gjelder bare skript. Kjør hele skriptet med F9.');
    Exit;
  end;
  KjorEn(Liste[Nr].Tekst, Liste[Nr].Start);
end;

procedure THovedForm.KjorEn(const Sql: string; Start: TPoint);
var
  Ord, Full, Tab, Tekst, MedNokkel, RedTab: string;
  Foer, Etter: TTabellTall;
  Stats: TPerfCounters;
  Har: Boolean;
  Rader: Integer;
  TrDdl: TIBTransaction;
  S: TIBSQL;
begin
  if Sql = '' then
    Exit;
  if not LagrePagaende then
    Exit;
  Ord := ForsteOrd(UtenLedendeKommentarer(Sql));
  if ErDdl(Trim(UtenLedendeKommentarer(Sql))) then
  begin
    { DDL kjøres i en egen transaksjon som lagres med en gang, som i skript.
      Ulagrede dataendringer i hovedtransaksjonen røres ikke. }
    GlemForslag;
    SlippSporringer;
    TrDdl := TIBTransaction.Create(nil);
    S := TIBSQL.Create(nil);
    try
      try
        TrDdl.DefaultDatabase := DB;
        { nowait: står en ulagret endring i veien, kommer feilen med en gang
          i stedet for at programmet venter på seg selv. }
        TrDdl.Params.Add('nowait');
        S.Database := DB;
        S.Transaction := TrDdl;
        S.ParamCheck := False;
        S.SQL.Text := Sql;
        TrDdl.StartTransaction;
        S.ExecQuery;
        TrDdl.Commit;
        SettStatus(sFUtfortOgLagretEndringerIMetadata);
      except
        on E: Exception do
        begin
          if TrDdl.InTransaction then
            TrDdl.Rollback;
          SettStatus(Format(sFFeilIngentingErEndret, [EnLinje(E.Message)]));
          FlyttTilFeil(E.Message, Start);
          if Ulagret and ((Pos('in use', E.Message) > 0) or (Pos('lock conflict', E.Message) > 0)) then
            ShowMessage(Format(sFDuHarEndringerIDataSom, [E.Message]))
          else
            ShowMessage(E.Message);
        end;
      end;
    finally
      S.Free;
      TrDdl.Free;
    end;
    OppdaterKnapper;
    Exit;
  end;
  FillChar(Stats, SizeOf(Stats), 0);
  FillChar(Foer, SizeOf(Foer), 0);
  FillChar(Etter, SizeOf(Etter), 0);
  try
    try
      Q.Close;
      if not TR.Active then
        TR.StartTransaction;
      Q.SQL.Text := Sql;
      TaTabellTall(Foer);
      if (Ord = 'select') or (Ord = 'with') then
      begin
        IkkeRedigerbar;
        { En select fra én tabell kan redigeres. Radnummeret legges til i
          setningen som kjøres (ikke i vinduet); går det ikke, kjøres den som skrevet. }
        MedNokkel := DbKeySql(Sql, RedTab);
        if MedNokkel <> '' then
          try
            Q.SQL.Text := MedNokkel;
            Q.Open;
          except
            Q.Close;
            Q.SQL.Text := Sql;
            MedNokkel := '';
            Q.Open;
          end
        else
          Q.Open;
        Q.Last;
        Rader := Q.RecordCount;
        Q.First;
        Har := Q.GetPerfStatistics(Stats);
        Tekst := RaderTekst(Rader);
        if MedNokkel <> '' then
        begin
          try
            GjorRedigerbar(RedTab);
          except
            on E: Exception do
            begin
              IkkeRedigerbar;
              SettStatus(Format(sFKanIkkeRedigeres, [EnLinje(E.Message)]));
            end;
          end;
          if RedigerTabell <> '' then
            Tekst := Format(sFKanRedigeres, [Tekst]);
        end;
        Sider.ActivePage := SideSQL;
      end
      else
      begin
        Q.ExecSQL;
        Rader := Q.RowsAffected;
        Har := (Q.StmtHandle <> nil) and Q.StmtHandle.GetPerfStatistics(Stats);
        Ulagret := True;
        Tekst := Format(sFUtfort, [RaderTekst(Rader)]);
      end;
      TaTabellTall(Etter);
      if not Har then
        Har := TellereFra(Foer, Etter, Stats);
      Tab := TabellRapport(Foer, Etter, Sql, Full);
      VisPlan(Sql, PlanFra(Q.StmtHandle), True, Stats, Har, Rader, Tab);
      if Har then
        Tekst := Format(sFFetchesReads, [Tekst, SekunderTekst(Stats[psRealTime]), TallTekst(Stats[psFetches]), TallTekst(Stats[psReads])]);
      if Full <> '' then
        Tekst := Format(sFLeserHeleSePlan, [Tekst, Full]);
      SettStatus(Tekst);
    except
      on E: Exception do
      begin
        FlyttTilFeil(E.Message, Start);
        ShowMessage(E.Message);
      end;
    end;
  finally
    FriTabellTall(Foer);
    FriTabellTall(Etter);
  end;
  OppdaterKnapper;
end;

function THovedForm.SporOmFeil(Nr, Antall: Integer; const Melding: string): TModalResult;
begin
  Result := QuestionDlg(Format(sFFeilISetningAv, [IntToStr(Nr), IntToStr(Antall)]),
    Melding, mtError,
    [mrAbort, sFStopp, 'IsDefault', mrIgnore, sFFortsett, mrAll, sFFortsettVedAlleFeil], 0);
end;

procedure THovedForm.Logg(const Tekst: string);
begin
  LoggTekst.Lines.Add(Tekst);
end;

procedure THovedForm.KjorSkript(const Liste: TSetninger);
type
  TArt = (arVanlig, arSelect, arDdl, arCommit, arCommitBehold, arRollback, arHopp);
var
  I, Ok, Feil, Hoppet, Rader: Integer;
  Art: TArt;
  Kjerne, O1, O2, Kort, Svar, Merk: string;
  TrDdl: TIBTransaction;
  S: TIBSQL;
  T0, Tid0: QWord;
  AltFortsett, Stoppet, Vist: Boolean;
  Valg: TModalResult;
  Feilpunkt: Integer;
  Stt: TPerfCounters;
  Ekstra: string;

  function Klassifiser(const K: string; out Merknad: string): TArt;
  begin
    Merknad := '';
    O1 := Ordet(K, 1);
    O2 := Ordet(K, 2);
    if (O1 = 'select') or (O1 = 'with') then
      Result := arSelect
    else if (O1 = 'commit') then
    begin
      if (O2 = 'retain') or (Ordet(K, 3) = 'retain') then
        Result := arCommitBehold
      else
        Result := arCommit;
    end
    else if (O1 = 'rollback') and (O2 <> 'to') and (Ordet(K, 3) <> 'to') then
      Result := arRollback
    else if (O1 = 'create') and (O2 = 'database') then
    begin
      Result := arHopp;
      Merknad := sQCreateDatabase;
    end
    else if (O1 = 'drop') and (O2 = 'database') then
    begin
      Result := arHopp;
      Merknad := sQDropDatabase;
    end
    else if ErDdl(K) then
      Result := arDdl
    else if O1 = 'set' then
    begin
      if (O2 = 'generator') or (O2 = 'statistics') then
        Result := arDdl
      else if (O2 = 'time') or (O2 = 'decfloat') or (O2 = 'bind') or (O2 = 'session') or
        (O2 = 'role') or (O2 = 'trusted') or (O2 = 'search_path') or (O2 = 'optimize') then
        Result := arVanlig
      else if O2 = 'transaction' then
      begin
        Result := arHopp;
        Merknad := sQSetTransaction;
      end
      else
      begin
        Result := arHopp;
        Merknad := sQIsqlKommando;
      end;
    end
    else if (O1 = 'show') or (O1 = 'quit') or (O1 = 'exit') or (O1 = 'output') or
      (O1 = 'input') or (O1 = 'connect') or (O1 = 'help') or (O1 = 'edit') or
      (O1 = 'shell') or (O1 = 'blobdump') or (O1 = 'blobview') or (O1 = 'add') or (O1 = 'copy') then
    begin
      Result := arHopp;
      Merknad := sQIsqlKommando;
    end
    else
      Result := arVanlig;
  end;

  procedure SikreTr;
  begin
    if not TR.Active then
      TR.StartTransaction;
  end;

begin
  Kjorer := True;
  AvbrytSkript := False;
  OppdaterKnapper;
  LoggTekst.Lines.BeginUpdate;
  LoggTekst.Lines.Clear;
  LoggTekst.Lines.EndUpdate;
  Logg(Format(sFSkriptStartetSetningerEscAvbryter, [FormatDateTime('hh:nn:ss', Now), IntToStr(Length(Liste))]));
  Logg('');
  Ok := 0;
  Feil := 0;
  Hoppet := 0;
  AltFortsett := False;
  Stoppet := False;
  Vist := False;
  Feilpunkt := -1;
  Tid0 := GetTickCount64;
  TrDdl := TIBTransaction.Create(nil);
  Screen.Cursor := crHourGlass;
  try
    TrDdl.DefaultDatabase := DB;
    TrDdl.Params.Add('nowait');
    Q.Close;
    for I := 0 to High(Liste) do
    begin
      Application.ProcessMessages;
      if AvbrytSkript then
      begin
        Logg('');
        Logg(Format(sFAvbruttMedEscForSetning, [IntToStr(I + 1)]));
        Stoppet := True;
        Break;
      end;
      SettStatus(Format(sFKjorerSetningAvEscAvbryter, [I + 1, Length(Liste)]));
      Kort := EnLinje(UtenLedendeKommentarer(Liste[I].Tekst));
      if UTF8Length(Kort) > 60 then
        Kort := UTF8Copy(Kort, 1, 59) + '…';
      { Linjen der selve setningen begynner, etter kommentarer foran. }
      Kjerne := UtenLedendeKommentarer(Liste[I].Tekst);
      Rader := Liste[I].Start.Y;
      for T0 := 1 to Length(Liste[I].Tekst) - Length(Kjerne) do
        if Liste[I].Tekst[T0] = #10 then
          Inc(Rader);
      { Fyll ut etter antall tegn, ikke bytes, så kolonnene står rett med æøå og …. }
      Kort := Format(sLoggLinje, [I + 1, Rader]) + Kort +
        StringOfChar(' ', Max(1, 62 - UTF8Length(Kort)));
      if Liste[I].SetTerm then
      begin
        Logg(Format(sFSkilletegnByttet, [Kort]));
        Continue;
      end;
      Kjerne := Trim(UtenLedendeKommentarer(Liste[I].Tekst));
      Art := Klassifiser(Kjerne, Merk);
      Ekstra := '';
      T0 := GetTickCount64;
      try
        case Art of
          arHopp:
            begin
              Logg(Format(sFHoppetOver, [Kort, Merk]));
              Inc(Hoppet);
              Continue;
            end;
          arCommit:
            begin
              Q.Close;
              if TR.Active then
                TR.Commit;
              GlemEndringer;
              Ulagret := False;
              Svar := sFLagretCommit;
            end;
          arCommitBehold:
            begin
              if TR.Active then
                TR.CommitRetaining;
              GlemEndringer;
              Rutenett.Invalidate;
              Ulagret := False;
              Svar := sFLagretCommitRetain;
            end;
          arRollback:
            begin
              if Q.State in [dsEdit, dsInsert] then
                Q.Cancel;
              Q.Close;
              if TR.Active then
                TR.Rollback;
              GlemEndringer;
              Ulagret := False;
              Svar := sFRulletTilbake;
            end;
          arDdl:
            begin
              GlemForslag;
              SlippSporringer;
              { Som AUTODDL i isql: egen transaksjon som lagres med en gang. }
              S := TIBSQL.Create(nil);
              try
                S.Database := DB;
                S.Transaction := TrDdl;
                S.ParamCheck := False;
                TrDdl.StartTransaction;
                S.SQL.Text := Liste[I].Tekst;
                try
                  S.ExecQuery;
                  TrDdl.Commit;
                except
                  on E: Exception do
                  begin
                    if TrDdl.InTransaction then
                      TrDdl.Rollback;
                    if Ulagret and ((Pos('in use', E.Message) > 0) or (Pos('lock conflict', E.Message) > 0)) then
                      E.Message := E.Message + LineEnding + LineEnding +
                        sQIkkeLagretIVeien;
                    raise;
                  end;
                end;
              finally
                S.Free;
              end;
              Svar := sFOKLagret;
            end;
          arSelect:
            if I = High(Liste) then
            begin
              { Siste setning: resultatet vises i rutenettet. }
              SikreTr;
              IkkeRedigerbar;
              Q.SQL.Text := Liste[I].Tekst;
              Q.Open;
              Q.Last;
              Rader := Q.RecordCount;
              Q.First;
              Vist := True;
              if Q.GetPerfStatistics(Stt) then
              begin
                Ekstra := ', ' + TallTekst(Stt[psFetches]) + ' fetches';
                VisPlan(Liste[I].Tekst, PlanFra(Q.StmtHandle), True, Stt, True, Rader, '');
              end;
              Svar := Format(sFVisesIRutenettet, [RaderTekst(Rader)]);
            end
            else
            begin
              SikreTr;
              S := TIBSQL.Create(nil);
              try
                S.Database := DB;
                S.Transaction := TR;
                S.ParamCheck := False;
                S.SQL.Text := Liste[I].Tekst;
                S.Prepare;
                S.Statement.EnableStatistics(True);
                S.ExecQuery;
                Rader := 0;
                while not S.EOF do
                begin
                  Inc(Rader);
                  S.Next;
                end;
                if S.Statement.GetPerfStatistics(Stt) then
                  Ekstra := ', ' + TallTekst(Stt[psFetches]) + ' fetches';
              finally
                S.Free;
              end;
              Svar := RaderTekst(Rader);
            end;
        else
          begin
            SikreTr;
            S := TIBSQL.Create(nil);
            try
              S.Database := DB;
              S.Transaction := TR;
              S.ParamCheck := False;
              S.SQL.Text := Liste[I].Tekst;
              S.Prepare;
              S.Statement.EnableStatistics(True);
              S.ExecQuery;
              Rader := S.RowsAffected;
              if S.Statement.GetPerfStatistics(Stt) then
                Ekstra := ', ' + TallTekst(Stt[psFetches]) + ' fetches';
            finally
              S.Free;
            end;
            Ulagret := True;
            if Rader > 0 then
              Svar := Format(sFOK2, [RaderTekst(Rader)])
            else
              Svar := sFOK;
          end;
        end;
        Inc(Ok);
        Logg(Kort + Svar + Format('  %d ms', [GetTickCount64 - T0]) + Ekstra);
      except
        on E: Exception do
        begin
          Inc(Feil);
          Logg(Format(sFFEIL, [Kort]));
          Logg('            ' + StringReplace(Trim(E.Message), LineEnding,
            LineEnding + '            ', [rfReplaceAll]));
          if Feilpunkt < 0 then
            Feilpunkt := I;
          if not AltFortsett then
          begin
            Screen.Cursor := crDefault;
            Valg := SporOmFeil(I + 1, Length(Liste), E.Message);
            Screen.Cursor := crHourGlass;
            if Valg = mrAll then
              AltFortsett := True
            else if Valg <> mrIgnore then
            begin
              Logg('');
              Logg(Format(sFStoppetVedFeilISetning, [IntToStr(I + 1)]));
              Stoppet := True;
              Feilpunkt := I;
              if not FlyttTilFeil(E.Message, Liste[I].Start) then
              begin
                Sider.ActivePage := SideSQL;
                SqlTekst.LogicalCaretXY := Liste[I].Start;
                SqlTekst.EnsureCursorPosVisible;
              end;
              Break;
            end;
          end;
        end;
      end;
    end;
  finally
    Screen.Cursor := crDefault;
    TrDdl.Free;
    Kjorer := False;
  end;
  Logg('');
  Svar := Format(sFOKFeilHoppetOverS, [Ok, Feil, Hoppet,
    (GetTickCount64 - Tid0) / 1000]);
  Logg(Format(sFFerdig, [Svar]));
  if Ulagret then
    Logg(sFEndringerIDataErIkkeLagret);
  if Stoppet then
    SettStatus(Format(sFSkriptetStoppetSeLoggFanen, [Svar]))
  else
    SettStatus(Format(sFSkriptFerdig, [Svar]));
  if Stoppet and (Feilpunkt >= 0) then
    { Markøren står ved feilen i SQL-fanen. }
  else if Vist and (Feil = 0) then
    Sider.ActivePage := SideSQL
  else
    Sider.ActivePage := SideLogg;
  LoggTekst.CaretY := LoggTekst.Lines.Count;
  LoggTekst.EnsureCursorPosVisible;
  OppdaterKnapper;
  OppdaterVerktoy;
end;

procedure THovedForm.LogoDblClick(Sender: TObject);
var
  Server: string;
begin
  Server := '';
  if DB.Connected then
    try
      Server := EnVerdi('select rdb$get_context(''SYSTEM'', ''ENGINE_VERSION'') from rdb$database');
    except
      Server := '';
    end;
  VisOm(Server, DB.DatabaseName);
end;

procedure THovedForm.LogoMenyApnes(Sender: TObject);
var
  I: Integer;
  Sm: TMenuItem;
begin
  Sm := LogoBilde.PopupMenu.Items[2];
  for I := 0 to Sm.Count - 1 do
    Sm[I].Checked := Sm[I].Tag = Ord(SprakValg);
end;

procedure THovedForm.SprakClick(Sender: TObject);
begin
  VelgSprak(TSprakValg(TMenuItem(Sender).Tag));
end;

procedure THovedForm.ProfilerClick(Sender: TObject);
begin
  KjorMedProfiler;
end;

function THovedForm.GodtaProfilTabeller: Boolean;
begin
  Result := MessageDlg(sFProfileren,
    Format(sFForsteGangProfilerenBrukesLagerFir, [DB.DatabaseName]),
    mtWarning, [mbYes, mbNo], 0) = mrYes;
end;

procedure THovedForm.KjorMedProfiler;
var
  Liste: TSetninger;
  Nr, Rader: Integer;
  Psql: Boolean;
  Sql, Versjon, Feil: string;
  Tr: TIBTransaction;
  S: TIBSQL;
  Id: Int64;
  Start, Tid: QWord;
begin
  { Kjører én setning med profileren i Firebird 5 og viser målingene i
    Profil-fanen. Endringene setningen gjør, rulles tilbake. Målingene
    skrives av Firebird i en egen transaksjon, så de blir lagret likevel;
    etterpå slettes de, så tabellene ikke vokser. }
  if Kjorer then
    Exit;
  if not DB.Connected then
  begin
    ShowMessage(sFIngenDatabaseErKobletTil);
    Exit;
  end;
  if SqlTekst.SelAvail then
    Sql := SqlTekst.SelText
  else
  begin
    if not SetningVedMarkor(Liste, Nr, Psql) then
      Exit;
    if Psql then
      Sql := SqlTekst.Text
    else if Liste[Nr].SetTerm then
    begin
      SettStatus(sFSettMarkorenISetningenSomSkal);
      Exit;
    end
    else
      Sql := Liste[Nr].Tekst;
  end;
  Sql := Trim(Sql);
  if (Sql <> '') and (Sql[Length(Sql)] = ';') then
    Sql := Trim(Copy(Sql, 1, Length(Sql) - 1));
  if Sql = '' then
    Exit;
  if ErDdl(Trim(UtenLedendeKommentarer(Sql))) then
  begin
    SettStatus(sFProfilerenMalerKjoringIkkeDDLKjor);
    Exit;
  end;
  Versjon := EnVerdi('select rdb$get_context(''SYSTEM'', ''ENGINE_VERSION'') from rdb$database');
  if (Versjon = '') or not (Versjon[1] in ['5'..'9']) then
  begin
    SettStatus(Format(sFProfilerenFinnesFraFirebird5Denne, [Versjon]));
    Exit;
  end;
  if not LagrePagaende then
    Exit;
  if (EnVerdi('select count(*) from rdb$relations where rdb$relation_name = ''PLG$PROF_SESSIONS''') = '0') and
     not GodtaProfilTabeller then
    Exit;
  Feil := '';
  Rader := 0;
  Id := 0;
  Tid := 0;
  Screen.Cursor := crHourGlass;
  Tr := TIBTransaction.Create(nil);
  S := TIBSQL.Create(nil);
  try
    Tr.DefaultDatabase := DB;
    Tr.Params.Add('read_committed');
    Tr.Params.Add('rec_version');
    Tr.Params.Add('nowait');
    Tr.StartTransaction;
    S.Database := DB;
    S.Transaction := Tr;
    S.ParamCheck := False;
    try
      S.SQL.Text := 'select rdb$profiler.start_session(''Fbverktoy'') from rdb$database';
      S.ExecQuery;
      Id := S.Fields[0].AsInt64;
      S.Close;
      Start := GetTickCount64;
      try
        S.SQL.Text := Sql;
        S.ExecQuery;
        while not S.EOF do
        begin
          Inc(Rader);
          S.Next;
        end;
        S.Close;
      except
        on E: Exception do
          Feil := EnLinjeFeil(E.Message);
      end;
      Tid := GetTickCount64 - Start;
      S.SQL.Text := 'execute procedure rdb$profiler.finish_session(true)';
      S.ExecQuery;
      S.Close;
    finally
      if Tr.InTransaction then
        Tr.Rollback;
    end;
    { Målingene er skrevet i Firebirds egen transaksjon. }
    Tr.StartTransaction;
    try
      ProfilVis.Les(DB, Tr, Id, Sql, Tid, Rader, Feil);
    finally
      { Målingene er lest inn; de slettes også om lesingen feilet. Bare
        øktene Fbverktoy har laget, også rester etter et avbrudd. }
      S.SQL.Text := 'delete from plg$prof_sessions where description = ''Fbverktoy''';
      S.ExecQuery;
      S.Close;
      Tr.Commit;
    end;
    Sider.ActivePage := SideProfil;
    if Feil <> '' then
      SettStatus(Format(sFProfilertMenSetningenFeilet, [Feil]))
    else
      SettStatus(Format(sFProfilertPaMsEndringeneSetningenGj, [Tid]));
  except
    on E: Exception do
    begin
      if Tr.InTransaction then
        Tr.Rollback;
      SettStatus(Format(sFProfilerenFeilet, [EnLinjeFeil(E.Message)]));
    end;
  end;
  S.Free;
  Tr.Free;
  Screen.Cursor := crDefault;
end;

procedure THovedForm.KjorSetningClick(Sender: TObject);
begin
  KjorSetningVedMarkor;
end;

procedure THovedForm.SettStatus(const Tekst: string);
begin
  { Med SimplePanel = False vises ikke SimpleText, bare panelene. }
  Status.Panels[0].Text := Tekst;
end;

procedure THovedForm.OppdaterPosisjon;
var
  P, S: TPoint;
  Linje, Kolonne, Nr: Integer;
  Tekst, Foran: string;
  Liste: TSetninger;
  Psql: Boolean;
begin
  { Viser posisjonen slik Firebird ville oppgitt den i en feilmelding:
    linje fra starten av det som kjøres, kolonne i bytes, tab som 1. }
  if (Status = nil) or (Status.Panels.Count < 2) or (SqlTekst = nil) then
    Exit;
  P := SqlTekst.LogicalCaretXY;
  S := SqlStart;
  Foran := '';
  { I et skript regner Firebird fra starten av hver setning. }
  if not SqlTekst.SelAvail and (SqlTekst.Lines.Count < 5000) and
     SetningVedMarkor(Liste, Nr, Psql) and (Length(Liste) > 1) and not Psql then
  begin
    S := Liste[Nr].Start;
    Foran := Format(sPosSetning, [Nr + 1, Length(Liste)]);
  end;
  if (P.Y < S.Y) or ((P.Y = S.Y) and (P.X < S.X)) then
    Tekst := Format(sPosForSql, [P.Y])
  else
  begin
    Linje := P.Y - S.Y + 1;
    if P.Y = S.Y then
      Kolonne := P.X - S.X + 1
    else
      Kolonne := P.X;
    Tekst := Format(sPosLinje, [Linje, Kolonne]);
    if Linje <> P.Y then
      Tekst := Tekst + Format(sPosRad, [P.Y]);
  end;
  Status.Panels[1].Text := Foran + Tekst;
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
  { Diagrammet tegnes første gang fanen åpnes for en tilkobling. }
  if (Sider.ActivePage = SideDiagram) and DB.Connected and (DiagramFor <> Aktiv) then
    LagDiagram;
  if Sider.ActivePage = SideSammenlign then
    FyllSammenlign;
  OppdaterVerktoy;
end;

function THovedForm.AktivEditor: TSynEdit;
begin
  if Sider.ActivePage = SideMeta then
    Result := MetaTekst
  else if Sider.ActivePage = SideLogg then
    Result := LoggTekst
  else if Sider.ActivePage = SidePlan then
    Result := PlanTekst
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
  case QuestionDlg(sFSQLFilenErEndret,
    Format(sFErEndretSidenDenBleLagret, [ExtractFileName(FilNavn)]), mtConfirmation,
    [mrYes, sFLagre, mrNo, sFIkkeLagre, mrCancel, sFAvbryt], 0) of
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
      Dialog.Title := sFLagreSQL2;
      Dialog.Filter := sFSQLSqlSqlAlleFiler;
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
  SettStatus(Format(sFLagret, [FilNavn]));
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
    Dialog.Title := sFApneSQL;
    Dialog.Filter := sFSQLSqlSqlAlleFiler;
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
  SettStatus(Format(sFApnet, [FilNavn]));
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
    C.TextOut(Printer.PageWidth - Marg - C.TextWidth(Format(sQSide, [Side])),
      Topp, Format(sQSide, [Side]));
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
    Tittel := sMMetadata
  else if FilNavn <> '' then
    Tittel := ExtractFileName(FilNavn)
  else
    Tittel := 'SQL';
  if (Tre.Selected <> nil) and (Ed = MetaTekst) then
    Tittel := Tittel + ': ' + Tre.Selected.Text;
  try
    Printer.Title := Format(sFFbverktoy2, [Tittel]);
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
    SettStatus(Format(sFSkrevetUtSideR, [Tittel, IntToStr(Side)]));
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
  KnappKjor.Enabled := Inne and not Kjorer;
  KnappCommit.Enabled := Inne and Ulagret;
  KnappRollback.Enabled := Inne and Ulagret;
end;

function THovedForm.HaandterUlagret: Boolean;
begin
  { True betyr at det er trygt å gå videre og koble fra. }
  Result := True;
  if not (Ulagret and DB.Connected and TR.Active) then
    Exit;
  case QuestionDlg(sFEndringerSomIkkeErLagret,
    sFDetFinnesEndringerSomIkkeEr, mtConfirmation,
    [mrYes, sKnappCommit, mrNo, sKnappRollback, mrCancel, sFAvbryt], 0) of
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
