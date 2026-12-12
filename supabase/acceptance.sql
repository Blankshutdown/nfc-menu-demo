\set ON_ERROR_STOP on
-- Local Postgres test only: simulate Supabase auth.uid(), not a real Supabase project.
create role anon nologin;
create role authenticated nologin;
create schema auth;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
grant usage on schema auth to anon,authenticated;
\ir schema.sql

insert into auth.users values ('10000000-0000-4000-8000-000000000001'),('10000000-0000-4000-8000-000000000002'),('10000000-0000-4000-8000-000000000003'),('10000000-0000-4000-8000-000000000004');
insert into public.safra_staff values ('10000000-0000-4000-8000-000000000001','owner'),('10000000-0000-4000-8000-000000000002','kitchen'),('10000000-0000-4000-8000-000000000003','cashier');
update public.safra_tables set token='20000000-0000-4000-8000-000000000005' where table_no=5;

set role anon;
do $$
declare o jsonb; denied boolean:=false;
begin
 if jsonb_array_length(public.safra_public_menu())<>11 then raise exception 'public menu seed'; end if;
 begin perform public.safra_owner_menu(); exception when insufficient_privilege then denied:=true; end;
 if not denied then raise exception 'anonymous owner access'; end if;
 denied:=false;
 begin perform public.safra_submit_order_v6('30000000-0000-4000-8000-000000000001',5,'20000000-0000-4000-8000-000000000005','[{"id":"photo-1568901346375-23c9450c58cd","qty":2},{"id":"photo-1534778101976-62847782c213","qty":1}]',1); exception when raise_exception then denied:=true; end;
 if not denied or public.safra_order_status('30000000-0000-4000-8000-000000000001') is not null then raise exception 'price mismatch not rolled back'; end if;
 o:=public.safra_submit_order_v6('30000000-0000-4000-8000-000000000001',5,'20000000-0000-4000-8000-000000000005','[{"id":"photo-1568901346375-23c9450c58cd","qty":2,"price":1},{"id":"photo-1534778101976-62847782c213","qty":1}]',7770);
 if (o->>'total')::int<>7770 then raise exception 'server price'; end if;
 o:=public.safra_submit_order_v6('30000000-0000-4000-8000-000000000001',5,'20000000-0000-4000-8000-000000000005','[{"id":"photo-1568901346375-23c9450c58cd","qty":2},{"id":"photo-1534778101976-62847782c213","qty":1}]',7770);
 if o->>'status'<>'new' then raise exception 'idempotency'; end if;
end;$$;
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',false);
do $$
declare denied boolean:=false;
begin
 if public.safra_my_role()<>'kitchen' then raise exception 'role'; end if;
 perform public.safra_staff_update('30000000-0000-4000-8000-000000000001','cooking',false,null);
 begin perform public.safra_staff_update('30000000-0000-4000-8000-000000000001',null,true,'test-payment'); exception when raise_exception then denied:=true; end;
 if not denied then raise exception 'kitchen can pay'; end if;
 denied:=false;
 begin perform public.safra_owner_menu(); exception when raise_exception then denied:=true; end;
 if not denied then raise exception 'kitchen can edit'; end if;
end;$$;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',false);
do $$
declare denied boolean:=false;
begin
 begin perform public.safra_staff_update('30000000-0000-4000-8000-000000000001','ready',false,null); exception when raise_exception then denied:=true; end;
 if not denied then raise exception 'cashier can cook'; end if;
 perform public.safra_staff_update('30000000-0000-4000-8000-000000000001',null,true,'test-payment');
 if public.safra_order_status('30000000-0000-4000-8000-000000000001')->>'payment_status'<>'paid' then raise exception 'cashier payment'; end if;
end;$$;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',false);
do $$
declare denied boolean:=false;
begin
 begin perform public.safra_staff_orders(); exception when raise_exception then denied:=true; end;
 if not denied then raise exception 'unassigned account access'; end if;
end;$$;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',false);
do $$
declare t jsonb;
begin
 perform public.safra_owner_save_menu('{"id":"test-dish","ru":"Тест","kk":"Сынақ","price":1000,"category":2,"active":true}');
 if jsonb_array_length(public.safra_public_menu())<>12 then raise exception 'new item absent'; end if;
 perform public.safra_owner_save_menu('{"id":"test-dish","ru":"Тест","kk":"Сынақ","price":2000,"category":2,"active":false}');
 if jsonb_array_length(public.safra_public_menu())<>11 then raise exception 'hidden item visible'; end if;
 t:=public.safra_owner_save_table(5,true,true);
 if t->>'token'='20000000-0000-4000-8000-000000000005' then raise exception 'token not rotated'; end if;
 perform public.safra_owner_save_table(5,false,false);
end;$$;
reset role;
do $$begin if (select count(*) from public.safra_orders)<>1 then raise exception 'duplicate order'; end if; end;$$;
select 'SAFRA database acceptance checks passed' as result;
