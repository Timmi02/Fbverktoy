unit sammenlign;

(* Sammenligning av strukturen i to databaser.

   Hver database leses inn som en liste objekter: tabeller, felter, nøkler,
   sjekker, indekser, views, prosedyrer, funksjoner, pakker, triggere,
   generatorer, unntak og domener. Hvert objekt har en nøkkel som pares
   mellom databasene, og en tekst (definisjonen) som sammenlignes uten
   forskjeller i mellomrom og tomme linjer.

   Navn som Firebird lager selv (INTEG_12, RDB$PRIMARY3, RDB$45) er ulike fra
   database til database. Slike nøkler og indekser pares derfor på tabell og
   felter i stedet for navn.

   Begge databasene leses i en transaksjon som bare leser. Ingenting endres. *)

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Contnrs, Controls, Graphics, ExtCtrls, StdCtrls, ComCtrls, Forms,
  Dialogs, Menus, IBDatabase, IBSQL, SynEdit, SynEditMiscClasses, SynEditTypes, fbtyper;

type
  TObjArt = (oaTabell, oaFelt, oaNokkel, oaSjekk, oaIndeks, oaView, oaProsedyre, oaFunksjon,
    oaPakke, oaTrigger, oaGenerator, oaUnntak, oaDomene);

  TSkjemaObjekt = class
  public
    Art: TObjArt;
    Navn: string;      { slik det vises: TABELL.FELT, navnet på indeksen … }
    Nokkel: string;    { det som pares mellom databasene }
    Tabell: string;    { tabellen eller viewet det hører til, '' for frittstående }
    Tekst: string;     { definisjonen som vises }
    Kort: string;      { en kort beskrivelse på én linje (felttype o.l.), kan være tom }
    Norm: string;      { det som sammenlignes }
    { Til skriptet som gjør B lik A: }
    DbNavn: string;    { navnet i databasen (nøkkel, sjekk, indeks), også når Firebird laget det }
    Til: string;       { fremmednøkkel: tabellen den peker på; nøkkel: PK, UQ, FK eller CK }
    Typ, Standard, Sortering, Ident, Sjekk: string;   { felt og domene }
    Beregnet, IkkeNull, Inaktiv, Udf: Boolean;
    Okning, Startverdi: Int64;   { generator }
    Grunn: string;     { indeks: create-setningen uten inaktiv }
    Stubb: string;     { prosedyre og funksjon: en tom utgave med samme parametere }
  end;

  TSkjema = class
  private
    FListe: TObjectList;
    FIndeks: TStringList;
    FDB: TIBDatabase;
    FTr: TIBTransaction;
    function Sp(const Sql: string): TIBSQL;
    function Prov(const Ny, Gammel: string): TIBSQL;
    function Legg(Art: TObjArt; const Navn, Nokkel, Tabell, Tekst: string): TSkjemaObjekt;
    procedure LesTabeller(Def: TStringList);
    procedure LesFelter(Def, ViewFelt: TStringList);
    procedure LesNokler(Def: TStringList);
    procedure LesSjekker(Def: TStringList);
    procedure LesIndekser(Def: TStringList);
    procedure LesProsedyrer;
    procedure LesFunksjoner;
    procedure LesPakker;
    procedure LesTriggere;
    procedure LesGeneratorer;
    procedure LesUnntak;
    procedure LesDomener;
  public
    Feil: TStringList;   { deler som ikke kunne leses, f.eks. i eldre Firebird }
    constructor Create;
    destructor Destroy; override;
    procedure Les(DB: TIBDatabase; Tr: TIBTransaction);
    function Antall: Integer;
    function Obj(I: Integer): TSkjemaObjekt;
    function Finn(const Nokkel: string): TSkjemaObjekt;
    function HarTabell(const Navn: string): Boolean;
  end;

  TForskjell = (fkUlik, fkBareA, fkBareB);

  TFunn = class
  public
    Hva: TForskjell;
    A, B: TSkjemaObjekt;
    function Objekt: TSkjemaObjekt;
  end;

  TKobleEvent = function(Indeks: Integer; DB: TIBDatabase): Boolean of object;
  TMeldEvent = procedure(const Tekst: string) of object;
  TSkriptEvent = procedure(const Tekst, NavnB: string; Antall: Integer) of object;

  TBoolListe = array of Boolean;

  TSammenligningVisning = class(TPanel)
  private
    FTopp: TPanel;
    FKomboA, FKomboB: TComboBox;
    FKnapp, FBytt, FSkriptKnapp: TButton;
    FListeMeny: TPopupMenu;
    FListe: TTreeView;
    FHoyre: TPanel;
    FPanelA, FPanelB: TPanel;
    FTittelA, FTittelB: TLabel;
    FSkjemaA, FSkjemaB: TSkjema;
    FFunn: TObjectList;
    FNavnA, FNavnB: string;
    FMerkA, FMerkB: TBoolListe;
    FSynker: Boolean;
    procedure Rullet(Sender: TObject; Changes: TSynStatusChanges);
    procedure SkriptAltClick(Sender: TObject);
    procedure SkriptValgtClick(Sender: TObject);
    procedure LagSkriptFor(Node: TTreeNode);
    procedure SamleFunn(Node: TTreeNode; L: TList);
    procedure KnappClick(Sender: TObject);
    procedure ByttClick(Sender: TObject);
    procedure ListeValgt(Sender: TObject; Node: TTreeNode);
    procedure HoyreResize(Sender: TObject);
    procedure LinjeFargerA(Sender: TObject; Line: Integer; var Special: Boolean;
      Markup: TSynSelectedColor);
    procedure LinjeFargerB(Sender: TObject; Line: Integer; var Special: Boolean;
      Markup: TSynSelectedColor);
    function LesSkjema(Indeks: Integer; S: TSkjema): Boolean;
    procedure FyllListe(Like: Integer; Tid: QWord);
    procedure Melde(const Tekst: string);
  public
    EdA, EdB: TSynEdit;
    OnKoble: TKobleEvent;
    OnMelding: TMeldEvent;
    OnSkript: TSkriptEvent;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Navnene på tilkoblingene; valget beholdes når navnet finnes. }
    procedure SettTilkoblinger(Navn: TStrings);
    procedure VelgA(const Navn: string);
    procedure Sammenlign;
    property Liste: TTreeView read FListe;
    property KomboA: TComboBox read FKomboA;
    property KomboB: TComboBox read FKomboB;
    property Funn: TObjectList read FFunn;
    property NavnB: string read FNavnB;
    property SkriptKnapp: TButton read FSkriptKnapp;
    { Skript for noden og alt under den; nil gir alle funn. }
    procedure Skript(Node: TTreeNode);
  end;

function Normal(const S: string): string;
procedure SammenlignSkjema(A, B: TSkjema; Funn: TObjectList; out Like: Integer);
procedure MerkUlikeLinjer(const TA, TB: string; out MA, MB: TBoolListe);
{ Skript som gjør B lik A for funnene i Valgte (TFunn). Antall er setninger som kjøres. }
function LagSkript(A, B: TSkjema; Valgte: TList; const NavnA, NavnB: string;
  out Antall: Integer): string;

{ Firebirds flerlinjede feilmelding på én linje. }
function EnLinjeFeil(const S: string): string;

implementation

resourcestring
  { -- meldinger og dialoger -- }
  sSAPrimaernokkel = '%s: primærnøkkel (%s)';
  sSAUnik = '%s: unik (%s)';
  sSAFremmednokkel = '%s: fremmednøkkel (%s) → %s';
  sSAUlikeIOg = 'Ulike i %s og %s';
  sSABareIA = 'Bare i %s (A)';
  sSABareIB = 'Bare i %s (B)';
  sSKObsNOTNULLUtenStandardverdiFeiler = '-- Obs: NOT NULL uten standardverdi feiler hvis %s har rader.';
  sSKErBeregnetIBareDenEne = '-- %s er beregnet i bare den ene databasen. Det må slettes og legges til på nytt, og innholdet går tapt:' + LineEnding + '%s';
  sSKErKortereIAEnnI = '-- %s er kortere i A (%s) enn i B (%s). Firebird lar ikke et tekstfelt bli kortere.' + LineEnding + '-- Lag et nytt felt, kopier innholdet (det som er for langt, må kortes), slett det gamle og gi det nye feltet det gamle navnet.';
  sSKObsFeilerHvisErTomtNull = '-- Obs: feiler hvis %s er tomt (null) i noen rader.';
  sSKIdentitetGeneratedAsIdentityErUlik = '-- %s: identitet (generated … as identity) er ulik.';
  sSKDomenetErKortereIAEnn = '-- Domenet %s er kortere i A (%s) enn i B (%s). Firebird lar ikke en teksttype bli kortere.';
  sSKObsFeilerHvisEtFeltMed = '-- Obs: feiler hvis et felt med domenet %s er tomt (null) i noen rader.';
  sSKDomenetHarUlikSorteringCollateDet = '-- Domenet %s har ulik sortering (collate); det kan ikke endres med alter domain.';
  sSKErEnAnnenSlagsTabellI = '-- %s er en annen slags tabell i A (%s) enn i B (%s).';
  sSKErEnEksternFunksjonUDFI = '-- %s er en ekstern funksjon (UDF) i den ene databasen og PSQL i den andre. Prosedyrer og triggere som bruker den, må endres samtidig. A har:' + LineEnding + '%s';
  sSKStartverdienErUlikDenEndresIkke = '-- %s: startverdien er ulik. Den endres ikke, siden restart ville satt generatoren tilbake.';
  sSKSkriptSomGjorBLikA = '/* Skript som gjør B lik A, laget av Fbverktoy %s.';
  sSKAFasit = '   A (fasit):  %s';
  sSKBEndres = '   B (endres): %s';
  sSKKjorDetMensDuErKoblet = '   Kjør det mens du er koblet til B, og ta sikkerhetskopi av B først.';
  sSKDetSomBareFinnesIB = '   Det som bare finnes i B, slettes ikke: drop-setningene står som kommentarer.';
  sSKSetningerSomKanFeilePaGrunn = '   Setninger som kan feile på grunn av data i B, har en merknad (-- Obs). */';
  sSANokler = 'Nøkler: %s';
  sSASjekker = 'Sjekker: %s';
  sSAIndekser = 'Indekser: %s';
  sSAProsedyrer = 'Prosedyrer: %s';
  sSAFunksjoner = 'Funksjoner: %s';
  sSAPakker = 'Pakker: %s';
  sSATriggere = 'Triggere: %s';
  sSAGeneratorer = 'Generatorer: %s';
  sSAUnntak = 'Unntak: %s';
  sSADomener = 'Domener: %s';
  sSAByttAOgB = 'Bytt A og B';
  sSASammenlign = 'Sammenlign';
  sSASkriptGjorBLikA = 'Skript: gjør B lik A';
  sSALagerEtSQLSkriptSomEndrer = 'Lager et SQL-skript som endrer B så strukturen blir lik A. Det legges i SQL-vinduet og kjøres ikke.' + LineEnding + 'Høyreklikk i listen for skript for bare en del.';
  sSAIngenForskjellerALageSkriptFor = 'Ingen forskjeller å lage skript for';
  sSADetValgteHarIngenForskjeller = 'Det valgte har ingen forskjeller';
  sSAVelgNoeIListenForst = 'Velg noe i listen først';
  sSAVelgToDatabaserAOgB = 'Velg to databaser, A og B';
  sSAAOgBErSammeTilkobling = 'A og B er samme tilkobling';
  sSALeser = 'Leser %s …';
  sSAAvbrutt = 'Avbrutt';
  sSAKunneIkkeLese = 'Kunne ikke lese: %s';
  sSAFeil = 'Feil: %s';
  sSAIngenForskjellerIStrukturenLikeObj = 'Ingen forskjeller i strukturen (%s like objekter)';
  sSAIkkeLestI = 'Ikke lest i %s: %s';
  sSAMotUlikeBareIABare = '%s mot %s: %d ulike, %d bare i A, %d bare i B, %d like. Lest og sammenlignet på %.1f s.';
  sSAFinnesIkkeI = '-- finnes ikke i %s';
  { Objekttyper i listen }
  sArtTabell = 'Tabeller';
  sArtFelt = 'Felter';
  sArtNokkel = 'Nøkler';
  sArtSjekk = 'Sjekker';
  sArtIndeks = 'Indekser';
  sArtView = 'Views';
  sArtProsedyre = 'Prosedyrer';
  sArtFunksjon = 'Funksjoner';
  sArtPakke = 'Pakker';
  sArtTrigger = 'Triggere';
  sArtGenerator = 'Generatorer';
  sArtUnntak = 'Unntak';
  sArtDomene = 'Domener';
  { Overskrifter i skriptet }
  sFaseBareB = 'Finnes bare i B. Slettes ikke av seg selv: fjern -- foran det du vil slette.';
  sFaseDropFk = 'Fremmednøkler som endres eller må vike: fjernes først';
  sFaseDropAndre = 'Nøkler, sjekker og indekser som endres: fjernes først';
  sFaseGrunn = 'Domener, unntak, generatorer og eksterne funksjoner';
  sFaseTabell = 'Nye tabeller';
  sFaseFelt = 'Felter: nye og endrede';
  sFaseNokkel = 'Primærnøkler, unike nøkler og sjekker';
  sFaseFk = 'Fremmednøkler';
  sFaseIndeks = 'Indekser';
  sFaseStubb = 'Tomme utgaver av nye prosedyrer og funksjoner, så alt de kaller finnes';
  sFaseView = 'Views';
  sFaseFunk = 'Funksjoner';
  sFasePakkehode = 'Pakker';
  sFasePros = 'Prosedyrer';
  sFasePakkekropp = 'Pakkekropper';
  sFaseTrigger = 'Triggere';
  sFaseManuelt = 'Må gjøres for hånd';
  { -- menyer og faner -- }
  sSMSkriptForDetValgteGjorBLikA = 'Skript for det valgte: gjør B lik A';
  sSMSkriptForAltGjorBLikA = 'Skript for alt: gjør B lik A';

{ ---------------------------------------------------------------- hjelpere }


function ArtNavn(V: TObjArt): string;
begin
  case V of
    oaTabell: Result := sArtTabell;
    oaFelt: Result := sArtFelt;
    oaNokkel: Result := sArtNokkel;
    oaSjekk: Result := sArtSjekk;
    oaIndeks: Result := sArtIndeks;
    oaView: Result := sArtView;
    oaProsedyre: Result := sArtProsedyre;
    oaFunksjon: Result := sArtFunksjon;
    oaPakke: Result := sArtPakke;
    oaTrigger: Result := sArtTrigger;
    oaGenerator: Result := sArtGenerator;
    oaUnntak: Result := sArtUnntak;
    oaDomene: Result := sArtDomene;
  else
    Result := '';
  end;
end;


function Normal(const S: string): string;
var
  L: TStringList;
  I: Integer;
  Linje, Ut: string;
  J: Integer;
  Rom: Boolean;
begin
  { Bort med forskjeller som ikke betyr noe: tabulator, flere mellomrom,
    mellomrom i enden av linjer, tomme linjer og CR fra Windows. }
  L := TStringList.Create;
  try
    L.Text := StringReplace(S, #13, '', [rfReplaceAll]);
    Result := '';
    for I := 0 to L.Count - 1 do
    begin
      Linje := Trim(StringReplace(L[I], #9, ' ', [rfReplaceAll]));
      if Linje = '' then
        Continue;
      Ut := '';
      Rom := False;
      for J := 1 to Length(Linje) do
        if Linje[J] = ' ' then
          Rom := True
        else
        begin
          if Rom then
            Ut := Ut + ' ';
          Rom := False;
          Ut := Ut + Linje[J];
        end;
      if Result <> '' then
        Result := Result + #10;
      Result := Result + Ut;
    end;
  finally
    L.Free;
  end;
end;

function EnLinjeFeil(const S: string): string;
var
  L: TStringList;
  I: Integer;
begin
  { Firebird-feil har mange linjer; den mest konkrete står gjerne nest sist. }
  L := TStringList.Create;
  try
    L.Text := S;
    Result := '';
    for I := 0 to L.Count - 1 do
      if (Trim(L[I]) <> '') and (Pos('When Executing', L[I]) = 0) and (Pos('SQLCODE', L[I]) = 0) and
         (Pos('Engine Code', L[I]) = 0) then
      begin
        if Result <> '' then
          Result := Result + ' ';
        Result := Result + Trim(L[I]);
      end;
  finally
    L.Free;
  end;
end;

function Laget(const Navn: string): Boolean;
begin
  { Navn som Firebird har laget selv. }
  Result := (Copy(Navn, 1, 6) = 'INTEG_') or (Copy(Navn, 1, 4) = 'RDB$');
end;

function Sitert(const S: string): string;
begin
  Result := '''' + StringReplace(S, '''', '''''', [rfReplaceAll]) + '''';
end;

function TriggerTekst(Typ: Int64): string;
const
  Hendelser: array[1..3] of string = ('insert', 'update', 'delete');
  DbHendelser: array[0..4] of string = ('on connect', 'on disconnect', 'on transaction start',
    'on transaction commit', 'on transaction rollback');
var
  Del, E: Integer;
begin
  if (Typ >= 8192) and (Typ <= 8196) then
    Exit(DbHendelser[Typ - 8192]);
  if Typ >= 16384 then
    Exit('ddl-trigger type ' + IntToStr(Typ));
  if ((Typ + 1) and 1) = 0 then
    Result := 'before '
  else
    Result := 'after ';
  for Del := 1 to 3 do
  begin
    E := ((Typ + 1) shr (Del * 2 - 1)) and 3;
    if E > 0 then
    begin
      if Del > 1 then
        Result := Result + ' or ';
      Result := Result + Hendelser[E];
    end;
  end;
end;

{ Typen til en parameter eller et felt: domene, type of column, eller typen selv. }
function ParamType(Q: TIBSQL; const Kilde: string; Mek: Integer; const Rel, Felt: string): string;
var
  T: TTypeInfo;
begin
  if (Mek = 1) and (Rel <> '') then
    Exit('type of column ' + Rel + '.' + Felt);
  if (Kilde <> '') and not Laget(Kilde) then
  begin
    if Mek = 1 then
      Exit('type of ' + Kilde);
    Exit(Kilde);
  end;
  T := LesType(Q);
  Result := TypeTekst(T);
  if HarTegnsett(T) and (T.Tegnsett <> '') then
    Result := Result + ' character set ' + T.Tegnsett;
end;

const
  { Feltene i en indeks, i rekkefølge, fra rdb$index_segments. }
  SegmentListe = '(select list(trim(x.rdb$field_name), '', '') from (select s.rdb$field_name ' +
    'from rdb$index_segments s where s.rdb$index_name = %s order by s.rdb$field_position) x)';

{ ---------------------------------------------------------------- TSkjema }

function TFunn.Objekt: TSkjemaObjekt;
begin
  if A <> nil then
    Result := A
  else
    Result := B;
end;

constructor TSkjema.Create;
begin
  inherited Create;
  FListe := TObjectList.Create(True);
  FIndeks := TStringList.Create;
  FIndeks.Sorted := True;
  FIndeks.CaseSensitive := True;
  Feil := TStringList.Create;
end;

destructor TSkjema.Destroy;
begin
  FListe.Free;
  FIndeks.Free;
  Feil.Free;
  inherited Destroy;
end;

function TSkjema.Antall: Integer;
begin
  Result := FListe.Count;
end;

function TSkjema.Obj(I: Integer): TSkjemaObjekt;
begin
  Result := TSkjemaObjekt(FListe[I]);
end;

function TSkjema.Finn(const Nokkel: string): TSkjemaObjekt;
var
  I: Integer;
begin
  I := FIndeks.IndexOf(Nokkel);
  if I < 0 then
    Result := nil
  else
    Result := TSkjemaObjekt(FIndeks.Objects[I]);
end;

function TSkjema.HarTabell(const Navn: string): Boolean;
begin
  Result := (Finn('T:' + Navn) <> nil) or (Finn('V:' + Navn) <> nil);
end;

function TSkjema.Sp(const Sql: string): TIBSQL;
begin
  Result := TIBSQL.Create(nil);
  try
    Result.Database := FDB;
    Result.Transaction := FTr;
    Result.SQL.Text := Sql;
    Result.ExecQuery;
  except
    Result.Free;
    raise;
  end;
end;

function TSkjema.Prov(const Ny, Gammel: string): TIBSQL;
begin
  { Ny er for Firebird 3 og nyere; Gammel uten kolonnene som mangler før. }
  try
    Result := Sp(Ny);
  except
    if Gammel = '' then
      raise;
    Result := Sp(Gammel);
  end;
end;

function TSkjema.Legg(Art: TObjArt; const Navn, Nokkel, Tabell, Tekst: string): TSkjemaObjekt;
var
  K: string;
  N: Integer;
begin
  Result := TSkjemaObjekt.Create;
  Result.Art := Art;
  Result.Navn := Navn;
  Result.Tabell := Tabell;
  Result.Tekst := Tekst;
  Result.Norm := Normal(Tekst);
  { To like nøkler (f.eks. to indekser på samme felter med navn fra Firebird). }
  K := Nokkel;
  N := 1;
  while FIndeks.IndexOf(K) >= 0 do
  begin
    Inc(N);
    K := Nokkel + '#' + IntToStr(N);
  end;
  Result.Nokkel := K;
  FListe.Add(Result);
  FIndeks.AddObject(K, Result);
end;

function DefFor(Def: TStringList; const Tabell: string): TStringList;
var
  I: Integer;
begin
  I := Def.IndexOf(Tabell);
  if I < 0 then
    I := Def.AddObject(Tabell, TStringList.Create);
  Result := TStringList(Def.Objects[I]);
end;

function Liste(L: TStringList): string;
var
  I: Integer;
begin
  { Parametere med innrykk, én per linje. }
  Result := '';
  for I := 0 to L.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ',' + LineEnding;
    Result := Result + '  ' + L[I];
  end;
end;

procedure TSkjema.LesTabeller(Def: TStringList);
var
  Q: TIBSQL;
  Navn, Tekst: string;
  O: TSkjemaObjekt;
begin
  Q := Prov('select trim(r.rdb$relation_name) navn, r.rdb$view_source kilde, ' +
    'coalesce(r.rdb$relation_type, 0) typ, trim(r.rdb$external_file) fil ' +
    'from rdb$relations r where coalesce(r.rdb$system_flag, 0) = 0 order by 1',
    'select trim(r.rdb$relation_name) navn, r.rdb$view_source kilde, ' +
    '0 typ, trim(r.rdb$external_file) fil ' +
    'from rdb$relations r where coalesce(r.rdb$system_flag, 0) = 0 order by 1');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      if not Q.FieldByName('KILDE').IsNull then
      begin
        { Kolonnene legges til når feltene er lest. }
        O := Legg(oaView, Navn, 'V:' + Navn, '', Q.FieldByName('KILDE').AsString);
        O.Tekst := Trim(O.Tekst);
      end
      else
      begin
        case Q.FieldByName('TYP').AsInteger of
          4: Tekst := 'create global temporary table ' + Navn + ' on commit preserve rows';
          5: Tekst := 'create global temporary table ' + Navn + ' on commit delete rows';
        else
          Tekst := 'create table ' + Navn;
        end;
        if Q.FieldByName('FIL').AsString <> '' then
          Tekst := Tekst + ' external file ' + Sitert(Q.FieldByName('FIL').AsString);
        { Selve tabellen sammenlignes bare på hva slags tabell det er; feltene,
          nøklene og indeksene er egne objekter. }
        O := Legg(oaTabell, Navn, 'T:' + Navn, '', Tekst);
        DefFor(Def, Navn);
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesFelter(Def, ViewFelt: TStringList);
const
  Sql = 'select trim(rf.rdb$relation_name) tab, trim(rf.rdb$field_name) felt, ' +
    'trim(rf.rdb$field_source) kilde, rf.rdb$default_source k_standard, ' +
    'coalesce(rf.rdb$null_flag, 0) k_ikkenull, trim(rco.rdb$collation_name) k_sortering, ' +
    '%s ident, r.rdb$view_source vkilde, ' + TypeFelter +
    'from rdb$relation_fields rf ' +
    'join rdb$relations r on r.rdb$relation_name = rf.rdb$relation_name ' +
    'join rdb$fields f on f.rdb$field_name = rf.rdb$field_source ' + TypeKobling +
    'left join rdb$collations rco on rco.rdb$character_set_id = f.rdb$character_set_id ' +
    'and rco.rdb$collation_id = rf.rdb$collation_id ' +
    'where coalesce(r.rdb$system_flag, 0) = 0 order by 1, rf.rdb$field_position';
var
  Q: TIBSQL;
  Tab, Felt, Kilde, Typ, Standard, Sort: string;
  T: TTypeInfo;
  Egen: Boolean;
  O: TSkjemaObjekt;
begin
  Q := Prov(Format(Sql, ['rf.rdb$identity_type']), Format(Sql, ['null']));
  try
    while not Q.EOF do
    begin
      Tab := Q.FieldByName('TAB').AsString;
      Felt := Q.FieldByName('FELT').AsString;
      if not Q.FieldByName('VKILDE').IsNull then
      begin
        DefFor(ViewFelt, Tab).Add(Felt);
        Q.Next;
        Continue;
      end;
      Kilde := Q.FieldByName('KILDE').AsString;
      T := LesType(Q);
      Egen := Laget(Kilde);   { typen står på feltet, ikke i et domene }
      if T.Beregnet <> '' then
        Typ := 'computed by ' + T.Beregnet
      else
      begin
        if Egen then
        begin
          Typ := TypeTekst(T);
          if HarTegnsett(T) and (T.Tegnsett <> '') then
            Typ := Typ + ' character set ' + T.Tegnsett;
        end
        else
          Typ := Kilde;
        if not Q.FieldByName('IDENT').IsNull then
        begin
          if Q.FieldByName('IDENT').AsInteger = 0 then
            Typ := Typ + ' generated always as identity'
          else
            Typ := Typ + ' generated by default as identity';
        end;
        Standard := Trim(Q.FieldByName('K_STANDARD').AsString);
        if (Standard = '') and Egen then
          Standard := T.Standard;
        if Standard <> '' then
          Typ := Typ + ' ' + Standard;
        if (Q.FieldByName('K_IKKENULL').AsInteger = 1) or (Egen and T.IkkeNull) then
          Typ := Typ + ' not null';
        Sort := Q.FieldByName('K_SORTERING').AsString;
        if (Sort <> '') and (Sort <> T.Tegnsett) then
          Typ := Typ + ' collate ' + Sort;
      end;
      O := Legg(oaFelt, Tab + '.' + Felt, 'F:' + Tab + '.' + Felt, Tab, Felt + ' ' + Typ);
      O.Kort := Typ;
      O.DbNavn := Felt;
      O.Beregnet := T.Beregnet <> '';
      if O.Beregnet then
        O.Typ := Typ
      else
      begin
        if Egen then
        begin
          O.Typ := TypeTekst(T);
          if HarTegnsett(T) and (T.Tegnsett <> '') then
            O.Typ := O.Typ + ' character set ' + T.Tegnsett;
        end
        else
          O.Typ := Kilde;
        if not Q.FieldByName('IDENT').IsNull then
          O.Ident := Q.FieldByName('IDENT').AsString;
        O.Standard := Standard;
        O.IkkeNull := (Q.FieldByName('K_IKKENULL').AsInteger = 1) or (Egen and T.IkkeNull);
        if (Sort <> '') and (Sort <> T.Tegnsett) then
          O.Sortering := Sort;
      end;
      DefFor(Def, Tab).Add('  ' + Felt + ' ' + Typ);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesNokler(Def: TStringList);
var
  Q: TIBSQL;
  Navn, Tab, Art, Felter, Til, TilFelter, Regel, Tekst, Nok, Vis: string;
  O: TSkjemaObjekt;
begin
  Q := Sp('select trim(rc.rdb$constraint_name) navn, trim(rc.rdb$relation_name) tab, ' +
    'trim(rc.rdb$constraint_type) art, ' + Format(SegmentListe, ['rc.rdb$index_name']) + ' felter, ' +
    'trim(uq.rdb$relation_name) til, ' + Format(SegmentListe, ['uq.rdb$index_name']) + ' tilfelter, ' +
    'trim(ref.rdb$update_rule) oppd, trim(ref.rdb$delete_rule) slett ' +
    'from rdb$relation_constraints rc ' +
    'join rdb$relations r on r.rdb$relation_name = rc.rdb$relation_name ' +
    'left join rdb$ref_constraints ref on ref.rdb$constraint_name = rc.rdb$constraint_name ' +
    'left join rdb$relation_constraints uq on uq.rdb$constraint_name = ref.rdb$const_name_uq ' +
    'where rc.rdb$constraint_type in (''PRIMARY KEY'', ''UNIQUE'', ''FOREIGN KEY'') ' +
    'and coalesce(r.rdb$system_flag, 0) = 0 order by 2, 3, 4');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      Tab := Q.FieldByName('TAB').AsString;
      Art := Q.FieldByName('ART').AsString;
      Felter := Q.FieldByName('FELTER').AsString;
      Tekst := 'alter table ' + Tab + ' add ';
      if not Laget(Navn) then
        Tekst := Tekst + 'constraint ' + Navn + ' ';
      if Art = 'PRIMARY KEY' then
      begin
        Tekst := Tekst + 'primary key (' + Felter + ')';
        Nok := 'PK:' + Tab;
        Vis := Format(sSAPrimaernokkel, [Tab, Felter]);
      end
      else if Art = 'UNIQUE' then
      begin
        Tekst := Tekst + 'unique (' + Felter + ')';
        Nok := 'UQ:' + Tab + '(' + Felter + ')';
        Vis := Format(sSAUnik, [Tab, Felter]);
      end
      else
      begin
        Til := Q.FieldByName('TIL').AsString;
        TilFelter := Q.FieldByName('TILFELTER').AsString;
        Tekst := Tekst + 'foreign key (' + Felter + ') references ' + Til + ' (' + TilFelter + ')';
        Regel := Q.FieldByName('OPPD').AsString;
        if (Regel <> '') and (Regel <> 'RESTRICT') then
          Tekst := Tekst + ' on update ' + LowerCase(Regel);
        Regel := Q.FieldByName('SLETT').AsString;
        if (Regel <> '') and (Regel <> 'RESTRICT') then
          Tekst := Tekst + ' on delete ' + LowerCase(Regel);
        Nok := 'FK:' + Tab + '(' + Felter + ')>' + Til;
        Vis := Format(sSAFremmednokkel, [Tab, Felter, Til]);
      end;
      O := Legg(oaNokkel, Vis, Nok, Tab, Tekst + ';');
      O.DbNavn := Navn;
      if Art = 'FOREIGN KEY' then
        O.Til := Til
      else
        O.Til := '';
      O.Typ := Copy(Nok, 1, 2);
      DefFor(Def, Tab).Add(Tekst + ';');
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesSjekker(Def: TStringList);
var
  Q: TIBSQL;
  Navn, Tab, Kilde, Tekst, Nok: string;
  O: TSkjemaObjekt;
begin
  Q := Sp('select trim(rc.rdb$constraint_name) navn, trim(rc.rdb$relation_name) tab, ' +
    't.rdb$trigger_source kilde ' +
    'from rdb$relation_constraints rc ' +
    'join rdb$relations r on r.rdb$relation_name = rc.rdb$relation_name ' +
    'join rdb$check_constraints cc on cc.rdb$constraint_name = rc.rdb$constraint_name ' +
    'join rdb$triggers t on t.rdb$trigger_name = cc.rdb$trigger_name and t.rdb$trigger_type = 1 ' +
    'where rc.rdb$constraint_type = ''CHECK'' and coalesce(r.rdb$system_flag, 0) = 0 order by 2, 1');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      Tab := Q.FieldByName('TAB').AsString;
      Kilde := Trim(Q.FieldByName('KILDE').AsString);
      Tekst := 'alter table ' + Tab + ' add ';
      if Laget(Navn) then
        Nok := 'CK:' + Tab + ':' + Normal(Kilde)
      else
      begin
        Tekst := Tekst + 'constraint ' + Navn + ' ';
        Nok := 'CK:' + Tab + ':' + Navn;
      end;
      Tekst := Tekst + Kilde + ';';
      if Laget(Navn) then
        O := Legg(oaSjekk, Tab + ': ' + Kilde, Nok, Tab, Tekst)
      else
        O := Legg(oaSjekk, Tab + ': ' + Navn, Nok, Tab, Tekst);
      O.DbNavn := Navn;
      DefFor(Def, Tab).Add(Tekst);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesIndekser(Def: TStringList);
const
  Sql = 'select trim(i.rdb$index_name) navn, trim(i.rdb$relation_name) tab, ' +
    'coalesce(i.rdb$unique_flag, 0) unik, coalesce(i.rdb$index_type, 0) synk, ' +
    'coalesce(i.rdb$index_inactive, 0) inaktiv, i.rdb$expression_source uttrykk, ' +
    '%s betingelse, ' + 'BYTT' + ' felter ' +
    'from rdb$indices i join rdb$relations r on r.rdb$relation_name = i.rdb$relation_name ' +
    'where coalesce(i.rdb$system_flag, 0) = 0 and coalesce(r.rdb$system_flag, 0) = 0 ' +
    'and not exists (select 1 from rdb$relation_constraints rc where rc.rdb$index_name = i.rdb$index_name) ' +
    'order by 2, 1';
var
  Q: TIBSQL;
  Navn, Tab, Hva, Tekst, Nok, S, Grunn: string;
  O: TSkjemaObjekt;
begin
  S := StringReplace(Sql, 'BYTT', Format(SegmentListe, ['i.rdb$index_name']), []);
  Q := Prov(Format(S, ['i.rdb$condition_source']), Format(S, ['null']));
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      Tab := Q.FieldByName('TAB').AsString;
      if Trim(Q.FieldByName('UTTRYKK').AsString) <> '' then
        Hva := 'computed by ' + Trim(Q.FieldByName('UTTRYKK').AsString)
      else
        Hva := '(' + Q.FieldByName('FELTER').AsString + ')';
      Tekst := 'create ';
      if Q.FieldByName('UNIK').AsInteger = 1 then
        Tekst := Tekst + 'unique ';
      if Q.FieldByName('SYNK').AsInteger = 1 then
        Tekst := Tekst + 'descending ';
      Tekst := Tekst + 'index ' + Navn + ' on ' + Tab + ' ' + Hva;
      if Trim(Q.FieldByName('BETINGELSE').AsString) <> '' then
        Tekst := Tekst + ' ' + Trim(Q.FieldByName('BETINGELSE').AsString);
      Tekst := Tekst + ';';
      Grunn := Tekst;
      if Q.FieldByName('INAKTIV').AsInteger = 1 then
        Tekst := Tekst + LineEnding + 'alter index ' + Navn + ' inactive;';
      if Laget(Navn) then
      begin
        Nok := 'IX:' + Tab + ' ' + Hva;
        { Navnet fra Firebird er ulikt fra database til database. }
        Tekst := StringReplace(Tekst, 'index ' + Navn + ' on', 'index on', []);
      end
      else
        Nok := 'IX:' + Navn;
      O := Legg(oaIndeks, Tab + ': ' + Navn + ' ' + Hva, Nok, Tab, Tekst);
      O.DbNavn := Navn;
      O.Grunn := Grunn;
      O.Inaktiv := Q.FieldByName('INAKTIV').AsInteger = 1;
      DefFor(Def, Tab).Add(Tekst);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ Parametere for prosedyrer og funksjoner, med feltnavnene i spørringen. }
function ParamLinje(Q: TIBSQL; const Navn: string): string;
var
  S: string;
begin
  S := Navn + ' ' + ParamType(Q, Q.FieldByName('KILDE').AsString, Q.FieldByName('MEK').AsInteger,
    Q.FieldByName('REL').AsString, Q.FieldByName('FELTNAVN').AsString);
  if Q.FieldByName('PIKKENULL').AsInteger = 1 then
    S := S + ' not null';
  if Trim(Q.FieldByName('PSTANDARD').AsString) <> '' then
    S := S + ' ' + Trim(Q.FieldByName('PSTANDARD').AsString);
  Result := S;
end;

procedure TSkjema.LesProsedyrer;
const
  ParSql = 'select trim(pp.rdb$procedure_name) proc, trim(pp.rdb$parameter_name) navn, ' +
    'pp.rdb$parameter_type ut, trim(pp.rdb$field_source) kilde, pp.rdb$default_source pstandard, ' +
    'coalesce(pp.rdb$parameter_mechanism, 0) mek, trim(pp.rdb$field_name) feltnavn, ' +
    'trim(pp.rdb$relation_name) rel, coalesce(pp.rdb$null_flag, 0) pikkenull, ' + TypeFelter +
    'from rdb$procedure_parameters pp join rdb$fields f on f.rdb$field_name = pp.rdb$field_source ' +
    TypeKobling + '%s order by 1, 3, pp.rdb$parameter_number';
var
  Q: TIBSQL;
  Inn, Ut: TStringList;
  Navn, Tekst, P, Stubb: string;
  I: Integer;
  O: TSkjemaObjekt;
begin
  Inn := TStringList.Create;
  Inn.Sorted := True;
  Inn.OwnsObjects := True;
  Ut := TStringList.Create;
  Ut.Sorted := True;
  Ut.OwnsObjects := True;
  try
    { Parameterne først, samlet per prosedyre: navn → linjer. }
    Q := Prov(Format(ParSql, ['where pp.rdb$package_name is null']), Format(ParSql, ['']));
    try
      while not Q.EOF do
      begin
        P := Q.FieldByName('PROC').AsString;
        if Q.FieldByName('UT').AsInteger = 0 then
          DefFor(Inn, P).Add(ParamLinje(Q, Q.FieldByName('NAVN').AsString))
        else
          DefFor(Ut, P).Add(ParamLinje(Q, Q.FieldByName('NAVN').AsString));
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Q := Prov('select trim(p.rdb$procedure_name) navn, p.rdb$procedure_source kilde, ' +
      'trim(p.rdb$engine_name) motor, trim(p.rdb$entrypoint) inngang ' +
      'from rdb$procedures p where coalesce(p.rdb$system_flag, 0) = 0 ' +
      'and p.rdb$package_name is null order by 1',
      'select trim(p.rdb$procedure_name) navn, p.rdb$procedure_source kilde, ' +
      'cast(null as varchar(10)) motor, cast(null as varchar(10)) inngang ' +
      'from rdb$procedures p where coalesce(p.rdb$system_flag, 0) = 0 order by 1');
    try
      while not Q.EOF do
      begin
        Navn := Q.FieldByName('NAVN').AsString;
        Tekst := 'create or alter procedure ' + Navn;
        I := Inn.IndexOf(Navn);
        if I >= 0 then
          Tekst := Tekst + ' (' + LineEnding + Liste(TStringList(Inn.Objects[I])) + ')';
        I := Ut.IndexOf(Navn);
        if I >= 0 then
          Tekst := Tekst + LineEnding + 'returns (' + LineEnding + Liste(TStringList(Ut.Objects[I])) + ')';
        { Med utparametere kan et view lese fra prosedyren, og da må den ha suspend. }
        if Ut.IndexOf(Navn) >= 0 then
          Stubb := Tekst + LineEnding + 'as' + LineEnding + 'begin' + LineEnding + '  suspend;' +
            LineEnding + 'end'
        else
          Stubb := Tekst + LineEnding + 'as' + LineEnding + 'begin' + LineEnding + 'end';
        if Q.FieldByName('MOTOR').AsString <> '' then
        begin
          Tekst := Tekst + LineEnding + 'external name ' + Sitert(Q.FieldByName('INNGANG').AsString) +
            ' engine ' + Q.FieldByName('MOTOR').AsString;
          Stubb := '';
        end
        else
          Tekst := Tekst + LineEnding + 'as' + LineEnding + Trim(Q.FieldByName('KILDE').AsString);
        O := Legg(oaProsedyre, Navn, 'P:' + Navn, '', Tekst);
        O.Stubb := Stubb;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Inn.Free;
    Ut.Free;
  end;
end;

procedure TSkjema.LesFunksjoner;
var
  Q: TIBSQL;
  Arg: TStringList;
  Navn, Tekst, Retur, S, Stubb: string;
  I: Integer;
  UT: TTypeInfo;
  O: TSkjemaObjekt;
begin
  Arg := TStringList.Create;
  try
    { Argument 0 (eller rdb$return_argument) er returverdien. Gamle UDF-er har
      typen på argumentet selv, ikke i rdb$fields. }
    Q := Sp('select trim(a.rdb$function_name) fn, trim(a.rdb$argument_name) navn, ' +
      'a.rdb$argument_position pos, trim(a.rdb$field_source) kilde, a.rdb$default_source pstandard, ' +
      'coalesce(a.rdb$argument_mechanism, 0) mek, trim(a.rdb$field_name) feltnavn, ' +
      'trim(a.rdb$relation_name) rel, coalesce(a.rdb$null_flag, 0) pikkenull, ' +
      'a.rdb$field_type utyp, coalesce(a.rdb$field_sub_type, 0) usub, coalesce(a.rdb$field_scale, 0) uskala, ' +
      'coalesce(a.rdb$character_length, a.rdb$field_length, 0) ulengde, ' +
      'coalesce(a.rdb$field_precision, 0) upres, coalesce(a.rdb$mechanism, 1) umek, ' +
      TypeFelter + 'from rdb$function_arguments a ' +
      'left join rdb$fields f on f.rdb$field_name = a.rdb$field_source ' + TypeKobling +
      'where a.rdb$package_name is null order by 1, 3');
    try
      while not Q.EOF do
      begin
        if Q.FieldByName('KILDE').AsString = '' then
        begin
          { Gammel UDF: typen står på argumentet. }
          UT := Default(TTypeInfo);
          UT.Typ := Q.FieldByName('UTYP').AsInteger;
          UT.Undertype := Q.FieldByName('USUB').AsInteger;
          UT.Skala := Q.FieldByName('USKALA').AsInteger;
          UT.Lengde := Q.FieldByName('ULENGDE').AsInteger;
          UT.Presisjon := Q.FieldByName('UPRES').AsInteger;
          S := TypeTekst(UT);
          case Q.FieldByName('UMEK').AsInteger of
            0: S := S + ' by value';
            2: S := S + ' by descriptor';
            -1: S := S + ' free_it';
          end;
        end
        else
          S := ParamLinje(Q, '');
        Arg.Add(Q.FieldByName('FN').AsString + #1 + Q.FieldByName('POS').AsString + #1 +
          Trim(Q.FieldByName('NAVN').AsString + ' ' + Trim(S)));
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Q := Sp('select trim(fn.rdb$function_name) navn, fn.rdb$function_source kilde, ' +
      'trim(fn.rdb$module_name) modul, trim(fn.rdb$entrypoint) inngang, ' +
      'coalesce(fn.rdb$deterministic_flag, 0) det, coalesce(fn.rdb$return_argument, 0) ret, ' +
      'trim(fn.rdb$engine_name) motor ' +
      'from rdb$functions fn where coalesce(fn.rdb$system_flag, 0) = 0 ' +
      'and fn.rdb$package_name is null order by 1');
    try
      while not Q.EOF do
      begin
        Navn := Q.FieldByName('NAVN').AsString;
        Tekst := '';
        Retur := '';
        for I := 0 to Arg.Count - 1 do
          if Copy(Arg[I], 1, Length(Navn) + 1) = Navn + #1 then
          begin
            S := Copy(Arg[I], Length(Navn) + 2, MaxInt);
            if Copy(S, 1, Pos(#1, S) - 1) = Q.FieldByName('RET').AsString then
              Retur := Copy(S, Pos(#1, S) + 1, MaxInt)
            else
            begin
              if Tekst <> '' then
                Tekst := Tekst + ',' + LineEnding + '  ';
              Tekst := Tekst + Copy(S, Pos(#1, S) + 1, MaxInt);
            end;
          end;
        if Q.FieldByName('MODUL').AsString <> '' then
        begin
          if Tekst <> '' then
            Tekst := LineEnding + '  ' + Tekst;
          Tekst := 'declare external function ' + Navn + Tekst + LineEnding +
            'returns ' + Retur + LineEnding + 'entry_point ' + Sitert(Q.FieldByName('INNGANG').AsString) +
            ' module_name ' + Sitert(Q.FieldByName('MODUL').AsString);
        end
        else
        begin
          if Tekst <> '' then
            Tekst := ' (' + LineEnding + '  ' + Tekst + ')';
          Tekst := 'create or alter function ' + Navn + Tekst + LineEnding + 'returns ' + Retur;
          if Q.FieldByName('DET').AsInteger = 1 then
            Tekst := Tekst + ' deterministic';
          Stubb := Tekst + LineEnding + 'as' + LineEnding + 'begin' + LineEnding + '  return null;' +
            LineEnding + 'end';
          if Q.FieldByName('MOTOR').AsString <> '' then
          begin
            Tekst := Tekst + LineEnding + 'external name ' + Sitert(Q.FieldByName('INNGANG').AsString) +
              ' engine ' + Q.FieldByName('MOTOR').AsString;
            Stubb := '';
          end
          else
            Tekst := Tekst + LineEnding + 'as' + LineEnding + Trim(Q.FieldByName('KILDE').AsString);
        end;
        O := Legg(oaFunksjon, Navn, 'FN:' + Navn, '', Tekst);
        O.Udf := Q.FieldByName('MODUL').AsString <> '';
        if O.Udf then
          O.Stubb := ''
        else
          O.Stubb := Stubb;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Arg.Free;
  end;
end;

procedure TSkjema.LesPakker;
var
  Q: TIBSQL;
  Navn, Tekst: string;
begin
  Q := Sp('select trim(rdb$package_name) navn, rdb$package_header_source hode, ' +
    'rdb$package_body_source kropp from rdb$packages where coalesce(rdb$system_flag, 0) = 0 order by 1');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      Tekst := 'create or alter package ' + Navn + LineEnding + 'as' + LineEnding +
        Trim(Q.FieldByName('HODE').AsString);
      if Trim(Q.FieldByName('KROPP').AsString) <> '' then
        Tekst := Tekst + LineEnding + LineEnding + 'recreate package body ' + Navn + LineEnding +
          'as' + LineEnding + Trim(Q.FieldByName('KROPP').AsString);
      Legg(oaPakke, Navn, 'PK:' + Navn, '', Tekst);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesTriggere;
var
  Q: TIBSQL;
  Navn, Tab, Tekst: string;
begin
  Q := Sp('select trim(t.rdb$trigger_name) navn, trim(t.rdb$relation_name) tab, ' +
    't.rdb$trigger_type typ, coalesce(t.rdb$trigger_sequence, 0) pos, ' +
    'coalesce(t.rdb$trigger_inactive, 0) inaktiv, t.rdb$trigger_source kilde ' +
    'from rdb$triggers t where coalesce(t.rdb$system_flag, 0) = 0 ' +
    'and not exists (select 1 from rdb$check_constraints cc where cc.rdb$trigger_name = t.rdb$trigger_name) ' +
    'order by 1');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      Tab := Q.FieldByName('TAB').AsString;
      Tekst := 'create or alter trigger ' + Navn;
      if Tab <> '' then
        Tekst := Tekst + ' for ' + Tab;
      if Q.FieldByName('INAKTIV').AsInteger = 1 then
        Tekst := Tekst + ' inactive'
      else
        Tekst := Tekst + ' active';
      Tekst := Tekst + ' ' + TriggerTekst(Q.FieldByName('TYP').AsInt64) + ' position ' +
        Q.FieldByName('POS').AsString + LineEnding + Trim(Q.FieldByName('KILDE').AsString);
      Legg(oaTrigger, Navn, 'TR:' + Navn, Tab, Tekst);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesGeneratorer;
var
  Q: TIBSQL;
  Navn, Tekst, Kort: string;
  O: TSkjemaObjekt;
begin
  { Verdien er ikke med: den er nesten alltid ulik og sier ikke noe om strukturen. }
  Q := Prov('select trim(rdb$generator_name) navn, coalesce(rdb$initial_value, 0) startverdi, ' +
    'coalesce(rdb$generator_increment, 1) okning from rdb$generators ' +
    'where coalesce(rdb$system_flag, 0) = 0 order by 1',
    'select trim(rdb$generator_name) navn, 0 startverdi, 1 okning from rdb$generators ' +
    'where coalesce(rdb$system_flag, 0) = 0 order by 1');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      Tekst := 'create sequence ' + Navn;
      Kort := '';
      if Q.FieldByName('STARTVERDI').AsInt64 <> 0 then
        Kort := Kort + ' start with ' + Q.FieldByName('STARTVERDI').AsString;
      if Q.FieldByName('OKNING').AsInt64 <> 1 then
        Kort := Kort + ' increment by ' + Q.FieldByName('OKNING').AsString;
      O := Legg(oaGenerator, Navn, 'G:' + Navn, '', Tekst + Kort + ';');
      O.Kort := Trim(Kort);
      O.Okning := Q.FieldByName('OKNING').AsInt64;
      O.Startverdi := Q.FieldByName('STARTVERDI').AsInt64;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesUnntak;
var
  Q: TIBSQL;
  Navn: string;
  O: TSkjemaObjekt;
begin
  Q := Sp('select trim(rdb$exception_name) navn, rdb$message melding from rdb$exceptions ' +
    'where coalesce(rdb$system_flag, 0) = 0 order by 1');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      O := Legg(oaUnntak, Navn, 'E:' + Navn, '', 'create exception ' + Navn + ' ' +
        Sitert(Q.FieldByName('MELDING').AsString) + ';');
      O.Kort := Sitert(Q.FieldByName('MELDING').AsString);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.LesDomener;
var
  Q: TIBSQL;
  Navn, Typ: string;
  T: TTypeInfo;
  O: TSkjemaObjekt;
begin
  Q := Sp('select trim(f.rdb$field_name) navn, ' + TypeFelter + 'from rdb$fields f ' + TypeKobling +
    'where f.rdb$field_name not starting with ''RDB$'' and coalesce(f.rdb$system_flag, 0) = 0 ' +
    'order by 1');
  try
    while not Q.EOF do
    begin
      Navn := Q.FieldByName('NAVN').AsString;
      T := LesType(Q);
      Typ := TypeTekst(T);
      if HarTegnsett(T) and (T.Tegnsett <> '') then
        Typ := Typ + ' character set ' + T.Tegnsett;
      if T.Standard <> '' then
        Typ := Typ + ' ' + T.Standard;
      if T.IkkeNull then
        Typ := Typ + ' not null';
      if T.Sjekk <> '' then
        Typ := Typ + ' ' + T.Sjekk;
      if (T.Sortering <> '') and (T.Sortering <> T.Tegnsett) then
        Typ := Typ + ' collate ' + T.Sortering;
      O := Legg(oaDomene, Navn, 'D:' + Navn, '', 'create domain ' + Navn + ' as ' + Typ + ';');
      O.Kort := Typ;
      O.Typ := TypeTekst(T);
      if HarTegnsett(T) and (T.Tegnsett <> '') then
        O.Typ := O.Typ + ' character set ' + T.Tegnsett;
      O.Standard := T.Standard;
      O.IkkeNull := T.IkkeNull;
      O.Sjekk := T.Sjekk;
      if (T.Sortering <> '') and (T.Sortering <> T.Tegnsett) then
        O.Sortering := T.Sortering;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSkjema.Les(DB: TIBDatabase; Tr: TIBTransaction);
var
  Def, ViewFelt: TStringList;
  I, J: Integer;
  O: TSkjemaObjekt;
  L: TStringList;
  Felt, Rest: string;
begin
  FDB := DB;
  FTr := Tr;
  Def := TStringList.Create;
  Def.Sorted := True;
  Def.OwnsObjects := True;
  ViewFelt := TStringList.Create;
  ViewFelt.Sorted := True;
  ViewFelt.OwnsObjects := True;
  try
    { Tabellene og feltene må kunne leses; resten hoppes over med en melding
      hvis Firebird er for gammel til å ha det. }
    LesTabeller(Def);
    LesFelter(Def, ViewFelt);
    try LesNokler(Def); except on E: Exception do Feil.Add(Format(sSANokler, [EnLinjeFeil(E.Message)])); end;
    try LesSjekker(Def); except on E: Exception do Feil.Add(Format(sSASjekker, [EnLinjeFeil(E.Message)])); end;
    try LesIndekser(Def); except on E: Exception do Feil.Add(Format(sSAIndekser, [EnLinjeFeil(E.Message)])); end;
    try LesProsedyrer; except on E: Exception do Feil.Add(Format(sSAProsedyrer, [EnLinjeFeil(E.Message)])); end;
    try LesFunksjoner; except on E: Exception do Feil.Add(Format(sSAFunksjoner, [EnLinjeFeil(E.Message)])); end;
    try LesPakker; except on E: Exception do Feil.Add(Format(sSAPakker, [EnLinjeFeil(E.Message)])); end;
    try LesTriggere; except on E: Exception do Feil.Add(Format(sSATriggere, [EnLinjeFeil(E.Message)])); end;
    try LesGeneratorer; except on E: Exception do Feil.Add(Format(sSAGeneratorer, [EnLinjeFeil(E.Message)])); end;
    try LesUnntak; except on E: Exception do Feil.Add(Format(sSAUnntak, [EnLinjeFeil(E.Message)])); end;
    try LesDomener; except on E: Exception do Feil.Add(Format(sSADomener, [EnLinjeFeil(E.Message)])); end;
    { Teksten til tabeller og views: hele definisjonen, til visning. }
    for I := 0 to Antall - 1 do
    begin
      O := Obj(I);
      if O.Art = oaTabell then
      begin
        L := DefFor(Def, O.Navn);
        Felt := '';
        Rest := '';
        for J := 0 to L.Count - 1 do
          if Copy(L[J], 1, 2) = '  ' then
          begin
            if Felt <> '' then
              Felt := Felt + ',' + LineEnding;
            Felt := Felt + L[J];
          end
          else
            Rest := Rest + LineEnding + L[J];
        { Norm er bare hva slags tabell; feltene sammenlignes hver for seg. }
        O.Tekst := O.Tekst + ' (' + LineEnding + Felt + LineEnding + ');' + Rest;
      end
      else if O.Art = oaView then
      begin
        L := DefFor(ViewFelt, O.Navn);
        L.Delimiter := ',';
        L.StrictDelimiter := True;
        O.Tekst := 'create or alter view ' + O.Navn + ' (' +
          StringReplace(L.DelimitedText, ',', ', ', [rfReplaceAll]) + ')' + LineEnding + 'as' +
          LineEnding + O.Tekst;
        O.Norm := Normal(O.Tekst);
      end;
    end;
  finally
    Def.Free;
    ViewFelt.Free;
  end;
end;

{ ---------------------------------------------------------------- sammenligning }

function SammenlignFunn(A, B: Pointer): Integer;
var
  FA, FB: TFunn;
begin
  FA := TFunn(A);
  FB := TFunn(B);
  Result := Ord(FA.Hva) - Ord(FB.Hva);
  if Result = 0 then
    Result := Ord(FA.Objekt.Art) - Ord(FB.Objekt.Art);
  if Result = 0 then
    Result := CompareText(FA.Objekt.Navn, FB.Objekt.Navn);
end;

procedure SammenlignSkjema(A, B: TSkjema; Funn: TObjectList; out Like: Integer);
var
  I: Integer;
  O, P: TSkjemaObjekt;
  F: TFunn;

  procedure Ny(Hva: TForskjell; OA, OB: TSkjemaObjekt);
  begin
    F := TFunn.Create;
    F.Hva := Hva;
    F.A := OA;
    F.B := OB;
    Funn.Add(F);
  end;

begin
  Like := 0;
  for I := 0 to A.Antall - 1 do
  begin
    O := A.Obj(I);
    P := B.Finn(O.Nokkel);
    if P = nil then
    begin
      { Mangler hele tabellen, står feltene og nøklene i tabellens tekst. }
      if (O.Tabell = '') or B.HarTabell(O.Tabell) then
        Ny(fkBareA, O, nil);
    end
    else if O.Norm <> P.Norm then
      Ny(fkUlik, O, P)
    else
      Inc(Like);
  end;
  for I := 0 to B.Antall - 1 do
  begin
    O := B.Obj(I);
    if A.Finn(O.Nokkel) = nil then
      if (O.Tabell = '') or A.HarTabell(O.Tabell) then
        Ny(fkBareB, nil, O);
  end;
  Funn.Sort(@SammenlignFunn);
end;

procedure MerkUlikeLinjer(const TA, TB: string; out MA, MB: TBoolListe);
const
  Maks = 2500;
var
  LA, LB: TStringList;
  NA, NB: array of string;
  D: array of array of Integer;
  I, J, N, M: Integer;
begin
  { Linjer som ikke er med i den lengste felles delfølgen, er endret.
    Mellomrom og tomme linjer teller ikke. }
  LA := TStringList.Create;
  LB := TStringList.Create;
  try
    LA.Text := TA;
    LB.Text := TB;
    N := LA.Count;
    M := LB.Count;
    SetLength(MA, N);
    SetLength(MB, M);
    SetLength(NA, N);
    SetLength(NB, M);
    for I := 0 to N - 1 do
      NA[I] := Normal(LA[I]);
    for J := 0 to M - 1 do
      NB[J] := Normal(LB[J]);
    if (N > Maks) or (M > Maks) then
    begin
      { For store til tabellen: merk linjer som ikke finnes på den andre siden. }
      LB.Text := StringReplace(Normal(TB), #10, LineEnding, [rfReplaceAll]);
      LA.Text := StringReplace(Normal(TA), #10, LineEnding, [rfReplaceAll]);
      LA.Sorted := True;
      LB.Sorted := True;
      for I := 0 to N - 1 do
        MA[I] := (NA[I] <> '') and (LB.IndexOf(NA[I]) < 0);
      for J := 0 to M - 1 do
        MB[J] := (NB[J] <> '') and (LA.IndexOf(NB[J]) < 0);
      Exit;
    end;
    SetLength(D, N + 1, M + 1);
    for I := N - 1 downto 0 do
      for J := M - 1 downto 0 do
        if NA[I] = NB[J] then
          D[I][J] := D[I + 1][J + 1] + 1
        else
          D[I][J] := Max(D[I + 1][J], D[I][J + 1]);
    for I := 0 to N - 1 do
      MA[I] := NA[I] <> '';
    for J := 0 to M - 1 do
      MB[J] := NB[J] <> '';
    I := 0;
    J := 0;
    while (I < N) and (J < M) do
      if NA[I] = NB[J] then
      begin
        MA[I] := False;
        MB[J] := False;
        Inc(I);
        Inc(J);
      end
      else if D[I + 1][J] >= D[I][J + 1] then
        Inc(I)
      else
        Inc(J);
  finally
    LA.Free;
    LB.Free;
  end;
end;

{ ---------------------------------------------------------------- skript: gjør B lik A }

type
  TFase = (fsBareB, fsDropFk, fsDropAndre, fsGrunn, fsTabell, fsFelt, fsNokkel, fsFk, fsIndeks,
    fsStubb, fsView, fsFunk, fsPakkehode, fsPros, fsPakkekropp, fsTrigger, fsManuelt);

function FaseTittel(V: TFase): string;
begin
  case V of
    fsBareB: Result := sFaseBareB;
    fsDropFk: Result := sFaseDropFk;
    fsDropAndre: Result := sFaseDropAndre;
    fsGrunn: Result := sFaseGrunn;
    fsTabell: Result := sFaseTabell;
    fsFelt: Result := sFaseFelt;
    fsNokkel: Result := sFaseNokkel;
    fsFk: Result := sFaseFk;
    fsIndeks: Result := sFaseIndeks;
    fsStubb: Result := sFaseStubb;
    fsView: Result := sFaseView;
    fsFunk: Result := sFaseFunk;
    fsPakkehode: Result := sFasePakkehode;
    fsPros: Result := sFasePros;
    fsPakkekropp: Result := sFasePakkekropp;
    fsTrigger: Result := sFaseTrigger;
    fsManuelt: Result := sFaseManuelt;
  else
    Result := '';
  end;
end;

const
  { Fasene som er PSQL og skrives med ^ som skilletegn. }
  PsqlFaser = [fsStubb, fsView, fsFunk, fsPakkehode, fsPros, fsPakkekropp, fsTrigger];

function Kommentert(const S: string): string;
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    L.Text := S;
    for I := 0 to L.Count - 1 do
      L[I] := '-- ' + L[I];
    Result := TrimRight(L.Text);
  finally
    L.Free;
  end;
end;

function FeltNavn(O: TSkjemaObjekt): string;
begin
  Result := O.DbNavn;
  if Result = '' then
    Result := Copy(O.Navn, Pos('.', O.Navn) + 1, MaxInt);
end;

function DropTekst(O: TSkjemaObjekt): string;
begin
  case O.Art of
    oaTabell: Result := 'drop table ' + O.Navn + ';';
    oaFelt: Result := 'alter table ' + O.Tabell + ' drop ' + FeltNavn(O) + ';';
    oaNokkel, oaSjekk: Result := 'alter table ' + O.Tabell + ' drop constraint ' + O.DbNavn + ';';
    oaIndeks: Result := 'drop index ' + O.DbNavn + ';';
    oaView: Result := 'drop view ' + O.Navn + ';';
    oaProsedyre: Result := 'drop procedure ' + O.Navn + ';';
    oaFunksjon:
      if O.Udf then
        Result := 'drop external function ' + O.Navn + ';'
      else
        Result := 'drop function ' + O.Navn + ';';
    oaPakke: Result := 'drop package body ' + O.Navn + ';' + LineEnding + 'drop package ' + O.Navn + ';';
    oaTrigger: Result := 'drop trigger ' + O.Navn + ';';
    oaGenerator: Result := 'drop sequence ' + O.Navn + ';';
    oaUnntak: Result := 'drop exception ' + O.Navn + ';';
    oaDomene: Result := 'drop domain ' + O.Navn + ';';
  end;
end;

function TekstLengde(const Typ: string): Integer;
var
  P, Q: Integer;
begin
  { Lengden i CHAR(n) og VARCHAR(n); -1 for andre typer. }
  Result := -1;
  if (Copy(Typ, 1, 5) <> 'CHAR(') and (Copy(Typ, 1, 8) <> 'VARCHAR(') then
    Exit;
  P := Pos('(', Typ);
  Q := Pos(')', Typ);
  Result := StrToIntDef(Copy(Typ, P + 1, Q - P - 1), -1);
end;

function Kortere(const NyTyp, GammelTyp: string): Boolean;
begin
  { Firebird lar ikke et tekstfelt bli kortere med alter … type. }
  Result := (TekstLengde(NyTyp) >= 0) and (TekstLengde(GammelTyp) >= 0) and
    (TekstLengde(NyTyp) < TekstLengde(GammelTyp));
end;

function LagSkript(A, B: TSkjema; Valgte: TList; const NavnA, NavnB: string;
  out Antall: Integer): string;
var
  Faser: array[TFase] of TStringList;
  Fase: TFase;
  Gjort: TStringList;   { nøkler for det som allerede er med, så ingenting kommer to ganger }
  I: Integer;
  F: TFunn;
  Ut: TStringList;
  Term: Boolean;

  procedure Legg(Fa: TFase; const S: string);
  begin
    Faser[Fa].Add(S);
  end;

  procedure Psql(Fa: TFase; const S: string);
  begin
    Faser[Fa].Add(TrimRight(S) + '^');
  end;

  function Forste(const Hva: string): Boolean;
  begin
    { True første gang Hva kommer; deretter False. }
    Result := Gjort.IndexOf(Hva) < 0;
    if Result then
      Gjort.Add(Hva);
  end;

  procedure Ny(O: TSkjemaObjekt); forward;

  procedure DropB(O: TSkjemaObjekt; Fa: TFase);
  begin
    if Forste('drop ' + O.Nokkel) then
      Legg(Fa, DropTekst(O));
  end;

  { Fremmednøkler i B som peker på Tab må vike før nøkkelen der endres, og
    legges på igjen (slik de er i A) etterpå. }
  procedure FkTil(const Tab: string);
  var
    J: Integer;
    O, P: TSkjemaObjekt;
  begin
    for J := 0 to B.Antall - 1 do
    begin
      O := B.Obj(J);
      if (O.Art = oaNokkel) and (O.Typ = 'FK') and (O.Til = Tab) then
      begin
        DropB(O, fsDropFk);
        P := A.Finn(O.Nokkel);
        if P <> nil then
          Ny(P);
      end;
    end;
  end;

  procedure Ny(O: TSkjemaObjekt);
  var
    J: Integer;
    P: TSkjemaObjekt;
    S: string;
  begin
    if not Forste('ny ' + O.Nokkel) then
      Exit;
    case O.Art of
      oaTabell:
        begin
          { create table er teksten frem til og med «);», resten er nøkler og indekser. }
          S := O.Tekst;
          J := Pos(LineEnding + ');', S);
          if J > 0 then
            S := Copy(S, 1, J + Length(LineEnding) + 1);
          Legg(fsTabell, S);
          for J := 0 to A.Antall - 1 do
          begin
            P := A.Obj(J);
            if (P.Tabell = O.Navn) and (P.Art in [oaNokkel, oaSjekk, oaIndeks, oaTrigger]) then
              Ny(P);
          end;
        end;
      oaFelt:
        begin
          if O.IkkeNull and (O.Standard = '') and not O.Beregnet then
            Legg(fsFelt, Format(sSKObsNOTNULLUtenStandardverdiFeiler, [O.Tabell]));
          Legg(fsFelt, 'alter table ' + O.Tabell + ' add ' + O.Tekst + ';');
        end;
      oaNokkel:
        if O.Typ = 'FK' then
          Legg(fsFk, O.Tekst)
        else
          Legg(fsNokkel, O.Tekst);
      oaSjekk:
        Legg(fsNokkel, O.Tekst);
      oaIndeks:
        Legg(fsIndeks, O.Tekst);
      oaView:
        Psql(fsView, O.Tekst);
      oaProsedyre:
        begin
          if O.Stubb <> '' then
            Psql(fsStubb, O.Stubb);
          Psql(fsPros, O.Tekst);
        end;
      oaFunksjon:
        if O.Udf then
          Legg(fsGrunn, O.Tekst + ';')
        else
        begin
          if O.Stubb <> '' then
            Psql(fsStubb, O.Stubb);
          Psql(fsFunk, O.Tekst);
        end;
      oaPakke:
        begin
          J := Pos('recreate package body', O.Tekst);
          if J > 0 then
          begin
            Psql(fsPakkehode, Copy(O.Tekst, 1, J - 1));
            Psql(fsPakkekropp, Copy(O.Tekst, J, MaxInt));
          end
          else
            Psql(fsPakkehode, O.Tekst);
        end;
      oaTrigger:
        Psql(fsTrigger, O.Tekst);
      oaGenerator, oaUnntak, oaDomene:
        Legg(fsGrunn, O.Tekst);
    end;
  end;

  procedure EndreFelt(OA, OB: TSkjemaObjekt);
  var
    Pre, S: string;
  begin
    Pre := 'alter table ' + OA.Tabell + ' alter ' + FeltNavn(OA);
    if OA.Beregnet or OB.Beregnet then
    begin
      if OA.Beregnet and OB.Beregnet then
        Legg(fsFelt, Pre + ' ' + OA.Typ + ';')
      else
        Legg(fsManuelt, Format(sSKErBeregnetIBareDenEne, [OA.Navn, Kommentert(DropTekst(OB) + LineEnding + 'alter table ' + OA.Tabell + ' add ' + OA.Tekst + ';')]));
      Exit;
    end;
    if (OA.Typ <> OB.Typ) or (OA.Sortering <> OB.Sortering) then
    begin
      S := Pre + ' type ' + OA.Typ;
      if OA.Sortering <> '' then
        S := S + ' collate ' + OA.Sortering;
      if Kortere(OA.Typ, OB.Typ) then
        Legg(fsManuelt, Format(sSKErKortereIAEnnI, [OA.Navn, OA.Typ, OB.Typ]))
      else
        Legg(fsFelt, S + ';');
    end;
    if OA.Standard <> OB.Standard then
    begin
      if OA.Standard = '' then
        Legg(fsFelt, Pre + ' drop default;')
      else
        Legg(fsFelt, Pre + ' set ' + OA.Standard + ';');
    end;
    if OA.IkkeNull and not OB.IkkeNull then
    begin
      Legg(fsFelt, Format(sSKObsFeilerHvisErTomtNull, [OA.Navn]));
      Legg(fsFelt, Pre + ' set not null;');
    end
    else if OB.IkkeNull and not OA.IkkeNull then
      Legg(fsFelt, Pre + ' drop not null;');
    if OA.Ident <> OB.Ident then
      Legg(fsManuelt, Format(sSKIdentitetGeneratedAsIdentityErUlik, [OA.Navn]));
  end;

  procedure EndreDomene(OA, OB: TSkjemaObjekt);
  var
    Pre: string;
  begin
    Pre := 'alter domain ' + OA.Navn;
    if OA.Typ <> OB.Typ then
    begin
      if Kortere(OA.Typ, OB.Typ) then
        Legg(fsManuelt, Format(sSKDomenetErKortereIAEnn, [OA.Navn, OA.Typ, OB.Typ]))
      else
        Legg(fsGrunn, Pre + ' type ' + OA.Typ + ';');
    end;
    if OA.Standard <> OB.Standard then
    begin
      if OA.Standard = '' then
        Legg(fsGrunn, Pre + ' drop default;')
      else
        Legg(fsGrunn, Pre + ' set ' + OA.Standard + ';');
    end;
    if OA.IkkeNull and not OB.IkkeNull then
    begin
      Legg(fsGrunn, Format(sSKObsFeilerHvisEtFeltMed, [OA.Navn]));
      Legg(fsGrunn, Pre + ' set not null;');
    end
    else if OB.IkkeNull and not OA.IkkeNull then
      Legg(fsGrunn, Pre + ' drop not null;');
    if Normal(OA.Sjekk) <> Normal(OB.Sjekk) then
    begin
      if OB.Sjekk <> '' then
        Legg(fsGrunn, Pre + ' drop constraint;');
      if OA.Sjekk <> '' then
        Legg(fsGrunn, Pre + ' add ' + OA.Sjekk + ';');
    end;
    if OA.Sortering <> OB.Sortering then
      Legg(fsManuelt, Format(sSKDomenetHarUlikSorteringCollateDet, [OA.Navn]));
  end;

  procedure Endre(OA, OB: TSkjemaObjekt);
  var
    J: Integer;
  begin
    if not Forste('endre ' + OA.Nokkel) then
      Exit;
    case OA.Art of
      oaTabell:
        Legg(fsManuelt, Format(sSKErEnAnnenSlagsTabellI, [OA.Navn, Normal(OA.Norm), Normal(OB.Norm)]));
      oaFelt:
        EndreFelt(OA, OB);
      oaNokkel, oaSjekk:
        begin
          if (OA.Art = oaNokkel) and (OA.Typ = 'FK') then
            DropB(OB, fsDropFk)
          else
          begin
            if (OA.Art = oaNokkel) then
              FkTil(OA.Tabell);
            DropB(OB, fsDropAndre);
          end;
          Ny(OA);
        end;
      oaIndeks:
        if Normal(OA.Grunn) = Normal(OB.Grunn) then
        begin
          if OA.Inaktiv then
            Legg(fsIndeks, 'alter index ' + OB.DbNavn + ' inactive;')
          else
            Legg(fsIndeks, 'alter index ' + OB.DbNavn + ' active;');
        end
        else
        begin
          DropB(OB, fsDropAndre);
          Ny(OA);
        end;
      oaView, oaProsedyre, oaTrigger:
        begin
          { create or alter: ingen tom utgave trengs, den finnes allerede i B. }
          case OA.Art of
            oaView: Psql(fsView, OA.Tekst);
            oaProsedyre: Psql(fsPros, OA.Tekst);
          else
            Psql(fsTrigger, OA.Tekst);
          end;
        end;
      oaFunksjon:
        if OA.Udf or OB.Udf then
          Legg(fsManuelt, Format(sSKErEnEksternFunksjonUDFI, [OA.Navn, Kommentert(OA.Tekst)]))
        else
          Psql(fsFunk, OA.Tekst);
      oaPakke:
        begin
          J := Pos('recreate package body', OA.Tekst);
          if J > 0 then
          begin
            Psql(fsPakkehode, Copy(OA.Tekst, 1, J - 1));
            Psql(fsPakkekropp, Copy(OA.Tekst, J, MaxInt));
          end
          else
            Psql(fsPakkehode, OA.Tekst);
        end;
      oaGenerator:
        begin
          if OA.Okning <> OB.Okning then
            Legg(fsGrunn, 'alter sequence ' + OA.Navn + ' increment by ' + IntToStr(OA.Okning) + ';');
          if OA.Startverdi <> OB.Startverdi then
            Legg(fsManuelt, Format(sSKStartverdienErUlikDenEndresIkke, [OA.Navn]));
        end;
      oaUnntak:
        Legg(fsGrunn, StringReplace(OA.Tekst, 'create exception', 'create or alter exception', []));
      oaDomene:
        EndreDomene(OA, OB);
    end;
  end;

begin
  Antall := 0;
  Gjort := TStringList.Create;
  Gjort.Sorted := True;
  Ut := TStringList.Create;
  for Fase := Low(TFase) to High(TFase) do
    Faser[Fase] := TStringList.Create;
  try
    for I := 0 to Valgte.Count - 1 do
    begin
      F := TFunn(Valgte[I]);
      case F.Hva of
        fkBareA: Ny(F.A);
        fkUlik: Endre(F.A, F.B);
        fkBareB: if Forste('drop ' + F.B.Nokkel) then
                   Legg(fsBareB, Kommentert(DropTekst(F.B)));
      end;
    end;
    Ut.Add(Format(sSKSkriptSomGjorBLikA, [FormatDateTime('d.m.yyyy hh:nn', Now)]));
    Ut.Add(Format(sSKAFasit, [NavnA]));
    Ut.Add(Format(sSKBEndres, [NavnB]));
    Ut.Add('');
    Ut.Add(sSKKjorDetMensDuErKoblet);
    Ut.Add(sSKDetSomBareFinnesIB);
    Ut.Add(sSKSetningerSomKanFeilePaGrunn);
    Term := False;
    for Fase := Low(TFase) to High(TFase) do
      if Faser[Fase].Count > 0 then
      begin
        if (Fase in PsqlFaser) and not Term then
        begin
          Ut.Add('');
          Ut.Add('set term ^ ;');
          Term := True;
        end
        else if not (Fase in PsqlFaser) and Term then
        begin
          Ut.Add('');
          Ut.Add('set term ; ^');
          Term := False;
        end;
        Ut.Add('');
        Ut.Add('/* ' + FaseTittel(Fase) + ' */');
        for I := 0 to Faser[Fase].Count - 1 do
        begin
          if Fase in PsqlFaser then
            Ut.Add('');
          Ut.Add(Faser[Fase][I]);
          if (Fase <> fsBareB) and (Fase <> fsManuelt) and (Copy(Faser[Fase][I], 1, 2) <> '--') then
            Inc(Antall);
        end;
      end;
    if Term then
    begin
      Ut.Add('');
      Ut.Add('set term ; ^');
    end;
    Result := TrimRight(Ut.Text);
  finally
    for Fase := Low(TFase) to High(TFase) do
      Faser[Fase].Free;
    Ut.Free;
    Gjort.Free;
  end;
end;

{ ---------------------------------------------------------------- visning }

constructor TSammenligningVisning.Create(AOwner: TComponent);
var
  L: TLabel;
  Deler: TSplitter;
  X: Integer;

  function Etikett(const Tekst: string; Venstre: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := FTopp;
    Result.Caption := Tekst;
    Result.Left := Venstre;
    Result.Top := 10;
  end;

  function Kombo(Venstre: Integer): TComboBox;
  begin
    Result := TComboBox.Create(Self);
    Result.Parent := FTopp;
    Result.Style := csDropDownList;
    Result.SetBounds(Venstre, 5, 220, 26);
  end;

begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  FFunn := TObjectList.Create(True);
  FSkjemaA := TSkjema.Create;
  FSkjemaB := TSkjema.Create;

  FTopp := TPanel.Create(Self);
  FTopp.Parent := Self;
  FTopp.Align := alTop;
  FTopp.Height := 36;
  FTopp.BevelOuter := bvNone;
  X := 8;
  L := Etikett('A:', X);
  FKomboA := Kombo(X + 20);
  FBytt := TButton.Create(Self);
  FBytt.Parent := FTopp;
  FBytt.SetBounds(X + 248, 5, 34, 26);
  FBytt.Caption := '⇄';
  FBytt.Hint := sSAByttAOgB;
  FBytt.ShowHint := True;
  FBytt.OnClick := @ByttClick;
  L := Etikett('B:', X + 292);
  FKomboB := Kombo(X + 312);
  FKnapp := TButton.Create(Self);
  FKnapp.Parent := FTopp;
  FKnapp.SetBounds(X + 544, 5, 110, 26);
  FKnapp.Caption := sSASammenlign;
  FKnapp.OnClick := @KnappClick;
  FSkriptKnapp := TButton.Create(Self);
  FSkriptKnapp.Parent := FTopp;
  FSkriptKnapp.SetBounds(X + 662, 5, 180, 26);
  FSkriptKnapp.Caption := sSASkriptGjorBLikA;
  FSkriptKnapp.Hint := sSALagerEtSQLSkriptSomEndrer;
  FSkriptKnapp.ShowHint := True;
  FSkriptKnapp.Enabled := False;
  FSkriptKnapp.OnClick := @SkriptAltClick;
  if L = nil then;

  FListe := TTreeView.Create(Self);
  FListe.Parent := Self;
  FListe.Align := alLeft;
  FListe.Width := 320;
  FListe.ReadOnly := True;
  FListe.HideSelection := False;
  FListe.OnChange := @ListeValgt;
  FListeMeny := TPopupMenu.Create(Self);
  FListeMeny.Items.Add(NewItem(sSMSkriptForDetValgteGjorBLikA, 0, False, True, @SkriptValgtClick, 0, ''));
  FListeMeny.Items.Add(NewItem(sSMSkriptForAltGjorBLikA, 0, False, True, @SkriptAltClick, 0, ''));
  FListe.PopupMenu := FListeMeny;

  Deler := TSplitter.Create(Self);
  Deler.Parent := Self;
  Deler.Align := alLeft;
  Deler.Left := 500;
  Deler.Width := 6;

  FHoyre := TPanel.Create(Self);
  FHoyre.Parent := Self;
  FHoyre.Align := alClient;
  FHoyre.BevelOuter := bvNone;
  FHoyre.OnResize := @HoyreResize;

  FPanelA := TPanel.Create(Self);
  FPanelA.Parent := FHoyre;
  FPanelA.Align := alLeft;
  FPanelA.BevelOuter := bvNone;
  FTittelA := TLabel.Create(Self);
  FTittelA.Parent := FPanelA;
  FTittelA.Align := alTop;
  FTittelA.BorderSpacing.Around := 4;
  FTittelA.Font.Style := [fsBold];
  EdA := TSynEdit.Create(Self);
  EdA.Parent := FPanelA;
  EdA.Align := alClient;
  EdA.ReadOnly := True;
  EdA.OnSpecialLineMarkup := @LinjeFargerA;
  EdA.OnStatusChange := @Rullet;

  Deler := TSplitter.Create(Self);
  Deler.Parent := FHoyre;
  Deler.Align := alLeft;
  Deler.Left := 400;
  Deler.Width := 6;

  FPanelB := TPanel.Create(Self);
  FPanelB.Parent := FHoyre;
  FPanelB.Align := alClient;
  FPanelB.BevelOuter := bvNone;
  FTittelB := TLabel.Create(Self);
  FTittelB.Parent := FPanelB;
  FTittelB.Align := alTop;
  FTittelB.BorderSpacing.Around := 4;
  FTittelB.Font.Style := [fsBold];
  EdB := TSynEdit.Create(Self);
  EdB.Parent := FPanelB;
  EdB.Align := alClient;
  EdB.ReadOnly := True;
  EdB.OnSpecialLineMarkup := @LinjeFargerB;
  EdB.OnStatusChange := @Rullet;
  FTittelA.Caption := 'A';
  FTittelB.Caption := 'B';
end;

destructor TSammenligningVisning.Destroy;
begin
  FFunn.Free;
  FSkjemaA.Free;
  FSkjemaB.Free;
  inherited Destroy;
end;

procedure TSammenligningVisning.Rullet(Sender: TObject; Changes: TSynStatusChanges);
var
  Fra, Til: TSynEdit;
begin
  { De to sidene ruller sammen, så like deler står omtrent ved siden av hverandre. }
  if FSynker or ((Changes * [scTopLine, scLeftChar]) = []) then
    Exit;
  Fra := TSynEdit(Sender);
  if Fra = EdA then
    Til := EdB
  else
    Til := EdA;
  FSynker := True;
  try
    Til.TopLine := Fra.TopLine;
    Til.LeftChar := Fra.LeftChar;
  finally
    FSynker := False;
  end;
end;

procedure TSammenligningVisning.SamleFunn(Node: TTreeNode; L: TList);
var
  N: TTreeNode;
begin
  if Node.Data <> nil then
    L.Add(Node.Data);
  N := Node.GetFirstChild;
  while N <> nil do
  begin
    SamleFunn(N, L);
    N := N.GetNextSibling;
  end;
end;

procedure TSammenligningVisning.Skript(Node: TTreeNode);
var
  L: TList;
  I, Antall: Integer;
  Tekst: string;
begin
  if FFunn.Count = 0 then
  begin
    Melde(sSAIngenForskjellerALageSkriptFor);
    Exit;
  end;
  L := TList.Create;
  try
    if Node = nil then
      for I := 0 to FFunn.Count - 1 do
        L.Add(FFunn[I])
    else
      SamleFunn(Node, L);
    if L.Count = 0 then
    begin
      Melde(sSADetValgteHarIngenForskjeller);
      Exit;
    end;
    Tekst := LagSkript(FSkjemaA, FSkjemaB, L, FNavnA, FNavnB, Antall);
  finally
    L.Free;
  end;
  if Assigned(OnSkript) then
    OnSkript(Tekst, FNavnB, Antall);
end;

procedure TSammenligningVisning.LagSkriptFor(Node: TTreeNode);
begin
  Skript(Node);
end;

procedure TSammenligningVisning.SkriptAltClick(Sender: TObject);
begin
  Skript(nil);
end;

procedure TSammenligningVisning.SkriptValgtClick(Sender: TObject);
begin
  if FListe.Selected = nil then
    Melde(sSAVelgNoeIListenForst)
  else
    Skript(FListe.Selected);
end;

procedure TSammenligningVisning.HoyreResize(Sender: TObject);
begin
  FPanelA.Width := (FHoyre.ClientWidth - 6) div 2;
end;

procedure TSammenligningVisning.Melde(const Tekst: string);
begin
  if Assigned(OnMelding) then
    OnMelding(Tekst);
end;

procedure TSammenligningVisning.SettTilkoblinger(Navn: TStrings);
var
  A, B: string;
begin
  A := FKomboA.Text;
  B := FKomboB.Text;
  FKomboA.Items.Assign(Navn);
  FKomboB.Items.Assign(Navn);
  FKomboA.ItemIndex := FKomboA.Items.IndexOf(A);
  FKomboB.ItemIndex := FKomboB.Items.IndexOf(B);
end;

procedure TSammenligningVisning.VelgA(const Navn: string);
begin
  FKomboA.ItemIndex := FKomboA.Items.IndexOf(Navn);
  if FKomboB.ItemIndex = FKomboA.ItemIndex then
    FKomboB.ItemIndex := -1;
end;

procedure TSammenligningVisning.ByttClick(Sender: TObject);
var
  I: Integer;
begin
  I := FKomboA.ItemIndex;
  FKomboA.ItemIndex := FKomboB.ItemIndex;
  FKomboB.ItemIndex := I;
end;

procedure TSammenligningVisning.KnappClick(Sender: TObject);
begin
  Sammenlign;
end;

function TSammenligningVisning.LesSkjema(Indeks: Integer; S: TSkjema): Boolean;
var
  DB: TIBDatabase;
  Tr: TIBTransaction;
begin
  Result := False;
  DB := TIBDatabase.Create(nil);
  Tr := TIBTransaction.Create(nil);
  try
    DB.LoginPrompt := False;
    DB.SQLDialect := 3;
    if not Assigned(OnKoble) or not OnKoble(Indeks, DB) then
      Exit;
    DB.Connected := True;
    try
      Tr.DefaultDatabase := DB;
      Tr.Params.Add('read');
      Tr.Params.Add('read_committed');
      Tr.Params.Add('rec_version');
      Tr.Params.Add('nowait');
      Tr.StartTransaction;
      try
        S.Les(DB, Tr);
      finally
        Tr.Rollback;
      end;
    finally
      DB.Connected := False;
    end;
    Result := True;
  finally
    Tr.Free;
    DB.Free;
  end;
end;

procedure TSammenligningVisning.Sammenlign;
var
  Like: Integer;
  Start: QWord;
begin
  if (FKomboA.ItemIndex < 0) or (FKomboB.ItemIndex < 0) then
  begin
    Melde(sSAVelgToDatabaserAOgB);
    Exit;
  end;
  if FKomboA.ItemIndex = FKomboB.ItemIndex then
  begin
    Melde(sSAAOgBErSammeTilkobling);
    Exit;
  end;
  FNavnA := FKomboA.Text;
  FNavnB := FKomboB.Text;
  FListe.Items.Clear;
  FFunn.Clear;
  FSkriptKnapp.Enabled := False;
  EdA.Clear;
  EdB.Clear;
  FreeAndNil(FSkjemaA);
  FreeAndNil(FSkjemaB);
  FSkjemaA := TSkjema.Create;
  FSkjemaB := TSkjema.Create;
  Start := GetTickCount64;
  Screen.Cursor := crHourGlass;
  try
    try
      Melde(Format(sSALeser, [FNavnA]));
      Application.ProcessMessages;
      if not LesSkjema(FKomboA.ItemIndex, FSkjemaA) then
      begin
        Melde(sSAAvbrutt);
        Exit;
      end;
      Melde(Format(sSALeser, [FNavnB]));
      Application.ProcessMessages;
      if not LesSkjema(FKomboB.ItemIndex, FSkjemaB) then
      begin
        Melde(sSAAvbrutt);
        Exit;
      end;
    except
      on E: Exception do
      begin
        Melde(Format(sSAKunneIkkeLese, [StringReplace(Trim(E.Message), LineEnding, ' ', [rfReplaceAll])]));
        FListe.Items.Add(nil, Format(sSAFeil, [StringReplace(Trim(E.Message), LineEnding, ' ', [rfReplaceAll])]));
        Exit;
      end;
    end;
    SammenlignSkjema(FSkjemaA, FSkjemaB, FFunn, Like);
    FyllListe(Like, GetTickCount64 - Start);
    FSkriptKnapp.Enabled := FFunn.Count > 0;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TSammenligningVisning.FyllListe(Like: Integer; Tid: QWord);
var
  Topp: array[TForskjell] of TTreeNode;
  Antall: array[TForskjell] of Integer;
  Hva: TForskjell;
  Art: TObjArt;
  I, J, Startindeks: Integer;
  F: TFunn;
  Gruppe, N: TTreeNode;
  Tekst: string;

  function Tittel(H: TForskjell): string;
  begin
    case H of
      fkUlik: Result := Format(sSAUlikeIOg, [FNavnA, FNavnB]);
      fkBareA: Result := Format(sSABareIA, [FNavnA]);
    else
      Result := Format(sSABareIB, [FNavnB]);
    end;
  end;

begin
  FListe.Items.BeginUpdate;
  try
    FListe.Items.Clear;
    for Hva := Low(TForskjell) to High(TForskjell) do
    begin
      Topp[Hva] := nil;
      Antall[Hva] := 0;
    end;
    I := 0;
    while I < FFunn.Count do
    begin
      F := TFunn(FFunn[I]);
      Hva := F.Hva;
      Art := F.Objekt.Art;
      if Topp[Hva] = nil then
        Topp[Hva] := FListe.Items.Add(nil, Tittel(Hva));
      { Alle funn med samme forskjell og art under én gruppe. }
      Startindeks := I;
      while (I < FFunn.Count) and (TFunn(FFunn[I]).Hva = Hva) and
            (TFunn(FFunn[I]).Objekt.Art = Art) do
        Inc(I);
      Gruppe := FListe.Items.AddChild(Topp[Hva], ArtNavn(Art) + ' (' + IntToStr(I - Startindeks) + ')');
      for J := Startindeks to I - 1 do
      begin
        F := TFunn(FFunn[J]);
        Tekst := F.Objekt.Navn;
        if (Hva = fkUlik) and (F.A.Kort <> '') and (F.B.Kort <> '') then
          Tekst := Tekst + ':  ' + F.A.Kort + '  ≠  ' + F.B.Kort;
        N := FListe.Items.AddChildObject(Gruppe, Tekst, F);
        if N = nil then;
        Inc(Antall[Hva]);
      end;
    end;
    for Hva := Low(TForskjell) to High(TForskjell) do
      if Topp[Hva] <> nil then
        Topp[Hva].Text := Topp[Hva].Text + ' (' + IntToStr(Antall[Hva]) + ')';
    if FFunn.Count = 0 then
      FListe.Items.Add(nil, Format(sSAIngenForskjellerIStrukturenLikeObj, [IntToStr(Like)]));
    for I := 0 to FSkjemaA.Feil.Count - 1 do
      FListe.Items.Add(nil, Format(sSAIkkeLestI, [FNavnA, FSkjemaA.Feil[I]]));
    for I := 0 to FSkjemaB.Feil.Count - 1 do
      FListe.Items.Add(nil, Format(sSAIkkeLestI, [FNavnB, FSkjemaB.Feil[I]]));
    if FFunn.Count <= 300 then
      FListe.FullExpand
    else
      for Hva := Low(TForskjell) to High(TForskjell) do
        if Topp[Hva] <> nil then
          Topp[Hva].Expand(False);
  finally
    FListe.Items.EndUpdate;
  end;
  if FListe.Items.Count > 0 then
    FListe.TopItem := FListe.Items[0];
  Melde(Format(sSAMotUlikeBareIABare,
    [FNavnA, FNavnB, Antall[fkUlik], Antall[fkBareA], Antall[fkBareB], Like, Tid / 1000]));
end;

procedure TSammenligningVisning.ListeValgt(Sender: TObject; Node: TTreeNode);
var
  F: TFunn;
begin
  EdA.Clear;
  EdB.Clear;
  SetLength(FMerkA, 0);
  SetLength(FMerkB, 0);
  FTittelA.Caption := 'A: ' + FNavnA;
  FTittelB.Caption := 'B: ' + FNavnB;
  if (Node = nil) or (Node.Data = nil) then
    Exit;
  F := TFunn(Node.Data);
  if F.A <> nil then
    EdA.Text := F.A.Tekst
  else
    EdA.Text := Format(sSAFinnesIkkeI, [FNavnA]);
  if F.B <> nil then
    EdB.Text := F.B.Tekst
  else
    EdB.Text := Format(sSAFinnesIkkeI, [FNavnB]);
  if F.Hva = fkUlik then
    MerkUlikeLinjer(F.A.Tekst, F.B.Tekst, FMerkA, FMerkB);
  EdA.Invalidate;
  EdB.Invalidate;
end;

procedure TSammenligningVisning.LinjeFargerA(Sender: TObject; Line: Integer; var Special: Boolean;
  Markup: TSynSelectedColor);
begin
  if (Line >= 1) and (Line <= Length(FMerkA)) and FMerkA[Line - 1] then
  begin
    Special := True;
    Markup.Background := $C8F0FF;
    Markup.Foreground := clNone;
  end;
end;

procedure TSammenligningVisning.LinjeFargerB(Sender: TObject; Line: Integer; var Special: Boolean;
  Markup: TSynSelectedColor);
begin
  if (Line >= 1) and (Line <= Length(FMerkB)) and FMerkB[Line - 1] then
  begin
    Special := True;
    Markup.Background := $C8F0FF;
    Markup.Foreground := clNone;
  end;
end;

end.
