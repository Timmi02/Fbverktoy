unit sprak;

(* Språkvalg: norsk eller engelsk.

   Tekstene i programmet er resourcestring på norsk. For engelsk leses
   languages/fbverktoy.en.po ved oppstart, og Translations bytter ut
   tekstene. Valget ligger i innstillinger.ini ved siden av programmet
   (sprak = auto, nb eller en) og gjelder fra neste oppstart, siden vinduene
   lages med tekstene når programmet starter. Uten valg er det norsk, som
   tekstene i koden; auto følger språket maskinen er satt opp med.

   .po-filene oppdateres av Lazarus-IDE-en når i18n er slått på i
   prosjektet, eller med lag_po.py etter lazbuild. *)

{$mode objfpc}{$H+}

interface

type
  TSprakValg = (svAuto, svNorsk, svEngelsk);

{ Valget i innstillingene. }
function SprakValg: TSprakValg;
procedure SettSprakValg(V: TSprakValg);
{ Språket som brukes nå: 'nb' eller 'en'. }
function AktivtSprak: string;
{ Språket maskinen er satt opp med: 'nb' eller 'en'. }
function SystemSprak: string;
{ Engelsk når språket er engelsk, ellers norsk. For tekster som må finnes på
  begge språk samtidig, som meldingen om at språket er byttet. }
function NoEn(const Norsk, Engelsk: string): string;

implementation

uses
  Classes, SysUtils, IniFiles, Translations;

var
  Aktiv: string = 'nb';

function InnstillingFil: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'innstillinger.ini';
end;

function SprakValg: TSprakValg;
var
  Ini: TIniFile;
  S: string;
begin
  Result := svNorsk;
  if not FileExists(InnstillingFil) then
    Exit;
  Ini := TIniFile.Create(InnstillingFil);
  try
    S := LowerCase(Trim(Ini.ReadString('Fbverktoy', 'sprak', 'nb')));
  finally
    Ini.Free;
  end;
  if S = 'auto' then
    Result := svAuto
  else if S = 'en' then
    Result := svEngelsk;
end;

procedure SettSprakValg(V: TSprakValg);
const
  Kode: array[TSprakValg] of string = ('auto', 'nb', 'en');
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(InnstillingFil);
  try
    Ini.WriteString('Fbverktoy', 'sprak', Kode[V]);
  finally
    Ini.Free;
  end;
end;

function SystemSprak: string;
var
  Kort: string;
begin
  Kort := LowerCase(GetLanguageID.LanguageCode);
  if (Kort = 'nb') or (Kort = 'nn') or (Kort = 'no') then
    Result := 'nb'
  else
    Result := 'en';
end;

function AktivtSprak: string;
begin
  Result := Aktiv;
end;

function NoEn(const Norsk, Engelsk: string): string;
begin
  if Aktiv = 'en' then
    Result := Engelsk
  else
    Result := Norsk;
end;

procedure BrukSprak;
var
  Po: string;
begin
  case SprakValg of
    svNorsk: Aktiv := 'nb';
    svEngelsk: Aktiv := 'en';
  else
    Aktiv := SystemSprak;
  end;
  if Aktiv = 'nb' then
    Exit;
  Po := ExtractFilePath(ParamStr(0)) + 'languages' + PathDelim + 'fbverktoy.' + Aktiv + '.po';
  if FileExists(Po) then
    TranslateResourceStrings(Po)
  else
    Aktiv := 'nb';   { uten oversettelse blir tekstene norske }
end;

initialization
  BrukSprak;

end.
