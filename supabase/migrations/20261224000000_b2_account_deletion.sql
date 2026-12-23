begin;

-- Keep the old Storage endpoint blocked. Only the B2 worker can use this entry point.
create function public.b2_begin_account_deletion(p_user_id uuid, p_session_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
  perform pg_advisory_xact_lock(712603,3);
  -- Do not end pairing until every started upload has a version we can delete.
  if exists(select from public.media_objects where owner_id=p_user_id
      and b2_upload_started_at is not null and b2_file_id is null) then
    return jsonb_build_object('ok',false,'error','UPLOAD_RECONCILIATION_REQUIRED');
  end if;
  -- Existing routine validates the recent session and freezes the account.
  return duodle_private.begin_account_deletion(p_user_id,p_session_id);
end $$;
revoke all on function public.b2_begin_account_deletion(uuid,uuid) from public,anon,authenticated;
grant execute on function public.b2_begin_account_deletion(uuid,uuid) to service_role;
commit;
