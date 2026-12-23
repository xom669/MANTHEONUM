-- MANTHEONUM v1 Supabase Postgres Migration
-- Implements:
--   - All 7 synced tables with common sync metadata columns
--   - Global monotonic server_seq via trigger for incremental pull
--   - Optimistic version locking & conflict-safe RPC (apply_sync_mutation)
--       * task_logs: deterministic UUIDv5 merge (no duplicates across offline devices)
--       * blocks: keeps both copies on version conflict so writing is never lost
--       * other tables: rejects stale version with current server row for client rebase
--   - Indexes matching data-structure.md
--   - Strict Row-Level Security (user_id = auth.uid())
--   - Private Storage bucket (25 MB cap) scoped to {user_id}/{item_id}/{filename}
--   - Realtime publication for live cross-device pull signals

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- 1. Global monotonic server_seq & trigger helpers
-- ---------------------------------------------------------------------------
create sequence if not exists public.sync_server_seq start 1 increment 1;

create or replace function public.mantheonum_set_sync_columns()
returns trigger
language plpgsql
as $$
begin
  new.server_seq := nextval('public.sync_server_seq');
  new.updated_at := timezone('utc', now());
  if tg_op = 'INSERT' then
    if new.created_at is null then
      new.created_at := timezone('utc', now());
    end if;
    if new.version is null or new.version < 1 then
      new.version := 1;
    end if;
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. Synced Tables
-- ---------------------------------------------------------------------------
create table if not exists public.tasks (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (char_length(trim(title)) > 0),
  notes text not null default '',
  kind text not null check (kind in ('once', 'range', 'daily')),
  start_date date not null,
  end_date date,
  remind_time text check (remind_time is null or remind_time ~ '^\d{2}:\d{2}$'),
  sort_key text not null default '0000',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  version integer not null default 1 check (version >= 1),
  server_seq bigint not null default 0,
  constraint tasks_date_bounds check (end_date is null or end_date >= start_date)
);

create table if not exists public.task_logs (
  id uuid primary key, -- deterministic UUIDv5 of (task_id || ':' || log_date)
  user_id uuid not null references auth.users (id) on delete cascade,
  task_id uuid not null references public.tasks (id) on delete cascade,
  log_date date not null,
  status text not null check (status in ('pending', 'done', 'skipped')),
  snoozed_until timestamptz,
  completed_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  version integer not null default 1 check (version >= 1),
  server_seq bigint not null default 0,
  constraint task_logs_unique_day unique (task_id, log_date)
);

create table if not exists public.folders (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  parent_id uuid references public.folders (id) on delete set null,
  name text not null check (char_length(trim(name)) > 0),
  color text not null default '#6F63F6',
  icon text not null default 'folder',
  favorite boolean not null default false,
  is_inbox boolean not null default false,
  sort_key text not null default '0000',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  version integer not null default 1 check (version >= 1),
  server_seq bigint not null default 0,
  constraint folders_no_self_parent check (parent_id is null or parent_id <> id)
);

create table if not exists public.items (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  folder_id uuid not null references public.folders (id) on delete cascade,
  type text not null check (type in ('link', 'note', 'file')),
  title text not null default '',
  url text,
  source text,
  domain text,
  preview_status text not null default 'none'
    check (preview_status in ('none', 'pending', 'ok', 'unavailable')),
  thumbnail_url text,
  file_path text,
  mime_type text,
  size_bytes bigint check (size_bytes is null or (size_bytes >= 0 and size_bytes <= 26214400)),
  icon text,
  favorite boolean not null default false,
  sort_key text not null default '0000',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  version integer not null default 1 check (version >= 1),
  server_seq bigint not null default 0
);

create table if not exists public.blocks (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  item_id uuid not null references public.items (id) on delete cascade,
  type text not null check (type in ('text', 'checklist', 'code')),
  content jsonb not null default '{}'::jsonb,
  sort_key text not null default '0000',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  version integer not null default 1 check (version >= 1),
  server_seq bigint not null default 0
);

create table if not exists public.tags (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(trim(name)) > 0),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  version integer not null default 1 check (version >= 1),
  server_seq bigint not null default 0,
  constraint tags_user_name_unique unique (user_id, name)
);

create table if not exists public.item_tags (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  item_id uuid not null references public.items (id) on delete cascade,
  tag_id uuid not null references public.tags (id) on delete cascade,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  version integer not null default 1 check (version >= 1),
  server_seq bigint not null default 0,
  constraint item_tags_unique_pair unique (item_id, tag_id)
);

-- ---------------------------------------------------------------------------
-- 3. Attach server_seq + updated_at triggers
-- ---------------------------------------------------------------------------
do $$
declare
  tbl text;
begin
  foreach tbl in array array['tasks','task_logs','folders','items','blocks','tags','item_tags'] loop
    execute format('drop trigger if exists trg_%I_sync on public.%I;', tbl, tbl);
    execute format(
      'create trigger trg_%I_sync before insert or update on public.%I
       for each row execute function public.mantheonum_set_sync_columns();',
      tbl, tbl
    );
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Indexes
-- ---------------------------------------------------------------------------
create index if not exists idx_tasks_user_seq on public.tasks (user_id, server_seq);
create index if not exists idx_task_logs_user_seq on public.task_logs (user_id, server_seq);
create index if not exists idx_folders_user_seq on public.folders (user_id, server_seq);
create index if not exists idx_folders_parent on public.folders (parent_id);
create index if not exists idx_items_user_seq on public.items (user_id, server_seq);
create index if not exists idx_items_folder on public.items (folder_id);
create index if not exists idx_blocks_user_seq on public.blocks (user_id, server_seq);
create index if not exists idx_blocks_item on public.blocks (item_id);
create index if not exists idx_tags_user_seq on public.tags (user_id, server_seq);
create index if not exists idx_item_tags_user_seq on public.item_tags (user_id, server_seq);

-- Only one active Inbox folder per user
create unique index if not exists idx_folders_single_inbox
  on public.folders (user_id)
  where is_inbox = true and deleted_at is null;

-- ---------------------------------------------------------------------------
-- 5. Row-Level Security (strict owner isolation)
-- ---------------------------------------------------------------------------
do $$
declare
  tbl text;
begin
  foreach tbl in array array['tasks','task_logs','folders','items','blocks','tags','item_tags'] loop
    execute format('alter table public.%I enable row level security;', tbl);
    execute format('drop policy if exists %I_owner_all on public.%I;', tbl, tbl);
    execute format(
      'create policy %I_owner_all on public.%I
       for all to authenticated
       using (user_id = auth.uid())
       with check (user_id = auth.uid());',
      tbl, tbl
    );
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. Optimistic-locking sync RPC (runs as invoker so RLS applies)
-- ---------------------------------------------------------------------------
create or replace function public.apply_sync_mutation(
  p_table_name text,
  p_row_id uuid,
  p_operation text,
  p_base_version integer,
  p_payload jsonb
)
returns jsonb
language plpgsql
security invoker
as $$
declare
  v_user_id uuid := auth.uid();
  v_existing jsonb;
  v_existing_version integer;
  v_result jsonb;
  v_copy_id uuid;
  v_copy_content jsonb;
  v_copy_sort text;
begin
  if v_user_id is null then
    raise exception 'Unauthenticated sync mutation';
  end if;

  if p_table_name not in ('tasks','task_logs','folders','items','blocks','tags','item_tags') then
    raise exception 'Invalid table name: %', p_table_name;
  end if;

  -- Check ownership override inside payload
  p_payload := p_payload || jsonb_build_object(
    'id', p_row_id,
    'user_id', v_user_id
  );

  execute format('select to_jsonb(t) from public.%I t where id = $1 and user_id = $2', p_table_name)
    into v_existing
    using p_row_id, v_user_id;

  -- CASE A: New row insert (idempotent via ON CONFLICT)
  if v_existing is null then
    if p_operation = 'delete' then
      return jsonb_build_object('status', 'applied', 'row', null);
    end if;

    if p_table_name = 'task_logs' then
      -- Handle deterministic (task_id, log_date) race across offline devices
      insert into public.task_logs (
        id, user_id, task_id, log_date, status, snoozed_until, completed_at, deleted_at, version
      )
      values (
        p_row_id,
        v_user_id,
        (p_payload->>'task_id')::uuid,
        (p_payload->>'log_date')::date,
        coalesce(p_payload->>'status', 'pending'),
        nullif(p_payload->>'snoozed_until', '')::timestamptz,
        nullif(p_payload->>'completed_at', '')::timestamptz,
        nullif(p_payload->>'deleted_at', '')::timestamptz,
        coalesce((p_payload->>'version')::int, 1)
      )
      on conflict (task_id, log_date) do update
        set status = excluded.status,
            snoozed_until = excluded.snoozed_until,
            completed_at = excluded.completed_at,
            deleted_at = excluded.deleted_at,
            version = public.task_logs.version + 1
      returning to_jsonb(public.task_logs.*) into v_result;

      return jsonb_build_object('status', 'applied', 'row', v_result);
    end if;

    execute format(
      'insert into public.%I select * from jsonb_populate_record(null::public.%I, $1) returning to_jsonb(%I.*)',
      p_table_name, p_table_name, p_table_name
    ) into v_result using p_payload;

    return jsonb_build_object('status', 'applied', 'row', v_result);
  end if;

  -- CASE B: Existing row version check
  v_existing_version := (v_existing->>'version')::integer;

  if p_base_version is not null and p_base_version < v_existing_version then
    -- Special rule: note blocks keep BOTH copies so user writing is never lost
    if p_table_name = 'blocks' and p_operation <> 'delete' then
      v_copy_id := gen_random_uuid();
      v_copy_content := coalesce(p_payload->'content', '{}'::jsonb)
        || jsonb_build_object('conflictCopyOf', p_row_id::text);
      v_copy_sort := coalesce(p_payload->>'sort_key', v_existing->>'sort_key', '0000') || '.1';

      insert into public.blocks (
        id, user_id, item_id, type, content, sort_key, deleted_at, version
      )
      values (
        v_copy_id,
        v_user_id,
        coalesce((p_payload->>'item_id')::uuid, (v_existing->>'item_id')::uuid),
        coalesce(p_payload->>'type', v_existing->>'type', 'text'),
        v_copy_content,
        v_copy_sort,
        null,
        1
      )
      returning to_jsonb(public.blocks.*) into v_result;

      return jsonb_build_object(
        'status', 'conflict_forked',
        'server_row', v_existing,
        'forked_row', v_result
      );
    end if;

    -- All other tables: reject stale version and return current server row for client rebase
    return jsonb_build_object(
      'status', 'version_conflict',
      'server_row', v_existing
    );
  end if;

  -- CASE C: Safe single-pass update or soft delete
  if p_operation = 'delete' then
    execute format(
      'update public.%I set deleted_at = coalesce($1, timezone(''utc'', now())), version = version + 1
       where id = $2 and user_id = $3 returning to_jsonb(%I.*)',
      p_table_name, p_table_name
    ) into v_result using nullif(p_payload->>'deleted_at', '')::timestamptz, p_row_id, v_user_id;
    return jsonb_build_object('status', 'applied', 'row', v_result);
  end if;

  -- Apply per-table mutable columns cleanly in a single UPDATE (single server_seq bump)
  case p_table_name
    when 'tasks' then
      update public.tasks set
        title = coalesce(p_payload->>'title', title),
        notes = coalesce(p_payload->>'notes', notes),
        kind = coalesce(p_payload->>'kind', kind),
        start_date = coalesce((p_payload->>'start_date')::date, start_date),
        end_date = case when p_payload ? 'end_date' then nullif(p_payload->>'end_date', '')::date else end_date end,
        remind_time = case when p_payload ? 'remind_time' then nullif(p_payload->>'remind_time', '') else remind_time end,
        sort_key = coalesce(p_payload->>'sort_key', sort_key),
        deleted_at = case when p_payload ? 'deleted_at' then nullif(p_payload->>'deleted_at', '')::timestamptz else deleted_at end,
        version = v_existing_version + 1
      where id = p_row_id and user_id = v_user_id
      returning to_jsonb(public.tasks.*) into v_result;
    when 'task_logs' then
      update public.task_logs set
        status = coalesce(p_payload->>'status', status),
        snoozed_until = case when p_payload ? 'snoozed_until' then nullif(p_payload->>'snoozed_until', '')::timestamptz else snoozed_until end,
        completed_at = case when p_payload ? 'completed_at' then nullif(p_payload->>'completed_at', '')::timestamptz else completed_at end,
        deleted_at = case when p_payload ? 'deleted_at' then nullif(p_payload->>'deleted_at', '')::timestamptz else deleted_at end,
        version = v_existing_version + 1
      where id = p_row_id and user_id = v_user_id
      returning to_jsonb(public.task_logs.*) into v_result;
    when 'folders' then
      update public.folders set
        parent_id = case when p_payload ? 'parent_id' then nullif(p_payload->>'parent_id', '')::uuid else parent_id end,
        name = coalesce(p_payload->>'name', name),
        color = coalesce(p_payload->>'color', color),
        icon = coalesce(p_payload->>'icon', icon),
        favorite = coalesce((p_payload->>'favorite')::boolean, favorite),
        sort_key = coalesce(p_payload->>'sort_key', sort_key),
        deleted_at = case when p_payload ? 'deleted_at' then nullif(p_payload->>'deleted_at', '')::timestamptz else deleted_at end,
        version = v_existing_version + 1
      where id = p_row_id and user_id = v_user_id
      returning to_jsonb(public.folders.*) into v_result;
    when 'items' then
      update public.items set
        folder_id = coalesce((p_payload->>'folder_id')::uuid, folder_id),
        type = coalesce(p_payload->>'type', type),
        title = coalesce(p_payload->>'title', title),
        url = case when p_payload ? 'url' then nullif(p_payload->>'url', '') else url end,
        source = case when p_payload ? 'source' then nullif(p_payload->>'source', '') else source end,
        domain = case when p_payload ? 'domain' then nullif(p_payload->>'domain', '') else domain end,
        preview_status = coalesce(p_payload->>'preview_status', preview_status),
        thumbnail_url = case when p_payload ? 'thumbnail_url' then nullif(p_payload->>'thumbnail_url', '') else thumbnail_url end,
        file_path = case when p_payload ? 'file_path' then nullif(p_payload->>'file_path', '') else file_path end,
        mime_type = case when p_payload ? 'mime_type' then nullif(p_payload->>'mime_type', '') else mime_type end,
        size_bytes = case when p_payload ? 'size_bytes' then nullif(p_payload->>'size_bytes', '')::bigint else size_bytes end,
        icon = case when p_payload ? 'icon' then nullif(p_payload->>'icon', '') else icon end,
        favorite = coalesce((p_payload->>'favorite')::boolean, favorite),
        sort_key = coalesce(p_payload->>'sort_key', sort_key),
        deleted_at = case when p_payload ? 'deleted_at' then nullif(p_payload->>'deleted_at', '')::timestamptz else deleted_at end,
        version = v_existing_version + 1
      where id = p_row_id and user_id = v_user_id
      returning to_jsonb(public.items.*) into v_result;
    when 'blocks' then
      update public.blocks set
        item_id = coalesce((p_payload->>'item_id')::uuid, item_id),
        type = coalesce(p_payload->>'type', type),
        content = coalesce(p_payload->'content', content),
        sort_key = coalesce(p_payload->>'sort_key', sort_key),
        deleted_at = case when p_payload ? 'deleted_at' then nullif(p_payload->>'deleted_at', '')::timestamptz else deleted_at end,
        version = v_existing_version + 1
      where id = p_row_id and user_id = v_user_id
      returning to_jsonb(public.blocks.*) into v_result;
    when 'tags' then
      update public.tags set
        name = coalesce(p_payload->>'name', name),
        deleted_at = case when p_payload ? 'deleted_at' then nullif(p_payload->>'deleted_at', '')::timestamptz else deleted_at end,
        version = v_existing_version + 1
      where id = p_row_id and user_id = v_user_id
      returning to_jsonb(public.tags.*) into v_result;
    when 'item_tags' then
      update public.item_tags set
        deleted_at = case when p_payload ? 'deleted_at' then nullif(p_payload->>'deleted_at', '')::timestamptz else deleted_at end,
        version = v_existing_version + 1
      where id = p_row_id and user_id = v_user_id
      returning to_jsonb(public.item_tags.*) into v_result;
  end case;

  return jsonb_build_object('status', 'applied', 'row', v_result);
end;
$$;

-- ---------------------------------------------------------------------------
-- 7. Private Storage bucket (25 MB cap, path {user_id}/{item_id}/{filename})
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit)
values ('mantheonum-files', 'mantheonum-files', false, 26214400)
on conflict (id) do update
  set public = false,
      file_size_limit = 26214400;

drop policy if exists mantheonum_storage_owner_all on storage.objects;
create policy mantheonum_storage_owner_all on storage.objects
  for all to authenticated
  using (
    bucket_id = 'mantheonum-files'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'mantheonum-files'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ---------------------------------------------------------------------------
-- 8. Enable Realtime publication for lightweight pull notifications
-- ---------------------------------------------------------------------------
do $$
declare
  tbl text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach tbl in array array['tasks','task_logs','folders','items','blocks','tags','item_tags'] loop
      begin
        execute format('alter publication supabase_realtime add table public.%I;', tbl);
      exception when duplicate_object then
        null;
      end;
    end loop;
  end if;
end;
$$;
