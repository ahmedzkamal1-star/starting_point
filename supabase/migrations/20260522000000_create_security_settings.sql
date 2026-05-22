create table public.security_settings (
  id serial not null,
  setting_key text not null,
  setting_value text null,
  description text null,
  updated_at timestamp with time zone null default now(),
  constraint security_settings_pkey primary key (id),
  constraint security_settings_setting_key_key unique (setting_key)
) TABLESPACE pg_default;
