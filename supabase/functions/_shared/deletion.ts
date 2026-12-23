import { authorizeB2, deleteVersion } from './b2.ts';
import { createClient } from 'npm:@supabase/supabase-js@2';

export class HttpError extends Error {
  constructor(public status: number, public code: string) { super(code); }
}
export const uuid = (s: unknown): s is string =>
  typeof s === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(s);
export function json(status: number, data: unknown) {
  return Response.json(data, { status, headers: { 'Cache-Control': 'no-store' } });
}
export async function handle(req: Request, fn: (ctx: Awaited<ReturnType<typeof authenticate>>, body: Record<string, unknown>) => Promise<Response>) {
  try {
    if (req.method !== 'POST') throw new HttpError(405, 'METHOD_NOT_ALLOWED');
    const ctx = await authenticate(req);
    const raw = await req.text();
    if (raw.length > 4096) throw new HttpError(413, 'PAYLOAD_TOO_LARGE');
    let body: unknown;
    try { body = JSON.parse(raw); } catch { throw new HttpError(400, 'INVALID_JSON'); }
    if (!body || typeof body !== 'object' || Array.isArray(body)) throw new HttpError(400, 'INVALID_JSON');
    return await fn(ctx, body as Record<string, unknown>);
  } catch (e) {
    if (e instanceof HttpError) return json(e.status, { ok: false, error: e.code });
    console.error('Deletion request failed'); // Never log JWTs, paths, or user content.
    return json(500, { ok: false, error: 'INTERNAL_ERROR' });
  }
}
async function authenticate(req: Request) {
  const match = /^Bearer ([^\s]+)$/i.exec(req.headers.get('Authorization') ?? '');
  if (!match) throw new HttpError(401, 'UNAUTHENTICATED');
  const token = match[1];
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) throw new HttpError(500, 'SERVER_CONFIGURATION');
  const admin = createClient(url, key, { auth: { autoRefreshToken: false, persistSession: false, detectSessionInUrl: false } });
  // Explicit online Auth validation, even if gateway JWT verification is disabled.
  // Never set the client Authorization header to the user JWT: admin operations need service role.
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data.user || !uuid(data.user.id)) throw new HttpError(401, 'UNAUTHENTICATED');
  let sessionId: unknown;
  try {
    const part = token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/');
    const padded = part.padEnd(Math.ceil(part.length / 4) * 4, '=');
    const claims = JSON.parse(atob(padded)); // Only read claims after getUser verified this exact token.
    if (claims.sub !== data.user.id) throw new Error('subject mismatch');
    sessionId = claims.session_id;
  } catch { throw new HttpError(401, 'INVALID_SESSION'); }
  if (!uuid(sessionId)) throw new HttpError(401, 'INVALID_SESSION');
  return { admin, userId: data.user.id, sessionId };
}
export type Context = Awaited<ReturnType<typeof authenticate>> & { b2?: Awaited<ReturnType<typeof authorizeB2>> };
export async function rpc(ctx: Context, name: string, args: Record<string, unknown>) {
  const { data, error } = await ctx.admin.rpc(name, args);
  if (error || !data || typeof data !== 'object') throw new HttpError(503, 'DATABASE_RETRY');
  if (data.ok !== true) {
    const code = typeof data.error === 'string' ? data.error : 'DATABASE_RETRY';
    const status = code === 'REAUTH_REQUIRED' ? 403 : ['MEDIA_UNAVAILABLE','ACCOUNT_UNAVAILABLE'].includes(code) ? 404 : 409;
    throw new HttpError(status, code);
  }
  return data;
}
export async function removeMedia(ctx: Context, mediaId: unknown) {
  if (!uuid(mediaId)) throw new HttpError(400, 'INVALID_MEDIA_ID');
  const args = { p_actor: ctx.userId, p_media_id: mediaId.toLowerCase() };
  const item = await rpc(ctx, 'b2_begin_delete', args);
  if (item.already_deleted) return;
  const { object_key, file_id } = item;
  if (item.bucket_id !== 'duodle-media' || object_key !== `${ctx.userId}/${args.p_media_id}.enc`) {
    throw new HttpError(409, 'INVALID_MEDIA_PATH');
  }
  // Only reservations that never started an upload can have a null version here.
  if (file_id !== null) {
    if (typeof file_id !== 'string' || !file_id) throw new HttpError(409, 'INVALID_MEDIA_VERSION');
    try {
      ctx.b2 ??= await authorizeB2();
      await deleteVersion(ctx.b2, object_key, file_id);
    } catch {
      throw new HttpError(503, 'B2_DELETE_RETRY');
    }
  }
  await rpc(ctx, 'b2_confirm_delete', { ...args, p_file_id: file_id });
}
