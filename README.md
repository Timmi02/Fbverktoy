# Fbverktoy

Et verktøy for Firebird-databaser, skrevet i Lazarus/Free Pascal med IBX.
Det bygger på ibtool, et eldre Delphi-verktøy for InterBase.

## Hva det gjør

- Tre med servere og databaser. Lokale filer åpnes med innebygd Firebird,
  andre maskiner som `vert:/sti/til/database.fdb`.
- SQL-vindu med fargelegging, resultat i rutenett og egne eksempler
  (`eksempler.sql`).
- Metadata for alle objekttyper. Tabeller, views og domener kan foldes ut til
  felter, nøkler, fremmednøkler, sjekker, triggere og indekser.
- Dobbeltklikk på et felt i resultatet viser innholdet som bilde (PNG, JPEG,
  GIF, BMP, TIFF, ICO, også Delphi-bilder med eget hode), tekst (UTF-8 eller
  Windows-1252, med linjebryting) eller hex for binærdata.
- System under hver database:
  - Statistikk med `gstat`
  - Validering, reparasjon og sweep med `gfix`
  - Backup og restore med `gbak`
  - Brukere: ny, endre og slett

## Bygge

Krever Lazarus 4 og IBX-pakken (`ibnongui.lpk`), og Firebird-klientbiblioteket
for å kjøre. `gbak`, `gstat` og `gfix` hentes fra `/opt/firebird/bin` eller
fra `PATH`.

    lazbuild fbverktoy.lpi

## Tilkoblinger

Tilkoblingene lagres i `fbverktoy.ini` ved siden av programmet, med
rettigheter 600. Filen inneholder passord og er holdt utenfor git. Uten den
starter treet tomt: høyreklikk på Servere og velg «Ny database …».

## Ikoner

Ikonene er tegnet i koden (`LagIkoner` i `hoved.pas`). `lag_piksler.py`
laget pikselkoden fra BMP-ikonene til ibtool og trengs ikke for å bygge.

## Lisens

MIT. Se `LICENSE`.
