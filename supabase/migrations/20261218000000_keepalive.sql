-- Keepalive heartbeat.
--
-- Supabase pauses free-tier projects that look inactive, and a read that RLS
-- turns into an empty result did not seem to count: the project paused even
-- though the keepalive workflow had read from it three days before. This
-- gives the workflow something that writes: each call inserts a heartbeat row
-- and deletes the older ones, so it makes real writes and the table never
-- holds more than one row.
--
-- Anyone with the public key can call it, but all it can do is replace that
-- one row. Clients can't touch the table directly (RLS on, no policies).

create table public.keepalive (
	id bigint generated always as identity primary key,
	beat_at timestamptz not null default now()
);

alter table public.keepalive enable row level security;

create function public.keepalive()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
	new_id bigint;
	removed integer;
begin
	insert into public.keepalive default values returning id into new_id;
	delete from public.keepalive where id <> new_id;
	get diagnostics removed = row_count;
	return jsonb_build_object(
		'beat', new_id,
		'removed', removed,
		'campaigns', (select count(*) from public.campaigns),
		'nodes', (select count(*) from public.nodes)
	);
end;
$$;

revoke execute on function public.keepalive() from public;
grant execute on function public.keepalive() to anon, authenticated;
