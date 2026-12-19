unit fbsqlsyn;

(* SQL-fargelegging for Firebird, bygd på Lazarus sin TSynSQLSyn med
  InterBase 6-ordlistene (som skiller nøkkelord, funksjoner og typer).

  To tillegg:
  - q-strenger (q'{…}', q'[…]', q'(…)', q'<…>', q'#…#' osv.) fargelegges som
    én streng, også når de inneholder ' eller går over flere linjer.
  - Firebird-ord som mangler i InterBase 6-listene (recreate, returning,
    iif, coalesce, boolean, bigint …) får riktig farge.

  q-strengene løses ved at grunnklassen får en kopi av linjen der q-strengen
  er byttet ut med en vanlig streng av samme lengde ('xxxx'). Teksten som
  tegnes, hentes fortsatt fra den ekte linjen. *)

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, SynHighlighterSQL, SynEditHighlighter;

type
  TFbSqlSyn = class(TSynSQLSyn)
  private
    FEkte: string;       { linjen slik den står }
    FMasket: string;     { linjen grunnklassen ser }
    FGrunnInn: PtrUInt;  { grunnklassens tilstand ved linjestart }
    FQInn: Char;         { avslutningstegnet til en q-streng som fortsetter fra forrige linje }
    FQUt: Char;          { … og ved slutten av denne linjen }
    FTilstandSatt: Boolean;  { SetRange/ResetRange kalt siden forrige SetLine }
    procedure Masker;
  public
    procedure SetRange(Value: Pointer); override;
    procedure ResetRange; override;
    function GetRange: Pointer; override;
    procedure SetLine(const NewValue: string; LineNumber: Integer); override;
    function GetToken: string; override;
    procedure GetTokenEx(out TokenStart: PChar; out TokenLength: Integer); override;
    function GetTokenAttribute: TSynHighlighterAttributes; override;
  end;

implementation

const
  { Ord som mangler i InterBase 6-listene. Ikke-reserverte ord som ofte brukes
    som tabell- eller feltnavn (NAME, DATA, SOURCE, NUMBER …) er utelatt. }
  EkstraNokkelord =
    'ACTION,ALWAYS,AUTONOMOUS,BLOCK,BODY,BOTH,BREAK,CALLER,CASCADE,CASE,COMMENT,' +
    'COMMITTED,CONSISTENCY,CONTINUE,CROSS,CURRENT_CONNECTION,CURRENT_ROLE,' +
    'CURRENT_TRANSACTION,CURRENT_USER,DEFINER,DELETING,DETERMINISTIC,EXCLUDE,FALSE,' +
    'FIRST,FOLLOWING,GENERATED,GRANTED,IDENTITY,IGNORE,INCREMENT,INSENSITIVE,' +
    'INSERTING,INVOKER,LATERAL,LEADING,LEAVE,LOCALTIME,LOCALTIMESTAMP,LOCK,MATCHED,' +
    'MATCHING,NEXT,NULLS,OFFSET,OTHERS,OVER,OVERRIDING,PACKAGE,PARTITION,PLACING,' +
    'PRECEDING,PRESERVE,PRIVILEGE,RDB$DB_KEY,RDB$RECORD_VERSION,RECREATE,RECURSIVE,' +
    'RESTART,RESTRICT,RETURNING,ROLE,ROW,ROWS,ROW_COUNT,SAVEPOINT,SCROLL,SENSITIVE,' +
    'SEQUENCE,SIMILAR,SKIP,SQLSTATE,TEMPORARY,TIES,TRAILING,TRUE,UNBOUNDED,UNKNOWN,' +
    'UPDATING,USAGE,WINDOW,WITHOUT,ZONE';
  EkstraFunksjoner =
    'ABS,ACOS,ACOSH,ASCII_CHAR,ASCII_VAL,ASIN,ASINH,ATAN,ATAN2,ATANH,BASE64_DECODE,' +
    'BASE64_ENCODE,BIN_AND,BIN_NOT,BIN_OR,BIN_SHL,BIN_SHR,BIN_XOR,BIT_LENGTH,' +
    'BLOB_APPEND,CEIL,CEILING,CHAR_LENGTH,CHARACTER_LENGTH,CHAR_TO_UUID,COALESCE,' +
    'COMPARE_DECFLOAT,CORR,COS,COSH,COT,COVAR_POP,COVAR_SAMP,CRYPT_HASH,CUME_DIST,' +
    'DATEADD,DATEDIFF,DECODE,DECRYPT,DENSE_RANK,ENCRYPT,EXP,FIRST_DAY,FIRST_VALUE,' +
    'FLOOR,GEN_UUID,HASH,HEX_DECODE,HEX_ENCODE,IIF,LAG,LAST_DAY,LAST_VALUE,LEAD,LIST,' +
    'LN,LOG,LOG10,LOWER,LPAD,MAKE_DBKEY,MOD,NORMALIZE_DECFLOAT,NTH_VALUE,NTILE,' +
    'NULLIF,OVERLAY,PERCENT_RANK,PI,POWER,QUANTIZE,RAND,RANK,RDB$ERROR,' +
    'RDB$GET_CONTEXT,RDB$GET_TRANSACTION_CN,RDB$ROLE_IN_USE,RDB$SET_CONTEXT,' +
    'RDB$SYSTEM_PRIVILEGE,REGR_AVGX,REGR_AVGY,REGR_COUNT,REGR_INTERCEPT,REGR_R2,' +
    'REGR_SLOPE,REGR_SXX,REGR_SXY,REGR_SYY,REPLACE,REVERSE,ROUND,ROW_NUMBER,RPAD,' +
    'RSA_DECRYPT,RSA_ENCRYPT,RSA_PRIVATE,RSA_PUBLIC,RSA_SIGN_HASH,RSA_VERIFY_HASH,' +
    'SIGN,SIN,SINH,SQRT,STDDEV_POP,STDDEV_SAMP,SUBSTRING,TAN,TANH,TOTALORDER,TRIM,' +
    'TRUNC,UNICODE_CHAR,UNICODE_VAL,UUID_TO_CHAR,VAR_POP,VAR_SAMP';
  EkstraTyper = 'BIGINT,BINARY,BOOLEAN,DECFLOAT,INT128,VARBINARY';

var
  Nokkelord, Funksjoner, Typer: TStringList;

function LagListe(const Ord: string): TStringList;
begin
  Result := TStringList.Create;
  Result.CommaText := Ord;
  Result.Sorted := True;
  Result.CaseSensitive := False;
end;

function Lukker(Apner: Char): Char;
begin
  case Apner of
    '(': Result := ')';
    '[': Result := ']';
    '{': Result := '}';
    '<': Result := '>';
  else
    Result := Apner;
  end;
end;

{ Går gjennom linjen og bytter hver q-streng ut med en vanlig streng av samme
  lengde. Holder rede på kommentarer og vanlige strenger, så q' inni dem ikke
  tas med. }
procedure TFbSqlSyn.Masker;
type
  TTilstand = (tsVanlig, tsKommentar, tsStreng, tsQ);
var
  I, N: Integer;
  T: TTilstand;
  Slutt: Char;
begin
  FMasket := FEkte;
  UniqueString(FMasket);
  N := Length(FEkte);
  FQUt := #0;
  Slutt := #0;
  if FQInn <> #0 then
  begin
    T := tsQ;
    Slutt := FQInn;
  end
  else if FGrunnInn = 1 then  { rsComment }
    T := tsKommentar
  else if FGrunnInn = 2 then  { rsString }
    T := tsStreng
  else
    T := tsVanlig;
  I := 1;
  while I <= N do
  begin
    case T of
      tsKommentar:
        if (FEkte[I] = '*') and (I < N) and (FEkte[I + 1] = '/') then
        begin
          T := tsVanlig;
          Inc(I);
        end;
      tsStreng:
        if FEkte[I] = '''' then
          T := tsVanlig;
      tsQ:
        if (FEkte[I] = Slutt) and (I < N) and (FEkte[I + 1] = '''') then
        begin
          FMasket[I] := 'x';
          Inc(I);  { avsluttende ' står igjen }
          T := tsVanlig;
        end
        else
          FMasket[I] := 'x';
      tsVanlig:
        case FEkte[I] of
          '''':
            T := tsStreng;
          '"':
            begin
              Inc(I);
              while (I <= N) and (FEkte[I] <> '"') do
                Inc(I);
            end;
          '-':
            if (I < N) and (FEkte[I + 1] = '-') then
              Break;
          '/':
            if (I < N) and (FEkte[I + 1] = '*') then
            begin
              T := tsKommentar;
              Inc(I);
            end;
          'q', 'Q':
            if (I + 2 <= N) and (FEkte[I + 1] = '''') and
               ((I = 1) or not (FEkte[I - 1] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$'])) and
               not (FEkte[I + 2] in [' ', #9]) then
            begin
              (* q'{ blir 'xx *)
              Slutt := Lukker(FEkte[I + 2]);
              FMasket[I] := '''';
              FMasket[I + 1] := 'x';
              FMasket[I + 2] := 'x';
              Inc(I, 2);
              T := tsQ;
            end;
        end;
    end;
    Inc(I);
  end;
  if T = tsQ then
    FQUt := Slutt;
end;

procedure TFbSqlSyn.SetRange(Value: Pointer);
begin
  FQInn := Chr((PtrUInt(Value) shr 8) and $FF);
  FGrunnInn := PtrUInt(Value) and $FF;
  FTilstandSatt := True;
  inherited SetRange(Pointer(FGrunnInn));
end;

procedure TFbSqlSyn.ResetRange;
begin
  FQInn := #0;
  FGrunnInn := 0;
  FTilstandSatt := True;
  inherited ResetRange;
end;

function TFbSqlSyn.GetRange: Pointer;
begin
  Result := Pointer(PtrUInt(inherited GetRange) or (PtrUInt(Ord(FQUt)) shl 8));
end;

procedure TFbSqlSyn.SetLine(const NewValue: string; LineNumber: Integer);
begin
  { SynEdit går ofte rett videre til neste linje uten SetRange
    (ContinueNextLine). Da fortsetter vi fra slutten av forrige linje. }
  if not FTilstandSatt then
  begin
    FQInn := FQUt;
    FGrunnInn := PtrUInt(inherited GetRange) and $FF;
  end;
  FTilstandSatt := False;
  FEkte := NewValue;
  Masker;
  inherited SetLine(FMasket, LineNumber);
end;

function TFbSqlSyn.GetToken: string;
begin
  Result := Copy(FEkte, GetTokenPos + 1, Length(inherited GetToken));
end;

procedure TFbSqlSyn.GetTokenEx(out TokenStart: PChar; out TokenLength: Integer);
begin
  inherited GetTokenEx(TokenStart, TokenLength);
  TokenStart := PChar(FEkte) + (TokenStart - PChar(FMasket));
end;

function TFbSqlSyn.GetTokenAttribute: TSynHighlighterAttributes;
var
  Ord: string;
begin
  Result := inherited GetTokenAttribute;
  if Result <> IdentifierAttri then
    Exit;
  Ord := GetToken;
  if Nokkelord.IndexOf(Ord) >= 0 then
    Result := KeyAttri
  else if Funksjoner.IndexOf(Ord) >= 0 then
    Result := FunctionAttri
  else if Typer.IndexOf(Ord) >= 0 then
    Result := DataTypeAttri;
end;

initialization
  Nokkelord := LagListe(EkstraNokkelord);
  Funksjoner := LagListe(EkstraFunksjoner);
  Typer := LagListe(EkstraTyper);

finalization
  Nokkelord.Free;
  Funksjoner.Free;
  Typer.Free;

end.
