-- SAFRA v6 pilot, one venue. Fresh Supabase project only; not yet deployed. Do not run over an existing v4 schema.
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
alter table public.safra_menu add column category integer not null default 2 check(category between 1 and 5),add column description_ru text not null default '',add column description_kk text not null default '',add column weight text not null default '',add column image_id text not null default '' check(image_id='' or image_id ~ '^photo-[0-9]+-[a-f0-9]+$');
update public.safra_menu set category=1, description_ru='Воздушные панкейки, ягоды и сироп.',description_kk='Үлпілдек панкейк, жидектер және шәрбат.',weight='240 г',image_id='photo-1528207776546-365bb710ee93' where id='photo-1528207776546-365bb710ee93';
update public.safra_menu set category=1, description_ru='Хрустящий тост, авокадо и яйцо.',description_kk='Қытырлақ тост, авокадо және жұмыртқа.',weight='220 г',image_id='photo-1525351484163-7529414344d8' where id='photo-1525351484163-7529414344d8';
update public.safra_menu set category=2, description_ru='Говяжья котлета, сыр, овощи и фирменный соус.',description_kk='Сиыр етінен котлет, ірімшік, көкөністер және фирмалық тұздық.',weight='350 г',image_id='photo-1568901346375-23c9450c58cd' where id='photo-1568901346375-23c9450c58cd';
update public.safra_menu set category=2, description_ru='Томатный соус, моцарелла и базилик.',description_kk='Қызанақ тұздығы, моцарелла және райхан.',weight='450 г',image_id='photo-1574071318508-1cdbab80d002' where id='photo-1574071318508-1cdbab80d002';
update public.safra_menu set category=2, description_ru='Паста, томатный соус и ароматные травы.',description_kk='Паста, қызанақ тұздығы және хош иісті шөптер.',weight='300 г',image_id='photo-1473093295043-cdd812d0e601' where id='photo-1473093295043-cdd812d0e601';
update public.safra_menu set category=3, description_ru='Свежие овощи, зелень и лёгкая заправка.',description_kk='Балғын көкөністер, көк шөп және жеңіл тұздық.',weight='200 г',image_id='photo-1512621776951-a57141f2eefd' where id='photo-1512621776951-a57141f2eefd';
update public.safra_menu set category=3, description_ru='Авокадо, свежие овощи и лимонная заправка.',description_kk='Авокадо, балғын көкөністер және лимон тұздығы.',weight='220 г',image_id='photo-1540420773420-3366772f4999' where id='photo-1540420773420-3366772f4999';
update public.safra_menu set category=4, description_ru='Нежный сливочный десерт.',description_kk='Нәзік кілегейлі десерт.',weight='140 г',image_id='photo-1533134242443-d4fd215305ad' where id='photo-1533134242443-d4fd215305ad';
update public.safra_menu set category=4, description_ru='Насыщенный шоколадный вкус.',description_kk='Қанық шоколад дәмі.',weight='150 г',image_id='photo-1578985545062-69928b1d9587' where id='photo-1578985545062-69928b1d9587';
update public.safra_menu set category=5, description_ru='Эспрессо и нежная молочная пена.',description_kk='Эспрессо және нәзік сүт көбігі.',weight='250 мл',image_id='photo-1534778101976-62847782c213' where id='photo-1534778101976-62847782c213';
update public.safra_menu set category=5, description_ru='Освежающий цитрусовый напиток.',description_kk='Сергітетін цитрус сусыны.',weight='400 мл',image_id='photo-1513558161293-cdaf765edfdc' where id='photo-1513558161293-cdaf765edfdc';
create table public.safra_tables(table_no integer primary key check(table_no between 1 and 100), token uuid unique not null default gen_random_uuid(), active boolean not null default true);
insert into public.safra_tables(table_no) select generate_series(1,10);
create table public.safra_staff(user_id uuid primary key references auth.users(id) on delete cascade, role text not null default 'kitchen' check(role in ('owner','kitchen','cashier')));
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
 if jsonb_array_length(p_items) not between 1 and 20 then raise exception 'invalid items'; end if;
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
declare o public.safra_orders%rowtype; v_role text;
begin
 select role into v_role from public.safra_staff where user_id=auth.uid();
 if v_role is null then raise exception 'staff required'; end if;
 if p_paid is true and v_role not in ('owner','cashier') then raise exception 'cashier required'; end if;
 if p_paid is not true and v_role not in ('owner','kitchen') then raise exception 'kitchen required'; end if;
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
grant execute on function public.safra_order_status(uuid) to anon,authenticated;
grant execute on function public.safra_staff_orders(),public.safra_staff_update(uuid,text,boolean,text) to authenticated;
-- v6 cloud: public active catalog, owner-managed menu and role-based authorization.
create function public.safra_public_menu() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(m) order by category,ru,id),'[]'::jsonb) from public.safra_menu m where active;
$$;
create function public.safra_my_role() returns text language sql stable security definer set search_path='' as $$
 select role from public.safra_staff where user_id=auth.uid();
$$;
create function public.safra_owner_menu() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select 1 from public.safra_staff where user_id=auth.uid() and role='owner') then raise exception 'owner required'; end if;
 return coalesce((select jsonb_agg(to_jsonb(m) order by category,ru,id) from public.safra_menu m),'[]'::jsonb);
end;$$;
create function public.safra_owner_save_menu(p_item jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare m public.safra_menu%rowtype; v_id text; v_price integer; v_category integer; v_active boolean; v_image text;
begin
 if not exists(select 1 from public.safra_staff where user_id=auth.uid() and role='owner') then raise exception 'owner required'; end if;
 if p_item is null or jsonb_typeof(p_item)<>'object' then raise exception 'invalid item'; end if;
 v_id:=p_item->>'id'; v_image:=coalesce(p_item->>'image_id','');
 if v_id is null or v_id !~ '^[a-zA-Z0-9_-]{1,80}$' or length(coalesce(btrim(p_item->>'ru'),'')) not between 1 and 100 or length(coalesce(btrim(p_item->>'kk'),'')) not between 1 and 100 or length(coalesce(p_item->>'description_ru',''))>500 or length(coalesce(p_item->>'description_kk',''))>500 or length(coalesce(p_item->>'weight',''))>40 or length(v_image)>80 or (v_image<>'' and v_image !~ '^photo-[0-9]+-[a-f0-9]+$') then raise exception 'invalid item fields'; end if;
 if coalesce(p_item->>'price','') !~ '^[0-9]{1,7}$' or coalesce(p_item->>'category','') !~ '^[1-5]$' or coalesce(jsonb_typeof(p_item->'active'),'')<>'boolean' then raise exception 'invalid price/category/availability'; end if;
 v_price:=(p_item->>'price')::integer;v_category:=(p_item->>'category')::integer;v_active:=(p_item->>'active')::boolean;
 if v_price not between 1 and 1000000 then raise exception 'invalid price'; end if;
 if (select count(*) from public.safra_menu)>=500 and not exists(select 1 from public.safra_menu where id=v_id) then raise exception 'menu capacity'; end if;
 insert into public.safra_menu(id,ru,kk,price,active,category,description_ru,description_kk,weight,image_id) values(v_id,btrim(p_item->>'ru'),btrim(p_item->>'kk'),v_price,v_active,v_category,coalesce(p_item->>'description_ru',''),coalesce(p_item->>'description_kk',''),coalesce(p_item->>'weight',''),v_image)
 on conflict(id) do update set ru=excluded.ru,kk=excluded.kk,price=excluded.price,active=excluded.active,category=excluded.category,description_ru=excluded.description_ru,description_kk=excluded.description_kk,weight=excluded.weight,image_id=excluded.image_id returning * into m;
 return to_jsonb(m);
end;$$;
create function public.safra_owner_tables() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select 1 from public.safra_staff where user_id=auth.uid() and role='owner') then raise exception 'owner required'; end if;
 return coalesce((select jsonb_agg(to_jsonb(t) order by table_no) from public.safra_tables t),'[]'::jsonb);
end;$$;
create function public.safra_owner_save_table(p_table integer,p_active boolean,p_rotate boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
declare t public.safra_tables%rowtype;
begin
 if not exists(select 1 from public.safra_staff where user_id=auth.uid() and role='owner') then raise exception 'owner required'; end if;
 if p_table is null or p_table not between 1 and 100 or p_active is null then raise exception 'invalid table'; end if;
 insert into public.safra_tables(table_no,active) values(p_table,p_active) on conflict(table_no) do update set active=excluded.active,token=case when p_rotate is true then gen_random_uuid() else public.safra_tables.token end returning * into t;
 return to_jsonb(t);
end;$$;
-- Atomic price check. If server sum differs from the amount confirmed by the guest,
-- rollback the insert rather than silently accept a changed bill.
create function public.safra_submit_order_v6(p_id uuid,p_table integer,p_token uuid,p_items jsonb,p_expected_total integer) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if p_expected_total is null or p_expected_total<1 then raise exception 'invalid total'; end if;
 result:=public.safra_submit_order(p_id,p_table,p_token,p_items);
 if (result->>'total')::integer<>p_expected_total then raise exception 'price changed, refresh menu'; end if;
 return result;
end;$$;
revoke all on function public.safra_public_menu(),public.safra_my_role(),public.safra_owner_menu(),public.safra_owner_save_menu(jsonb),public.safra_owner_tables(),public.safra_owner_save_table(integer,boolean,boolean),public.safra_submit_order_v6(uuid,integer,uuid,jsonb,integer) from public,anon,authenticated;
grant execute on function public.safra_public_menu(),public.safra_submit_order_v6(uuid,integer,uuid,jsonb,integer) to anon,authenticated;
grant execute on function public.safra_my_role(),public.safra_owner_menu(),public.safra_owner_save_menu(jsonb),public.safra_owner_tables(),public.safra_owner_save_table(integer,boolean,boolean) to authenticated;
commit;
