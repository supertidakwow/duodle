import { handle, json, removeMedia } from '../_shared/deletion.ts';

Deno.serve((req) => handle(req, async (ctx, body) => {
  await removeMedia(ctx, body.media_id);
  return json(200, { ok: true, media_id: body.media_id });
}));
