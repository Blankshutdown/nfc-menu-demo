-- SAFRA pilot, one venue. Run in a NEW Supabase project. Not yet deployed or DB-tested.
-- All business tables private to clients; only explicitly granted RPCs are exposed.
begin;
create table public.safra_menu(id text primary key, ru text not null, kk text not null, price integer not null check(price between 1 and 1000000), active boolean not null default true);
insert into public.safra_menu(id,ru,kk,price) values
('photo-1528207776546-365bb710ee93','Панкейки с ягодами','Жидекті панкейк',2190),
('photo-1525351484163-7529414344d8','Тост с авокадо','Авокадо қосылған тост',2490),
('photo-1568901346375-23c9450c58cd','Бургер SAFRA','SAFRA бургері',3290),
('photo-1574071318508-1cdbab80d002','Пицца Маргарита','Маргарита пиццасы',3890),
('photo-1473093295043-cdd812d0e601','Паста с томатами','Қызанақ қосылған паста',2990),
('photo-1512621776951-a57141f2eefd','Зелёный салат','Жасыл салат',2090),
('photo-1540420773420-3366772f4999','Салат с авокадо','Авокадо салаты',2590),
('photo-1533134242443-d4fd215305ad','Чизкейк','Чизкейк',1790),
('photo-1578985545062-69928b1d9587','Шоколадный десерт','Шоколадты десерт',1890),
('photo-1534778101976-62847782c213','Капучино','Капучино',1190),
('photo-1513558161293-cdaf765edfdc','Домашний лимонад','Үй лимонады',1390);
create table public.safra_tables(table_no integer primary key check(table_no between 1 and 100), token uuid unique not null default gen_random_uuid(), active boolean not null default true);
insert into public.safra_tables(table_no) select generate_series(1,10);
create table public.safra_staff(user_id uuid primary key references auth.users(id) on delete cascade);
create table public.safra_orders(id uuid primary key, table_no integer not null references public.safra_tables(table_no), items jsonb not null, total integer not null check(total>0), status text not null default 'new' check(status in ('new','cooking','ready','served','cancelled')), payment_status text not null default 'unpaid' check(payment_status in ('unpaid','paid')), payment_reference text unique, paid_by uuid references auth.users(id), paid_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create index safra_orders_table_created on public.safra_orders(table_no,created_at desc);
alter table public.safra_menu enable row level security;
alter table public.safra_tables enable row level security;
alter table public.safra_staff enable row level security;
alter table public.safra_orders enable row level security;
revoke all on public.safra_menu, public.safra_tables, public.safra_staff, public.safra_orders from anon, authenticated, public;

create function public.safra_submit_order(p_id uuid,p_table integer,p_token uuid,p_items jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_rows jsonb; v_count integer; v_sum integer; v_old public.safra_orders%rowtype; v_result public.safra_orders%rowtype;
begin
 if p_id is null or p_token is null or p_table is null or p_items is null or jsonb_typeof(p_items)<>'array' then raise exception 'invalid order'; end if;
 if jsonb_array_length(p_items) not between 1 and 11 then raise exception 'invalid items'; end if;
 if not exists(select 1 from public.safra_tables t where t.table_no=p_table and t.token=p_token and t.active) then raise exception 'invalid table'; end if;
 perform pg_advisory_xact_lock(18142,p_table);
 if exists(select 1 from jsonb_array_elements(p_items) x where jsonb_typeof(x)<>'object' or coalesce(jsonb_typeof(x->'id'),'')<>'string' or coalesce(jsonb_typeof(x->'qty'),'')<>'number' or coalesce(x->>'qty','') !~ '^(?:[1-9]|1[0-9]|20)$') then raise exception 'invalid quantity'; end if;
 if (select count(distinct x->>'id') from jsonb_array_elements(p_items) x)<>jsonb_array_length(p_items) then raise exception 'duplicate item'; end if;
 -- Idempotency: do not recreate an order after a lost network response, even if menu prices changed.
 select * into v_old from public.safra_orders where id=p_id;
 if found then
   if v_old.table_no<>p_table or (select jsonb_agg(jsonb_build_object('id',x->>'id','qty',(x->>'qty')::integer) order by x->>'id') from jsonb_array_elements(v_old.items) x)<>(select jsonb_agg(jsonb_build_object('id',x->>'id','qty',(x->>'qty')::integer) order by x->>'id') from jsonb_array_elements(p_items) x) then raise exception 'conflicting order'; end if;
   return to_jsonb(v_old)-'payment_reference'-'paid_by'-'paid_at'-'updated_at';
 end if;
 select jsonb_agg(jsonb_build_object('id',m.id,'ru',m.ru,'kk',m.kk,'qty',(x->>'qty')::integer,'price',m.price) order by m.id),sum((x->>'qty')::integer),sum((x->>'qty')::integer*m.price)
 into v_rows,v_count,v_sum from jsonb_array_elements(p_items) x join public.safra_menu m on m.id=x->>'id' and m.active;
 if v_rows is null or jsonb_array_length(v_rows)<>jsonb_array_length(p_items) or v_count>20 then raise exception 'invalid or unavailable item'; end if;
 if (select count(*) from public.safra_orders where table_no=p_table and created_at>now()-interval '10 minutes')>=5 or (select count(*) from public.safra_orders where table_no=p_table and status in ('new','cooking','ready'))>=10 then raise exception 'too many orders'; end if;
 insert into public.safra_orders(id,table_no,items,total) values(p_id,p_table,v_rows,v_sum) returning * into v_result;
 return to_jsonb(v_result)-'payment_reference'-'paid_by'-'paid_at'-'updated_at';
end;$$;

create function public.safra_order_status(p_id uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select to_jsonb(o)-'payment_reference'-'paid_by'-'paid_at'-'updated_at' from public.safra_orders o where o.id=p_id;
$$;

create function public.safra_staff_orders() returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(select 1 from public.safra_staff where user_id=auth.uid()) then raise exception 'staff required'; end if;
 return coalesce((select jsonb_agg(to_jsonb(o)-'payment_reference'-'paid_by' order by o.created_at desc) from (select * from public.safra_orders where status in ('new','cooking','ready') or created_at>now()-interval '24 hours' order by created_at desc limit 200) o),'[]'::jsonb);
end;$$;

create function public.safra_staff_update(p_id uuid,p_status text,p_paid boolean,p_reference text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare o public.safra_orders%rowtype;
begin
 if auth.uid() is null or not exists(select 1 from public.safra_staff where user_id=auth.uid()) then raise exception 'staff required'; end if;
 select * into o from public.safra_orders where id=p_id for update;
 if not found then raise exception 'order not found'; end if;
 if p_paid is true then
   if p_status is not null or o.status not in ('cooking','ready','served') or o.payment_status='paid' or length(coalesce(btrim(p_reference),'')) not between 1 and 120 then raise exception 'invalid payment confirmation'; end if;
   update public.safra_orders set payment_status='paid',payment_reference=btrim(p_reference),paid_by=auth.uid(),paid_at=now(),updated_at=now() where id=p_id returning * into o;
 else
   if p_status is null or not ((o.status='new' and p_status in ('cooking','cancelled')) or (o.status='cooking' and p_status in ('ready','cancelled')) or (o.status='ready' and p_status in ('served','cancelled'))) or (p_status='cancelled' and o.payment_status='paid') then raise exception 'invalid status transition'; end if;
   update public.safra_orders set status=p_status,updated_at=now() where id=p_id returning * into o;
 end if;
 return to_jsonb(o)-'payment_reference'-'paid_by'-'paid_at'-'updated_at';
end;$$;

revoke all on function public.safra_submit_order(uuid,integer,uuid,jsonb),public.safra_order_status(uuid),public.safra_staff_orders(),public.safra_staff_update(uuid,text,boolean,text) from public,anon,authenticated;
grant execute on function public.safra_submit_order(uuid,integer,uuid,jsonb),public.safra_order_status(uuid) to anon,authenticated;
grant execute on function public.safra_staff_orders(),public.safra_staff_update(uuid,text,boolean,text) to authenticated;
commit;
