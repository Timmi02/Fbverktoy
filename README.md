# Fbverktoy

Et verktøy for Firebird-databaser, skrevet i Lazarus/Free Pascal med IBX.
Det bygger på ibtool, et eldre Delphi-verktøy for InterBase.

## Hva det gjør

- Tre med servere og databaser. Lokale filer åpnes med innebygd Firebird,
  andre maskiner som `vert:/sti/til/database.fdb`.
- SQL-vindu med fargelegging og resultat i rutenett. Fargeleggingen kjenner
  Firebird-ord som recreate, returning, iif og boolean, og q-strenger
  (q'{…}') også over flere linjer.
  - Skript med flere setninger, også `SET TERM` og PSQL. Logg per setning,
    og valg om å stoppe eller fortsette ved feil.
  - DDL (create, alter, drop, comment, grant …) lagres med en gang, som
    AUTODDL i isql, både i skript og når én setning kjøres. Ulagrede
    endringer i data røres ikke.
  - Ctrl+Enter kjører setningen markøren står i.
  - Plan og statistikk: kjøretid, fetches, reads og lesinger per tabell.
    Tabeller som leses i sin helhet blir markert. Shift+F9 viser planen uten
    å kjøre.
  - Profilering av PSQL (Ctrl+F9, Firebird 5): setningen ved markøren kjøres
    med profileren, og fanen Profil viser prosedyrer, funksjoner, triggere og
    pakker sortert etter tid, kildekoden med antall og tid per linje (de
    dyreste linjene er markert) og spørringene inni med tilgangsvei. Det
    setningen endrer, rulles tilbake. Firebird lager tabellene PLG$PROF_… i
    databasen første gang (programmet spør først); målingene slettes etterpå.
  - Autofullføring av tabeller, felter, alias og nøkkelord (Ctrl+Mellomrom,
    og av seg selv etter `alias.`).
  - Eksport av resultatet: kopier celle, rad eller alt, eller lagre som CSV
    (norsk eller standard) og INSERT-setninger.
- Boken (bok-ikonet): generelle eksempler i `eksempler.sql` og egne spørringer
  per database i `sql/<navn>.sql`, eller i en fil du velger selv (SQL-fil i
  tilkoblingen). Begge er holdt utenfor git; standardeksemplene lages første
  gang programmet starter.
- Metadata for alle objekttyper. Tabeller, views og domener kan foldes ut til
  felter, nøkler, fremmednøkler, sjekker, triggere og indekser.
- Avhengigheter: «Brukes av» og «Bruker» under tabeller, views, domener,
  prosedyrer, funksjoner, triggere, generatorer, unntak og pakker, med feltene
  i parentes. Dobbeltklikk hopper til objektet.
- SQL-forslag i høyreklikkmenyen i treet: ny tabell, nytt felt, indeks,
  fremmednøkkel og trigger, endre type, navn og standardverdi på felter,
  aktiv/inaktiv for indekser og triggere, ny generatorverdi, og «Endre» som
  henter koden som `create or alter`. Forslaget legges i SQL-vinduet og kjøres
  ikke før du gjør det selv.
- Redigering i rutenettet for select fra én tabell (også «Vis data»): endre,
  ny rad og slett. Endrede celler er gule til Commit, og Commit viser først
  hva som er endret, nøkkelfelt som er endret og kaskader til andre tabeller.
  Raden finnes med primærnøkkelen, ellers med `RDB$DB_KEY`.
- ER-diagram (høyreklikk på databasen, eller fanen Diagram): tabeller som
  bokser med felter, relasjoner som streker med kråkefot. Ekte fremmednøkler
  tegnes heltrukket. Mangler de, som i databaser som kom fra Paradox, gjettes
  relasjoner ut fra feltnavn og type og tegnes stiplet (1:1 i grønt).
  - Plasseres automatisk; dra boksene dit du vil, og plasseringen huskes per
    database i `sql/<navn>.diagram`. Ctrl+musehjul zoomer.
  - Utsnitt: én tabell med naboene, fra diagrammet eller «Vis i diagram» i
    treet.
  - Høyreklikk på en strek: godkjenn eller fjern en gjettet relasjon, eller få
    SQL for å gjøre den til en ekte fremmednøkkel. Høyreklikk på et felt for å
    legge til en relasjon selv. Valgene lagres i samme fil.
  - Eksport som PNG, SVG og DXF (R12, med lag for tabeller, felter, typer og
    hver slags relasjon, for LibreCAD og AutoCAD), og utskrift på ett ark.
- Sammenligning av strukturen i to databaser (fanen Sammenlign, eller
  «Sammenlign med …» på databasen i treet): tabeller, felter, nøkler, sjekker,
  indekser, views, prosedyrer, funksjoner, pakker, triggere, generatorer,
  unntak og domener. Listen viser hva som er ulikt og hva som bare finnes i
  den ene, og definisjonene vises side om side med de endrede linjene merket.
  Mellomrom og tomme linjer teller ikke, og navn Firebird har laget selv
  (INTEG_…, RDB$…) gir ikke forskjeller. Databasene leses bare, ingenting
  endres.
  - «Skript: gjør B lik A» lager SQL i riktig rekkefølge: nøkler som må
    vike fjernes først, så domener, tabeller, felter, nøkler, indekser, views,
    funksjoner, pakker, prosedyrer og triggere (nye prosedyrer og funksjoner
    først som tomme utgaver, så de kan kalle hverandre). Høyreklikk i listen
    for skript for bare en del. Det som bare finnes i B, slettes ikke: det står
    som kommentarer. Skriptet legges merket i SQL-vinduet og kjøres ikke.
- Dobbeltklikk på et felt i resultatet viser innholdet som bilde (PNG, JPEG,
  GIF, BMP, TIFF, ICO, også Delphi-bilder med eget hode), tekst (UTF-8 eller
  Windows-1252, med linjebryting) eller hex for binærdata.
- System under hver database:
  - Statistikk med `gstat`
  - Validering, reparasjon og sweep med `gfix`
  - Backup og restore med `gbak`
  - Brukere: ny, endre og slett
  - Overvåking (MON$): transaksjonstellere og hvem som holder den eldste
    aktive transaksjonen, tilkoblinger med program og adresse, åpne
    transaksjoner og spørringer som kjører. Koble fra en tilkobling eller
    avbryt en spørring. Dobbeltklikk tar et nytt øyeblikksbilde.
- Hjelp på norsk og engelsk: F1 eller spørsmålstegnet til høyre i
  verktøylinjen. F1 åpner hjelpen ved delen om fanen eller ruten du står i.
- Dobbeltklikk på logoen til høyre i verktøylinjen viser Om-vinduet med
  versjon, Firebird-klient og serverversjonen til databasen du er koblet til.

## Bygge

Krever Lazarus 4 og IBX-pakken (`ibnongui.lpk`), og Firebird-klientbiblioteket
for å kjøre. Hjelpevinduet bruker TurboPowerIPro, som følger med Lazarus. `gbak`, `gstat` og `gfix` hentes fra `/opt/firebird/bin` eller
fra `PATH`.

    lazbuild fbverktoy.lpi

## Språk

Norsk eller engelsk velges i Om-vinduet eller ved å høyreklikke logoen, og
gjelder fra neste oppstart. Valget lagres i `innstillinger.ini` ved siden av
programmet. Uten valg er programmet på norsk; «Som systemet» følger språket
maskinen er satt opp med.

Tekstene er `resourcestring` på norsk, og oversettelsene ligger i
`languages/fbverktoy.<språk>.po`, som leses ved oppstart. Mappen må ligge ved
siden av programmet. Lazarus-IDE-en oppdaterer `.po`-filene når prosjektet
bygges (i18n er slått på). Med lazbuild gjør `lag_po.py` det samme:

    lazbuild fbverktoy.lpi && python3 lag_po.py --mangler

Nye tekster får tom oversettelse, og endrede tekster merkes fuzzy, så de ikke
brukes før oversettelsen er sett over. Et nytt språk er en kopi av
`fbverktoy.pot` med navnet `fbverktoy.<språk>.po`; valget i programmet har
foreløpig bare norsk og engelsk.

## Hjelp

Hjelpeteksten ligger i `hjelp/hjelp_nb.html` og `hjelp/hjelp_en.html` og er
bakt inn i programmet gjennom `hjelp.lrs`. Etter endringer i tekstene:

    lazres hjelp.lrs hjelp/hjelp_nb.html hjelp/hjelp_en.html

F1 hopper til ankrene `treet`, `system`, `resultat`, `sql`, `metadata`,
`plan`, `logg`, `diagram`, `sammenlign` og `profil`, så de må finnes i begge
filene.

## Tilkoblinger

Tilkoblingene lagres i `fbverktoy.ini` ved siden av programmet, med
rettigheter 600. Filen inneholder passord og er holdt utenfor git. Uten den
starter treet tomt: høyreklikk på Servere og velg «Ny database …».

## Ikoner

Ikonene er tegnet i koden (`LagIkoner` i `hoved.pas`). `lag_piksler.py`
laget pikselkoden fra BMP-ikonene til ibtool og trengs ikke for å bygge.

Logoen til Timland Data ligger i `logo.lrs`, laget med
`lazres logo.lrs td_logo.png td_liten.png`. `td_liten.png` er skalert ned til
verktøylinjen med litt tykkere streker.

## Lisens

MIT. Se `LICENSE`.
