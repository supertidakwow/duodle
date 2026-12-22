import { handle, HttpError, json, removeMedia, rpc, uuid } from '../_shared/deletion.ts';

Deno.serve((req) => handle(req, async (ctx, body) => {
  if (!uuid(body.media_id)) throw new HttpError(400, 'INVALID_MEDIA_ID');
  const result = await rpc(ctx, 'begin_media_deletion', { p_user_id: ctx.userId, p_media_id: body.media_id });
  if (!result.already_deleted) await removeMedia(ctx, result);
  return json(200, { ok: true, media_id: body.media_id });
}));