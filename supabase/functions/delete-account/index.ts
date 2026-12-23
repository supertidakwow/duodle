import { handle, HttpError, json, removeMedia, rpc } from '../_shared/deletion.ts';

Deno.serve((req) => handle(req, async (ctx, body) => {
  if (body.confirm !== 'DELETE_MY_ACCOUNT') throw new HttpError(400, 'CONFIRMATION_REQUIRED');
  const args = { p_user_id: ctx.userId };
  await rpc(ctx, 'b2_begin_account_deletion', { ...args, p_session_id: ctx.sessionId });
  const batch = await rpc(ctx, 'account_deletion_batch', args);
  if (!Array.isArray(batch.items)) throw new HttpError(500, 'INVALID_BATCH');
  // Process at most 20 objects in one invocation to stay within function limits.
  // Retrying is safe after partial progress; account remains blocked in the meantime.
  for (const item of batch.items) await removeMedia(ctx, item.media_id);
  const next = await rpc(ctx, 'account_deletion_batch', args);
  if (!Array.isArray(next.items)) throw new HttpError(500, 'INVALID_BATCH');
  if (next.items.length > 0) return json(202, { ok: true, status: 'pending', retry: true });
  await rpc(ctx, 'check_account_deletion', args);
  const { error } = await ctx.admin.auth.admin.deleteUser(ctx.userId, false);
  if (error) throw new HttpError(503, 'AUTH_DELETE_RETRY');
  return json(200, { ok: true, status: 'deleted' });
}));
