import { upload } from "./gateway.ts";

const id = "00000000-0000-8000-a000-000000000001";
const key = "alice/" + id + ".enc";
const body = new Uint8Array([75, 80, 71, 70, 1, 2, 3]);
const request = () =>
  new Request("https://test/b2-upload?media_id=" + id, {
    method: "POST",
    body,
    headers: {
      Authorization: "Bearer test",
      "Content-Length": String(body.length),
    },
  });

function check(value: unknown) {
  if (!value) throw Error("Unexpected B2 gateway result");
}

Deno.test("B2 receipt, reconciliation and replay use one upload", async () => {
  const original = globalThis.fetch;
  const vars = [
    "SUPABASE_URL",
    "SUPABASE_ANON_KEY",
    "SUPABASE_SERVICE_ROLE_KEY",
    "B2_BUCKET_ID",
    "B2_KEY_ID",
    "B2_APPLICATION_KEY",
  ];
  const before = vars.map((name) => Deno.env.get(name));
  let writes = 0, records = 0, mode = "fresh";
  let receipt: Record<string, unknown> = {};
  try {
    for (const name of vars) {
      Deno.env.set(
        name,
        name === "SUPABASE_URL" ? "https://example.invalid" : "test",
      );
    }
    globalThis.fetch = async (input, init) => {
      const endpoint = String(input).split("/").pop();
      switch (endpoint) {
        case "user":
          return Response.json({ id: "alice" });
        case "b2_upload_target":
          return Response.json(
            mode === "fresh"
              ? { ok: true, byte_size: body.length }
              : { ok: false, error: "UPLOAD_ALREADY_CLAIMED" },
          );
        case "b2_upload_lease": {
          const p = JSON.parse(String(init?.body));
          check(p.p_actor === "alice" && p.p_media_id === id);
          return Response.json({
            ok: true,
            object_key: key,
            reconcile: mode === "resume" || mode === "invalid",
            recorded: mode === "recorded",
          });
        }
        case "b2_authorize_account":
          return Response.json({
            authorizationToken: "b2",
            apiInfo: { storageApi: { apiUrl: "https://test" } },
          });
        case "b2_get_upload_url":
          return Response.json({
            bucketId: "test",
            uploadUrl: "https://test/write",
            authorizationToken: "upload",
          });
        case "write": {
          writes++;
          const headers = new Headers(init?.headers);
          check(headers.get("Authorization") === "upload");
          check(headers.get("X-Bz-File-Name") === key);
          check(
            new Uint8Array(await new Response(init?.body).arrayBuffer())
              .join() === body.join(),
          );
          receipt = {
            fileName: key,
            bucketId: "test",
            fileId: "version",
            contentLength: body.length,
            contentSha1: headers.get("X-Bz-Content-Sha1"),
            fileInfo: { sha256: headers.get("X-Bz-Info-sha256") },
          };
          return Response.json(receipt);
        }
        case "b2_list_file_names":
          return Response.json({
            files: [
              mode === "invalid" ? { ...receipt, contentLength: 0 } : receipt,
            ],
          });
        case "b2_record_upload":
          if (mode === "fresh") throw Error("lost response");
          records++;
          return Response.json({ ok: true });
        default:
          throw Error("Unknown endpoint");
      }
    };
    check((await upload(request())).status === 503);
    mode = "invalid";
    check((await upload(request())).status === 502);
    mode = "resume";
    check((await upload(request())).status === 200);
    mode = "recorded";
    check((await upload(request())).status === 200);
    check(writes === 1 && records === 1);
  } finally {
    globalThis.fetch = original;
    vars.forEach((name, i) => {
      const old = before[i];
      if (old === undefined) Deno.env.delete(name);
      else Deno.env.set(name, old);
    });
  }
});
