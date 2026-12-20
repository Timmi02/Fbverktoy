unit profil;

(* Profilering av PSQL med profileren i Firebird 5 (RDB$PROFILER).

   Hovedvinduet starter en profileringsøkt, kjører setningen og avslutter
   økten. Denne enheten leser målingene fra PLG$PROF_-tabellene og viser dem:
   prosedyrer, funksjoner, triggere og pakker sortert etter tid, kildekoden med
   antall og tid per linje, og spørringene inni med tilgangsvei og tid.

   Linjenumrene fra Firebird regnes fra starten av den opprinnelige create-
   setningen, mens kildeteksten som lagres, begynner etter AS. Forskyvningen
   finnes ved å se hvor målingene passer med kildeteksten: hver måling peker
   på begynnelsen av en PSQL-setning. *)

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Contnrs, Controls, Graphics, ExtCtrls, StdCtrls, ComCtrls, Forms,
  IBDatabase, IBSQL, SynEdit, SynEditMiscClasses;

type
  TProfLinje = record
    Linje, Kol: Integer;
    Antall, Tid: Int64;      { tid i nanosekunder }
  end;

  TProfSporring = class
  public
    Linje, Niva: Integer;    { Linje er i create-setningen; 0 for setningen selv }
    Tilgang: string;
    Apnet, Hentet, Tid: Int64;
  end;

  TProfRutine = class
  public
    Art: string;             { Prosedyre, Funksjon, Trigger, Pakke, Setning }
    Navn: string;
    Kilde: string;
    Linjer: array of TProfLinje;
    Sporringer: TObjectList;
    Forskyvning: Integer;    { linje i create-setningen = linje i Kilde + Forskyvning }
    Sum: Int64;
    constructor Create;
    destructor Destroy; override;
    procedure LeggLinje(L, K: Integer; Antall, Tid: Int64);
  end;

  TProfilVisning = class(TPanel)
  private
    FTopp: TLabel;
    FRutiner: TListView;
    FKode: TSynEdit;
    FSporringer: TListView;
    FListe: TObjectList;
    FValgt: TProfRutine;
    FVarme: array of Integer;   { 0 ingen, 1 merkbar, 2 dyr, per linje i FKode }
    procedure RutineValgt(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure SporringValgt(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure Farger(Sender: TObject; Line: Integer; var Special: Boolean; Markup: TSynSelectedColor);
    procedure VisRutine(R: TProfRutine);
    function Finn(const Nokkel: string): TProfRutine;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Leser målingene for økten Id. Sql er det som ble kjørt, Tid i ms. }
    procedure Les(DB: TIBDatabase; Tr: TIBTransaction; Id: Int64; const Sql: string;
      Tid: QWord; Rader: Integer; const Feil: string);
    procedure Tom;
    property Kode: TSynEdit read FKode;
    property Rutiner: TListView read FRutiner;
    property Sporringer: TListView read FSporringer;
    property Liste: TObjectList read FListe;
  end;

function FinnForskyvning(const Kilde: string; const Linjer: array of TProfLinje): Integer;
function Ms(Ns: Int64): string;

implementation

resourcestring
  sPRKildeFeil = 'Kildekoden kunne ikke leses: %s';
  sPRProfilAv = 'Profil av: %s';
  sPRKjortPa = 'Kjørt på %d ms';
  sPREnRad = ', 1 rad hentet';
  sPRRader = ', %d rader hentet';
  sPRForklaring = '. Tiden per linje er med det linjen kaller. Mørkest: de dyreste linjene.';
  sPRFeil = 'Feil: %s';
  { Hva slags rutine; Art i koden er norsk og brukes som nøkkel. }
  sPRArtPakke = 'Pakke';
  sPRArtProsedyre = 'Prosedyre';
  sPRArtFunksjon = 'Funksjon';
  sPRArtTrigger = 'Trigger';
  sPRArtSetning = 'Setning';

  { -- meldinger og dialoger -- }
  sPRKjorEnSetningMedProfilerCtrl = 'Kjør en setning med profiler (Ctrl+F9 i SQL-vinduet), så vises målingene her: hvor mange ganger hver linje i prosedyrer, funksjoner og triggere ble kjørt, og hvor lang tid den tok.';
  sPRHva = 'Hva';
  sPRNavn = 'Navn';
  sPRTidMs = 'Tid (ms)';
  sPRLinje = 'Linje';
  sPRSporringOgTilgangsvei = 'Spørring og tilgangsvei';
  sPRApnet = 'Åpnet';
  sPRHentet = 'Hentet';

function ArtVis(const Art: string): string;
begin
  if Art = 'Pakke' then
    Result := sPRArtPakke
  else if Art = 'Prosedyre' then
    Result := sPRArtProsedyre
  else if Art = 'Funksjon' then
    Result := sPRArtFunksjon
  else if Art = 'Trigger' then
    Result := sPRArtTrigger
  else if Art = 'Setning' then
    Result := sPRArtSetning
  else
    Result := Art;
end;

function Ms(Ns: Int64): string;
begin
  { Nanosekunder som millisekunder med tre desimaler. }
  Result := FormatFloat('0.000', Ns / 1000000);
end;

function Sitert(const S: string): string;
begin
  Result := '''' + StringReplace(S, '''', '''''', [rfReplaceAll]) + '''';
end;

function EnLinje(const S: string): string;
var
  P, Q: Integer;
begin
  { Tilgangsveien på én linje, uten «(line n, column m)», som regnes fra
    create-setningen; linjen står i egen kolonne. }
  Result := S;
  P := Pos(' (line ', Result);
  if P > 0 then
  begin
    Q := Pos(')', Copy(Result, P, MaxInt));
    if Q > 0 then
      Delete(Result, P, Q);
  end;
  Result := StringReplace(Result, #13, '', [rfReplaceAll]);
  Result := StringReplace(Result, #10, ' ', [rfReplaceAll]);
  while Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  Result := Trim(Result);
end;

function FinnForskyvning(const Kilde: string; const Linjer: array of TProfLinje): Integer;
var
  L: TStringList;
  K, I, Poeng, Best, Nr: Integer;
  S: string;
begin
  { En måling peker på begynnelsen av en setning: tegnet i kolonnen er ikke
    blankt, og tegnet foran er blankt eller starten av linjen. Den
    forskyvningen der flest målinger passer, vinner; ved likt den minste. }
  Result := 0;
  if Length(Linjer) = 0 then
    Exit;
  L := TStringList.Create;
  try
    L.Text := StringReplace(Kilde, #13, '', [rfReplaceAll]);
    Best := -1;
    for K := 0 to 80 do
    begin
      Poeng := 0;
      for I := 0 to High(Linjer) do
      begin
        Nr := Linjer[I].Linje - K;
        if (Nr < 1) or (Nr > L.Count) then
        begin
          Dec(Poeng, 2);
          Continue;
        end;
        S := L[Nr - 1];
        if Nr = 1 then
        begin
          { Første linje er kuttet foran, så kolonnen stemmer ikke. }
          if Trim(S) <> '' then
            Inc(Poeng);
        end
        else if (Linjer[I].Kol >= 1) and (Linjer[I].Kol <= Length(S)) and
                not (S[Linjer[I].Kol] in [' ', #9]) and
                ((Linjer[I].Kol = 1) or (S[Linjer[I].Kol - 1] in [' ', #9, '(', ';'])) then
          Inc(Poeng, 2);
      end;
      if Poeng > Best then
      begin
        Best := Poeng;
        Result := K;
      end;
    end;
  finally
    L.Free;
  end;
end;

{ ---------------------------------------------------------------- TProfRutine }

constructor TProfRutine.Create;
begin
  inherited Create;
  Sporringer := TObjectList.Create(True);
end;

destructor TProfRutine.Destroy;
begin
  Sporringer.Free;
  inherited Destroy;
end;

procedure TProfRutine.LeggLinje(L, K: Integer; Antall, Tid: Int64);
var
  I: Integer;
begin
  for I := 0 to High(Linjer) do
    if (Linjer[I].Linje = L) and (Linjer[I].Kol = K) then
    begin
      Inc(Linjer[I].Antall, Antall);
      Inc(Linjer[I].Tid, Tid);
      Inc(Sum, Tid);
      Exit;
    end;
  I := Length(Linjer);
  SetLength(Linjer, I + 1);
  Linjer[I].Linje := L;
  Linjer[I].Kol := K;
  Linjer[I].Antall := Antall;
  Linjer[I].Tid := Tid;
  Inc(Sum, Tid);
end;

{ ---------------------------------------------------------------- TProfilVisning }

constructor TProfilVisning.Create(AOwner: TComponent);
var
  Venstre, Hoyre: TPanel;
  Deler: TSplitter;

  procedure Kolonne(LV: TListView; const Tittel: string; Bredde: Integer; Hoyrejust: Boolean);
  begin
    with LV.Columns.Add do
    begin
      Caption := Tittel;
      Width := Bredde;
      if Hoyrejust then
        Alignment := taRightJustify;
    end;
  end;

begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  FListe := TObjectList.Create(True);

  FTopp := TLabel.Create(Self);
  FTopp.Parent := Self;
  FTopp.Align := alTop;
  FTopp.BorderSpacing.Around := 6;
  FTopp.WordWrap := True;
  FTopp.Caption := sPRKjorEnSetningMedProfilerCtrl;

  Venstre := TPanel.Create(Self);
  Venstre.Parent := Self;
  Venstre.Align := alLeft;
  Venstre.Width := 380;
  Venstre.BevelOuter := bvNone;
  FRutiner := TListView.Create(Self);
  FRutiner.Parent := Venstre;
  FRutiner.Align := alClient;
  FRutiner.ViewStyle := vsReport;
  FRutiner.ReadOnly := True;
  FRutiner.RowSelect := True;
  FRutiner.HideSelection := False;
  Kolonne(FRutiner, sPRHva, 80, False);
  Kolonne(FRutiner, sPRNavn, 180, False);
  Kolonne(FRutiner, sPRTidMs, 90, True);
  FRutiner.OnSelectItem := @RutineValgt;

  Deler := TSplitter.Create(Self);
  Deler.Parent := Self;
  Deler.Align := alLeft;
  Deler.Left := 400;
  Deler.Width := 6;

  Hoyre := TPanel.Create(Self);
  Hoyre.Parent := Self;
  Hoyre.Align := alClient;
  Hoyre.BevelOuter := bvNone;
  FSporringer := TListView.Create(Self);
  FSporringer.Parent := Hoyre;
  FSporringer.Align := alBottom;
  FSporringer.Height := 170;
  FSporringer.ViewStyle := vsReport;
  FSporringer.ReadOnly := True;
  FSporringer.RowSelect := True;
  FSporringer.HideSelection := False;
  Kolonne(FSporringer, sPRLinje, 55, True);
  Kolonne(FSporringer, sPRSporringOgTilgangsvei, 420, False);
  Kolonne(FSporringer, sPRApnet, 70, True);
  Kolonne(FSporringer, sPRHentet, 80, True);
  Kolonne(FSporringer, sPRTidMs, 90, True);
  FSporringer.OnSelectItem := @SporringValgt;
  Deler := TSplitter.Create(Self);
  Deler.Parent := Hoyre;
  Deler.Align := alBottom;
  Deler.Height := 6;
  FKode := TSynEdit.Create(Self);
  FKode.Parent := Hoyre;
  FKode.Align := alClient;
  FKode.ReadOnly := True;
  FKode.OnSpecialLineMarkup := @Farger;
end;

destructor TProfilVisning.Destroy;
begin
  FListe.Free;
  inherited Destroy;
end;

procedure TProfilVisning.Tom;
begin
  FValgt := nil;
  FRutiner.Items.Clear;
  FSporringer.Items.Clear;
  FKode.Clear;
  SetLength(FVarme, 0);
  FListe.Clear;
end;

function TProfilVisning.Finn(const Nokkel: string): TProfRutine;
var
  I: Integer;
begin
  for I := 0 to FListe.Count - 1 do
    if TProfRutine(FListe[I]).Art + ':' + TProfRutine(FListe[I]).Navn = Nokkel then
      Exit(TProfRutine(FListe[I]));
  Result := nil;
end;

function SammenlignTid(A, B: Pointer): Integer;
begin
  Result := CompareValue(TProfRutine(B).Sum, TProfRutine(A).Sum);
end;

{ Summer av bigint er int128 fra Firebird 4, derfor cast til bigint. }
procedure TProfilVisning.Les(DB: TIBDatabase; Tr: TIBTransaction; Id: Int64; const Sql: string;
  Tid: QWord; Rader: Integer; const Feil: string);
var
  Q: TIBSQL;
  Hvem: TStringList;   { statement_id → rutine }
  R: TProfRutine;
  Art, Pakke, Navn, Tekst, Kilde: string;
  I, J: Integer;
  P: TProfSporring;
  Ting: TListItem;

  function Sp(const S: string): TIBSQL;
  begin
    Result := TIBSQL.Create(nil);
    try
      Result.Database := DB;
      Result.Transaction := Tr;
      Result.ParamCheck := False;
      Result.SQL.Text := S;
      Result.ExecQuery;
    except
      Result.Free;
      raise;
    end;
  end;

  function Hent(const S: string): string;
  var
    K: TIBSQL;
  begin
    Result := '';
    K := Sp(S);
    try
      if not K.EOF then
        Result := K.Fields[0].AsString;
    finally
      K.Free;
    end;
  end;

  function RutineFor(const StmtId: string): TProfRutine;
  var
    N: Integer;
  begin
    N := Hvem.IndexOf(StmtId);
    if N < 0 then
      Result := nil
    else
      Result := TProfRutine(Hvem.Objects[N]);
  end;

begin
  Tom;
  Hvem := TStringList.Create;
  Hvem.Sorted := True;
  try
    { Setningene i økten. Profilerens egne kall tas ikke med. }
    Q := Sp('select statement_id, trim(statement_type) art, trim(package_name) pakke, ' +
      'trim(routine_name) navn, sql_text from plg$prof_statements where profile_id = ' + IntToStr(Id) +
      ' order by statement_id');
    try
      while not Q.EOF do
      begin
        Art := Q.FieldByName('ART').AsString;
        Pakke := Q.FieldByName('PAKKE').AsString;
        Navn := Q.FieldByName('NAVN').AsString;
        Tekst := Q.FieldByName('SQL_TEXT').AsString;
        if (Pakke = 'RDB$PROFILER') or (Pos('RDB$PROFILER.', UpperCase(Tekst)) > 0) then
        begin
          Q.Next;
          Continue;
        end;
        if Pakke <> '' then
        begin
          Art := 'Pakke';
          Navn := Pakke;
        end
        else if Art = 'PROCEDURE' then
          Art := 'Prosedyre'
        else if Art = 'FUNCTION' then
          Art := 'Funksjon'
        else if Art = 'TRIGGER' then
          Art := 'Trigger'
        else
        begin
          Art := 'Setning';
          Navn := Trim(StringReplace(StringReplace(Tekst, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
          if Length(Navn) > 60 then
            Navn := Copy(Navn, 1, 57) + '…';
          Navn := Navn + ' #' + Q.FieldByName('STATEMENT_ID').AsString;
        end;
        R := Finn(Art + ':' + Navn);
        if R = nil then
        begin
          R := TProfRutine.Create;
          R.Art := Art;
          R.Navn := Navn;
          if Art = 'Setning' then
            R.Kilde := Tekst;
          FListe.Add(R);
        end;
        Hvem.AddObject(Q.FieldByName('STATEMENT_ID').AsString, R);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    { Linjene. Samme linje og kolonne fra flere kall legges sammen. }
    Q := Sp('select statement_id, line_num, column_num, cast(sum(counter) as bigint) antall, ' +
      'cast(sum(total_elapsed_time) as bigint) tid from plg$prof_psql_stats where profile_id = ' + IntToStr(Id) +
      ' group by 1, 2, 3');
    try
      while not Q.EOF do
      begin
        R := RutineFor(Q.FieldByName('STATEMENT_ID').AsString);
        if R <> nil then
          R.LeggLinje(Q.FieldByName('LINE_NUM').AsInteger, Q.FieldByName('COLUMN_NUM').AsInteger,
            Q.FieldByName('ANTALL').AsInt64, Q.FieldByName('TID').AsInt64);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    { Spørringene: tilgangsvei, åpninger, hentinger og tid. }
    Q := Sp('select statement_id, cursor_line_num, level, access_path, ' +
      'cast(sum(open_counter) as bigint) apnet, cast(sum(fetch_counter) as bigint) hentet, ' +
      'cast(sum(coalesce(open_total_elapsed_time, 0) + coalesce(fetch_total_elapsed_time, 0)) as bigint) tid, ' +
      'cursor_id, record_source_id ' +
      'from plg$prof_record_source_stats_view where profile_id = ' + IntToStr(Id) +
      ' group by statement_id, cursor_id, record_source_id, cursor_line_num, level, access_path ' +
      'order by statement_id, cursor_id, record_source_id');
    try
      while not Q.EOF do
      begin
        R := RutineFor(Q.FieldByName('STATEMENT_ID').AsString);
        if R <> nil then
        begin
          P := TProfSporring.Create;
          P.Linje := Q.FieldByName('CURSOR_LINE_NUM').AsInteger;
          P.Niva := Q.FieldByName('LEVEL').AsInteger;
          P.Tilgang := EnLinje(Q.FieldByName('ACCESS_PATH').AsString);
          P.Apnet := Q.FieldByName('APNET').AsInt64;
          P.Hentet := Q.FieldByName('HENTET').AsInt64;
          P.Tid := Q.FieldByName('TID').AsInt64;
          R.Sporringer.Add(P);
          { En setning uten PSQL har bare tiden fra spørringen. }
          if (R.Art = 'Setning') and (Length(R.Linjer) = 0) and (P.Niva = 0) then
            Inc(R.Sum, P.Tid);
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Hvem.Free;
  end;
  { Kildekoden fra databasen, og forskyvningen for linjenumrene. }
  for I := 0 to FListe.Count - 1 do
  begin
    R := TProfRutine(FListe[I]);
    Kilde := '';
    try
      if R.Art = 'Prosedyre' then
        Kilde := Hent('select rdb$procedure_source from rdb$procedures where rdb$procedure_name = ' +
          Sitert(R.Navn) + ' and rdb$package_name is null')
      else if R.Art = 'Funksjon' then
        Kilde := Hent('select rdb$function_source from rdb$functions where rdb$function_name = ' +
          Sitert(R.Navn) + ' and rdb$package_name is null')
      else if R.Art = 'Trigger' then
        Kilde := Hent('select rdb$trigger_source from rdb$triggers where rdb$trigger_name = ' + Sitert(R.Navn))
      else if R.Art = 'Pakke' then
        Kilde := Hent('select rdb$package_body_source from rdb$packages where rdb$package_name = ' +
          Sitert(R.Navn))
      else
        Kilde := R.Kilde;
    except
      on E: Exception do
        Kilde := '/* ' + Format(sPRKildeFeil, [E.Message]) + ' */';
    end;
    R.Kilde := StringReplace(Kilde, #13, '', [rfReplaceAll]);
    if R.Art = 'Setning' then
      R.Forskyvning := 0
    else
      R.Forskyvning := FinnForskyvning(R.Kilde, R.Linjer);
  end;
  FListe.Sort(@SammenlignTid);
  FRutiner.Items.BeginUpdate;
  try
    for I := 0 to FListe.Count - 1 do
    begin
      R := TProfRutine(FListe[I]);
      Ting := FRutiner.Items.Add;
      Ting.Caption := ArtVis(R.Art);
      Ting.SubItems.Add(R.Navn);
      Ting.SubItems.Add(Ms(R.Sum));
      Ting.Data := R;
    end;
  finally
    FRutiner.Items.EndUpdate;
  end;
  Tekst := Trim(StringReplace(StringReplace(Sql, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
  if Length(Tekst) > 90 then
    Tekst := Copy(Tekst, 1, 87) + '…';
  Tekst := Format(sPRProfilAv, [Tekst]) + LineEnding + Format(sPRKjortPa, [Tid]);
  if Rader = 1 then
    Tekst := Tekst + sPREnRad
  else if Rader > 1 then
    Tekst := Tekst + Format(sPRRader, [Rader]);
  Tekst := Tekst + sPRForklaring;
  if Feil <> '' then
    Tekst := Tekst + LineEnding + Format(sPRFeil, [Feil]);
  FTopp.Caption := Tekst;
  J := 0;
  if FRutiner.Items.Count > 0 then
  begin
    { Velg den første med linjer, ellers den første. }
    for I := 0 to FRutiner.Items.Count - 1 do
      if Length(TProfRutine(FRutiner.Items[I].Data).Linjer) > 0 then
      begin
        J := I;
        Break;
      end;
    FRutiner.Items[J].Selected := True;
    VisRutine(TProfRutine(FRutiner.Items[J].Data));
  end;
end;

procedure TProfilVisning.VisRutine(R: TProfRutine);
var
  L, Ut: TStringList;
  I, J, Nr: Integer;
  Antall, Tid, Maks: Int64;
  Tider: array of Int64;
  P: TProfSporring;
  Ting: TListItem;
begin
  FValgt := R;
  FKode.Clear;
  FSporringer.Items.Clear;
  SetLength(FVarme, 0);
  if R = nil then
    Exit;
  L := TStringList.Create;
  Ut := TStringList.Create;
  try
    L.Text := R.Kilde;
    SetLength(FVarme, L.Count + 1);
    SetLength(Tider, L.Count + 1);
    Maks := 0;
    for I := 0 to L.Count - 1 do
    begin
      Nr := I + 1 + R.Forskyvning;
      Antall := -1;
      Tid := 0;
      for J := 0 to High(R.Linjer) do
        if R.Linjer[J].Linje = Nr then
        begin
          Antall := Max(Antall, R.Linjer[J].Antall);
          Inc(Tid, R.Linjer[J].Tid);
        end;
      Tider[I] := Tid;
      Maks := Max(Maks, Tid);
      if Antall >= 0 then
        Ut.Add(Format('%9d %10s │ ', [Antall, Ms(Tid)]) + L[I])
      else
        Ut.Add(StringOfChar(' ', 21) + '│ ' + L[I]);
    end;
    for I := 0 to L.Count - 1 do
      if (Maks > 0) and (Tider[I] >= Maks div 2) then
        FVarme[I] := 2
      else if (Maks > 0) and (Tider[I] >= Maks div 10) and (Tider[I] > 0) then
        FVarme[I] := 1
      else
        FVarme[I] := 0;
    FKode.Lines.Assign(Ut);
  finally
    L.Free;
    Ut.Free;
  end;
  for I := 0 to R.Sporringer.Count - 1 do
  begin
    P := TProfSporring(R.Sporringer[I]);
    Ting := FSporringer.Items.Add;
    if (P.Linje > 0) and (P.Linje - R.Forskyvning >= 1) then
      Ting.Caption := IntToStr(P.Linje - R.Forskyvning)
    else
      Ting.Caption := '';
    Ting.SubItems.Add(StringOfChar(' ', P.Niva * 3) + P.Tilgang);
    Ting.SubItems.Add(IntToStr(P.Apnet));
    Ting.SubItems.Add(IntToStr(P.Hentet));
    Ting.SubItems.Add(Ms(P.Tid));
    Ting.Data := P;
  end;
end;

procedure TProfilVisning.RutineValgt(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and (Item <> nil) and (TProfRutine(Item.Data) <> FValgt) then
    VisRutine(TProfRutine(Item.Data));
end;

procedure TProfilVisning.SporringValgt(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  N: Integer;
begin
  { Hopp til linjen i koden der spørringen står. }
  if not Selected or (Item = nil) or (Item.Caption = '') then
    Exit;
  N := StrToIntDef(Item.Caption, 0);
  if (N >= 1) and (N <= FKode.Lines.Count) then
  begin
    FKode.CaretXY := Point(23, N);
    FKode.TopLine := Max(1, N - 3);
  end;
end;

procedure TProfilVisning.Farger(Sender: TObject; Line: Integer; var Special: Boolean;
  Markup: TSynSelectedColor);
begin
  if (Line >= 1) and (Line <= Length(FVarme)) and (FVarme[Line - 1] > 0) then
  begin
    Special := True;
    Markup.Foreground := clNone;
    if FVarme[Line - 1] = 2 then
      Markup.Background := $B8C8FF
    else
      Markup.Background := $DCE8FF;
  end;
end;

end.
