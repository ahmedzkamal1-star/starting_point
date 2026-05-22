create table public.categories (
  id serial not null,
  name text not null,
  description text null,
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  constraint categories_pkey primary key (id),
  constraint categories_name_key unique (name)
) TABLESPACE pg_default;

-- Enable row level security
alter table public.categories enable row level security;

-- Policy: allow authenticated users to select, insert, update, delete (adjust as needed)
create policy "authenticated can select" on public.categories for select using (auth.uid() is not null);
create policy "authenticated can insert" on public.categories for insert with check (auth.uid() is not null);
create policy "authenticated can update" on public.categories for update using (auth.uid() is not null) with check (auth.uid() is not null);
create policy "authenticated can delete" on public.categories for delete using (auth.uid() is not null);
