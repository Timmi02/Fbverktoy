unit fbtyper;

(* Datatyper i Firebird: lest fra rdb$fields og skrevet som SQL-tekst.
   Brukes av hovedvinduet og av sammenligningen av databaser. *)

{$mode objfpc}{$H+}

interface

uses
  SysUtils, IBSQL;

type
  { Datatypen til et felt eller domene, lest fra rdb$fields. }
  TTypeInfo = record
    Typ, Undertype, Skala, Lengde, Presisjon: Integer;
    Tegnsett, Sortering, Standard, Sjekk, Beregnet: string;
    IkkeNull: Boolean;
  end;

function TypeTekst(const T: TTypeInfo): string;
function HarTegnsett(const T: TTypeInfo): Boolean;
function LesType(Q: TIBSQL): TTypeInfo;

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

implementation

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

end.
