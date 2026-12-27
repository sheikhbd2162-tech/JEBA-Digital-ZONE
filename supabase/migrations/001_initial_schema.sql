-- JEBA Digital ZONE initial schema. Run in Supabase SQL Editor.
create extension if not exists pgcrypto;
create type public.app_role as enum ('master_admin','customer','staff','reseller');
create type public.order_status as enum ('pending','received','approved','processing','completed','file_uploaded','delivered','rejected','cancelled','refunded');
create type public.tx_type as enum ('deposit','order_charge','refund','admin_adjustment');
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 full_name text, phone text, role public.app_role not null default 'customer',
 created_at timestamptz not null default now()
);
create table public.categories (
 id uuid primary key default gen_random_uuid(), name text not null unique, description text,
 sort_order int not null default 0, is_active boolean not null default true, created_at timestamptz not null default now()
);
create table public.services (
 id uuid primary key default gen_random_uuid(), category_id uuid references public.categories(id) on delete set null,
 name text not null, description text, price numeric(12,2) not null check(price>=0),
 is_active boolean not null default true, delivery_estimate text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.service_forms (
 id uuid primary key default gen_random_uuid(), service_id uuid not null references public.services(id) on delete cascade,
 name text not null default 'Default Form', schema jsonb not null default '{"fields":[]}'::jsonb,
 version int not null default 1, is_published boolean not null default true, updated_at timestamptz not null default now()
);
create table public.service_form_fields (
 id uuid primary key default gen_random_uuid(), form_id uuid not null references public.service_forms(id) on delete cascade,
 field_key text not null, label text not null, field_type text not null, is_required boolean not null default false,
 options jsonb not null default '[]'::jsonb, validation jsonb not null default '{}'::jsonb, sort_order int not null default 0
);
create table public.wallets (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 balance numeric(12,2) not null default 0 check(balance>=0), updated_at timestamptz not null default now()
);
create table public.orders (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id),
 service_id uuid not null references public.services(id), status public.order_status not null default 'pending',
 price_snapshot numeric(12,2) not null check(price_snapshot>=0), form_data jsonb not null default '{}'::jsonb,
 customer_note text, internal_note text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.wallet_transactions (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id),
 type public.tx_type not null, amount numeric(12,2) not null check(amount>0),
 previous_balance numeric(12,2) not null, new_balance numeric(12,2) not null,
 status text not null default 'completed', related_order_id uuid references public.orders(id),
 reference text unique, created_at timestamptz not null default now()
);
create table public.payment_methods (
 id uuid primary key default gen_random_uuid(), provider_name text not null unique,
 receiving_number text not null default '01921032162', account_type text not null default 'personal',
 instructions text, min_deposit numeric(12,2) not null default 50, max_deposit numeric(12,2) not null default 50000,
 is_active boolean not null default false, verified boolean not null default false, created_at timestamptz not null default now()
);
create table public.deposit_requests (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id),
 amount numeric(12,2) not null check(amount>0), payment_method text not null, sender_number text not null,
 transaction_id text not null, status text not null default 'pending' check(status in ('pending','approved','rejected')),
 admin_note text, reviewed_by uuid references public.profiles(id), reviewed_at timestamptz, created_at timestamptz not null default now(),
 unique(payment_method, transaction_id)
);
create table public.order_files (
 id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id) on delete cascade,
 user_id uuid not null references public.profiles(id), storage_path text not null, file_name text not null,
 content_type text, uploaded_by uuid references public.profiles(id), is_deliverable boolean not null default true,
 created_at timestamptz not null default now()
);
create table public.staff_assignments (
 id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id) on delete cascade,
 staff_id uuid not null references public.profiles(id), assigned_by uuid references public.profiles(id), created_at timestamptz not null default now(), unique(order_id,staff_id)
);
create table public.reseller_commissions (
 id uuid primary key default gen_random_uuid(), reseller_id uuid not null references public.profiles(id),
 order_id uuid not null references public.orders(id), amount numeric(12,2) not null check(amount>=0),
 status text not null default 'pending', created_at timestamptz not null default now()
);
create table public.notifications (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id),
 title text not null, body text not null, read_at timestamptz, created_at timestamptz not null default now()
);
create table public.api_providers (
 id uuid primary key default gen_random_uuid(), name text not null, base_url text, secret_env_name text,
 is_active boolean not null default false, created_at timestamptz not null default now()
);
create table public.api_logs (
 id uuid primary key default gen_random_uuid(), provider_id uuid references public.api_providers(id),
 order_id uuid references public.orders(id), direction text, status text, safe_summary jsonb, created_at timestamptz not null default now()
);
create table public.audit_logs (
 id uuid primary key default gen_random_uuid(), actor_id uuid references public.profiles(id),
 action text not null, entity_type text, entity_id text, details jsonb not null default '{}'::jsonb, created_at timestamptz not null default now()
);
create table public.website_settings (key text primary key, value jsonb not null, updated_at timestamptz not null default now());

create or replace function public.current_app_role() returns public.app_role
language sql stable security definer set search_path=public as $$
 select role from public.profiles where id=auth.uid()
$$;
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path=public as $$
 select coalesce(public.current_app_role()='master_admin',false)
$$;

-- Create profile and zero wallet automatically after signup.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,full_name,phone,role)
 values(new.id,new.raw_user_meta_data->>'full_name',new.raw_user_meta_data->>'phone','customer')
 on conflict(id) do nothing;
 insert into public.wallets(user_id,balance) values(new.id,0) on conflict(user_id) do nothing;
 return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

-- Atomic prepaid order placement: server-side DB transaction; no browser balance writes.
create or replace function public.place_service_order(p_service_id uuid,p_form_data jsonb)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_user uuid:=auth.uid(); v_price numeric(12,2); v_balance numeric(12,2); v_order uuid; v_ref text;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select price into v_price from public.services where id=p_service_id and is_active=true for share;
 if v_price is null then raise exception 'Service unavailable'; end if;
 select balance into v_balance from public.wallets where user_id=v_user for update;
 if v_balance is null or v_balance<v_price then raise exception 'Insufficient wallet balance'; end if;
 update public.wallets set balance=balance-v_price,updated_at=now() where user_id=v_user returning balance into v_balance;
 insert into public.orders(user_id,service_id,price_snapshot,form_data) values(v_user,p_service_id,v_price,coalesce(p_form_data,'{}'::jsonb)) returning id into v_order;
 v_ref:='ORD-'||replace(v_order::text,'-','');
 insert into public.wallet_transactions(user_id,type,amount,previous_balance,new_balance,related_order_id,reference)
 values(v_user,'order_charge',v_price,v_balance+v_price,v_balance,v_order,v_ref);
 return v_order;
end $$;

-- Deposit approval is admin-only and idempotent.
create or replace function public.review_deposit(p_request_id uuid,p_approve boolean,p_note text default null)
returns void language plpgsql security definer set search_path=public as $$
declare d public.deposit_requests%rowtype; old_bal numeric(12,2); new_bal numeric(12,2);
begin
 if not public.is_admin() then raise exception 'Admin only'; end if;
 select * into d from public.deposit_requests where id=p_request_id for update;
 if not found or d.status<>'pending' then raise exception 'Request not pending'; end if;
 if p_approve then
   select balance into old_bal from public.wallets where user_id=d.user_id for update;
   update public.wallets set balance=balance+d.amount,updated_at=now() where user_id=d.user_id returning balance into new_bal;
   insert into public.wallet_transactions(user_id,type,amount,previous_balance,new_balance,reference)
   values(d.user_id,'deposit',d.amount,old_bal,new_bal,'DEP-'||replace(d.id::text,'-',''));
   update public.deposit_requests set status='approved',admin_note=p_note,reviewed_by=auth.uid(),reviewed_at=now() where id=d.id;
 else
   update public.deposit_requests set status='rejected',admin_note=p_note,reviewed_by=auth.uid(),reviewed_at=now() where id=d.id;
 end if;
end $$;

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.services enable row level security;
alter table public.service_forms enable row level security;
alter table public.service_form_fields enable row level security;
alter table public.wallets enable row level security;
alter table public.orders enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.payment_methods enable row level security;
alter table public.deposit_requests enable row level security;
alter table public.order_files enable row level security;
alter table public.staff_assignments enable row level security;
alter table public.reseller_commissions enable row level security;
alter table public.notifications enable row level security;
alter table public.api_providers enable row level security;
alter table public.api_logs enable row level security;
alter table public.audit_logs enable row level security;
alter table public.website_settings enable row level security;

create policy "profiles read own or admin" on public.profiles for select using(id=auth.uid() or public.is_admin());
create policy "profiles update own or admin" on public.profiles for update using(id=auth.uid() or public.is_admin()) with check(id=auth.uid() or public.is_admin());
create policy "categories public active read" on public.categories for select using(is_active or public.is_admin());
create policy "categories admin manage" on public.categories for all using(public.is_admin()) with check(public.is_admin());
create policy "services public active read" on public.services for select using(is_active or public.is_admin());
create policy "services admin manage" on public.services for all using(public.is_admin()) with check(public.is_admin());
create policy "forms public published read" on public.service_forms for select using(is_published or public.is_admin());
create policy "forms admin manage" on public.service_forms for all using(public.is_admin()) with check(public.is_admin());
create policy "fields read published form" on public.service_form_fields for select using(exists(select 1 from public.service_forms f where f.id=form_id and (f.is_published or public.is_admin())));
create policy "fields admin manage" on public.service_form_fields for all using(public.is_admin()) with check(public.is_admin());
create policy "wallet read own admin" on public.wallets for select using(user_id=auth.uid() or public.is_admin());
create policy "orders read own admin" on public.orders for select using(user_id=auth.uid() or public.is_admin() or exists(select 1 from public.staff_assignments a where a.order_id=id and a.staff_id=auth.uid()));
create policy "transactions read own admin" on public.wallet_transactions for select using(user_id=auth.uid() or public.is_admin());
create policy "payment methods active read" on public.payment_methods for select using((is_active and verified) or public.is_admin());
create policy "payment methods admin manage" on public.payment_methods for all using(public.is_admin()) with check(public.is_admin());
create policy "deposit own read" on public.deposit_requests for select using(user_id=auth.uid() or public.is_admin());
create policy "deposit own insert" on public.deposit_requests for insert with check(user_id=auth.uid());
create policy "deposit admin update" on public.deposit_requests for update using(public.is_admin()) with check(public.is_admin());
create policy "files own read admin" on public.order_files for select using(user_id=auth.uid() or public.is_admin() or exists(select 1 from public.staff_assignments a where a.order_id=order_id and a.staff_id=auth.uid()));
create policy "files admin insert" on public.order_files for insert with check(public.is_admin());
create policy "assignments admin manage" on public.staff_assignments for all using(public.is_admin()) with check(public.is_admin());
create policy "commissions own read admin" on public.reseller_commissions for select using(reseller_id=auth.uid() or public.is_admin());
create policy "notifications own read" on public.notifications for select using(user_id=auth.uid() or public.is_admin());
create policy "notifications admin manage" on public.notifications for all using(public.is_admin()) with check(public.is_admin());
create policy "api providers admin only" on public.api_providers for all using(public.is_admin()) with check(public.is_admin());
create policy "api logs admin only" on public.api_logs for all using(public.is_admin()) with check(public.is_admin());
create policy "audit logs admin only" on public.audit_logs for all using(public.is_admin()) with check(public.is_admin());
create policy "settings public read" on public.website_settings for select using(true);
create policy "settings admin manage" on public.website_settings for all using(public.is_admin()) with check(public.is_admin());

-- Storage bucket: create private bucket manually or via dashboard named order-deliverables.
-- Never expose service_role key in frontend. Admin bootstrap is described in README.
grant execute on function public.place_service_order(uuid,jsonb) to authenticated;
grant execute on function public.review_deposit(uuid,boolean,text) to authenticated;
