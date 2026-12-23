import { authorizeB2, digest, env, json, verifiedUser } from "../_shared/b2.ts";

export async function download(req: Request): Promise<Response> {
  const fail = (status: number) =>
    Response.json({ ok: false }, {
      status,
      headers: { "Cache-Control": "no-store" },
    });
  if (req.method !== "GET") return fail(405);
  const token = req.headers.get("authorization");
  if (!token?.startsWith("Bearer ")) return fail(401);
  const id = new URL(req.url).searchParams.get("media_id");
  if (!id || !/^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(id)) {
    return fail(400);
  }
  try {
    const url = env("SUPABASE_URL");
    const pub = env("SUPABASE_ANON_KEY");
    // Use the caller's JWT for both Auth and the grant check. Never accept a B2 ID from the caller.
    const user = await verifiedUser(url, token, pub);
    if (!user?.id) return fail(401);
    const media = await json(url + "/rest/v1/rpc/b2_read_media", token, {
      p_media_id: id,
    }, pub);
    if (media.ok !== true) return fail(404);
    if (
      media.bucket_id !== "duodle-media" || !media.file_id ||
      !Number.isInteger(media.byte_size) || media.byte_size < 5 ||
      media.byte_size > 50000000
    ) return fail(502);
    const b2 = await authorizeB2();
    const target = new URL("/b2api/v3/b2_download_file_by_id", b2.downloadUrl);
    target.searchParams.set("fileId", media.file_id);
    const response = await fetch(target, {
      headers: { Authorization: b2.token },
      redirect: "error",
      signal: AbortSignal.timeout(95000),
    });
    if (
      response.status !== 200 ||
      response.headers.get("x-bz-file-id") !== media.file_id ||
      Number(response.headers.get("content-length")) !== media.byte_size
    ) {
      await response.body?.cancel();
      return fail(502);
    }
    const bytes = await response.arrayBuffer();
    if (
      bytes.byteLength !== media.byte_size ||
      await digest("SHA-1", bytes) !== media.sha1
    ) return fail(502);
    return new Response(bytes, {
      headers: {
        "Content-Type": "application/octet-stream",
        "Cache-Control": "private, no-store",
      },
    });
  } catch {
    return fail(503);
  }
}
