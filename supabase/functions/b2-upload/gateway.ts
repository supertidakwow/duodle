import { authorizeB2, digest, env, json, verifiedUser } from "../_shared/b2.ts";

export async function upload(req: Request): Promise<Response> {
  const fail = (status: number) => Response.json({ ok: false }, { status });
  if (req.method !== "POST") return fail(405);
  const mediaId = new URL(req.url).searchParams.get("media_id");
  const token = req.headers.get("authorization");
  const size = Number(req.headers.get("content-length"));
  if (!token?.startsWith("Bearer ")) return fail(401);
  if (
    !mediaId || !/^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(mediaId) ||
    !Number.isInteger(size) || size < 5 || size > 50000000
  ) return fail(400);
  try {
    const url = env("SUPABASE_URL");
    const pub = env("SUPABASE_ANON_KEY");
    const service = env("SUPABASE_SERVICE_ROLE_KEY");
    const user = await verifiedUser(url, token, pub);
    if (!user?.id) return fail(401);
    const rpc = url + "/rest/v1/rpc/";
    const target = await json(rpc + "b2_upload_target", token, {
      p_media_id: mediaId,
    }, pub);
    if (!target.ok && target.error !== "UPLOAD_ALREADY_CLAIMED") {
      return fail(409);
    }
    if (target.ok && target.byte_size !== size) return fail(400);
    const body = await req.arrayBuffer();
    if (
      body.byteLength !== size ||
      new Uint8Array(body, 0, 5).join(",") !== "75,80,71,70,1"
    ) return fail(400);
    // SHA-1 is required by B2 Native API. SHA-256 binds the reservation.
    const sha1 = await digest("SHA-1", body);
    const sha256 = await digest("SHA-256", body);
    const params = {
      p_media_id: mediaId,
      p_actor: user.id,
      p_size: size,
      p_sha1: sha1,
    };
    const lease = await json(rpc + "b2_upload_lease", "Bearer " + service, {
      ...params,
      p_sha256: sha256,
    }, service);
    if (!lease.ok) return fail(409);
    const done = () => Response.json({ ok: true, media_id: mediaId });
    if (lease.recorded) return done();
    const name = lease.object_key;
    if (name !== user.id + "/" + mediaId + ".enc") return fail(409);
    const { bucketId, api, token: b2Token } = await authorizeB2();
    const b2 = (method: string, args: object) =>
      json(api + method, b2Token, { bucketId, ...args });
    let receipt;
    if (lease.reconcile) {
      const listed = await b2("b2_list_file_names", {
        prefix: name,
        maxFileCount: 1,
      });
      if (!Array.isArray(listed.files)) return fail(502);
      receipt = listed.files[0];
    }
    if (!receipt) {
      const dest = await b2("b2_get_upload_url", {});
      if (dest.bucketId !== bucketId) return fail(502);
      const response = await fetch(dest.uploadUrl, {
        method: "POST",
        redirect: "error",
        signal: AbortSignal.timeout(95000),
        headers: {
          Authorization: dest.authorizationToken,
          "X-Bz-File-Name": name,
          "Content-Type": "application/octet-stream",
          "X-Bz-Content-Sha1": sha1,
          "X-Bz-Info-sha256": sha256,
        },
        body,
      });
      if (!response.ok) return fail(502);
      receipt = await response.json();
    }
    if (
      receipt.bucketId !== bucketId || receipt.fileName !== name ||
      !receipt.fileId ||
      receipt.contentLength !== size || receipt.contentSha1 !== sha1 ||
      receipt.fileInfo?.sha256 !== sha256
    ) return fail(502);
    const saved = await json(rpc + "b2_record_upload", "Bearer " + service, {
      ...params,
      p_file_id: receipt.fileId,
    }, service);
    return saved.ok ? done() : fail(409);
  } catch {
    return fail(503);
  }
}
