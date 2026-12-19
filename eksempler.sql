# Eksempler for Fbverktoy.
# navn :, deretter SQL mellom <<< og >>>.

navn : Siste generatorverdi
<<<
select gen_id("GENERATORNAVN", 0) from rdb$database
>>>

navn : Tabeller
<<<
select trim(rdb$relation_name) as tabell
from rdb$relations
where coalesce(rdb$system_flag, 0) = 0
  and rdb$view_blr is null
order by 1
>>>

navn : Views
<<<
select trim(rdb$relation_name) as visning
from rdb$relations
where coalesce(rdb$system_flag, 0) = 0
  and rdb$view_blr is not null
order by 1
>>>

navn : Felter i en tabell
<<<
select trim(rdb$field_name) as felt, rdb$field_position as posisjon
from rdb$relation_fields
where rdb$relation_name = 'TABELL'
order by rdb$field_position
>>>

navn : Indekser på en tabell
<<<
select trim(rdb$index_name) as indeks, rdb$unique_flag as unik
from rdb$indices
where rdb$relation_name = 'TABELL'
order by 1
>>>

navn : Triggere på en tabell
<<<
select trim(rdb$trigger_name) as triggernavn, rdb$trigger_type
from rdb$triggers
where rdb$relation_name = 'TABELL'
order by rdb$trigger_sequence, 1
>>>

navn : Brukere
<<<
select distinct trim(rdb$user) as bruker
from rdb$user_privileges
order by 1
>>>
