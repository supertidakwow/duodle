import assert from "node:assert/strict";
import { download } from "../functions/b2-download/gateway.ts";
import { type Context, removeMedia } from "../functions/_shared/deletion.ts";
import { digest } from "../functions/_shared/b2.ts";

const id = "00000000-0000-8000-a000-000000000001";
const name = "alice/" + id + ".enc";
const bytes = new Uint8Array([75, 80, 71, 70, 1, 2, 3]);

Deno.test("B2 download authorization, ciphertext integrity and exact-version deletion", async () => {
  const original = globalThis.fetch;
  const keys = [
    "SUPABASE_URL",
    "SUPABASE_ANON_KEY",
    "B2_BUCKET_ID",
    "B2_KEY_ID",
    "B2_APPLICATION_KEY",
  ];
  const saved = keys.map((k) => Deno.env.get(k));
  let mode = "denied", b2Calls = 0, confirmations = 0;
  try {
    keys.forEach((k) =>
      Deno.env.set(
        k,
        k === "SUPABASE_URL" ? "https://supabase.invalid" : "test",
      )
    );
    globalThis.fetch = async (input, init) => {
      const url = new URL(String(input));
      const token = new Headers(init?.headers).get("authorization");
      switch (url.pathname.split("/").pop()) {
        case "user":
          return Response.json({ id: "bob" });
        case "b2_read_media":
          assert.equal(token, "Bearer bob");
          assert.deepEqual(JSON.parse(String(init?.body)), { p_media_id: id });
          return Response.json({
            ok: mode !== "denied",
            bucket_id: "duodle-media",
            file_id: "v1",
            byte_size: bytes.length,
            sha1: await digest("SHA-1", bytes.buffer),
          });
        case "b2_authorize_account":
          b2Calls++;
          return Response.json({
            authorizationToken: "b2",
            apiInfo: {
              storageApi: {
                apiUrl: "https://api.invalid",
                downloadUrl: "https://download.invalid",
              },
            },
          });
        case "b2_download_file_by_id":
          assert.equal(token, "b2");
          assert.equal(url.searchParams.get("fileId"), "v1");
          return new Response(
            mode === "corrupt" ? new Uint8Array(bytes.length) : bytes,
            {
              headers: {
                "Content-Length": String(bytes.length),
                "X-Bz-File-Id": mode === "wrong" ? "v2" : "v1",
              },
            },
          );
        case "b2_delete_file_version":
          assert.equal(token, "b2");
          assert.deepEqual(JSON.parse(String(init?.body)), {
            fileName: name,
            fileId: "v1",
          });
          if (mode === "missing") {
            return Response.json({ code: "file_not_present" }, { status: 400 });
          }
          if (mode === "failed") {
            return Response.json({ code: "unauthorized" }, { status: 401 });
          }
          return Response.json({
            fileName: name,
            fileId: mode === "wrong" ? "v2" : "v1",
          });
        default:
          throw Error("Unexpected request");
      }
    };
    const url = "https://test/b2-download?media_id=" + id + "&fileId=untrusted";
    const read = () =>
      download(new Request(url, { headers: { authorization: "Bearer bob" } }));
    assert.equal((await download(new Request(url))).status, 401);
    assert.equal((await read()).status, 404);
    assert.equal(b2Calls, 0);
    mode = "wrong";
    assert.equal((await read()).status, 502);
    mode = "corrupt";
    assert.equal((await read()).status, 502);
    mode = "valid";
    const response = await read();
    assert.equal(response.status, 200);
    assert.deepEqual(new Uint8Array(await response.arrayBuffer()), bytes);
    assert.equal(response.headers.has("x-bz-file-id"), false);

    const ctx = {
      userId: "alice",
      admin: {
        rpc(method: string, args: Record<string, unknown>) {
          assert.equal(args.p_actor, "alice");
          assert.equal(args.p_media_id, id);
          if (method === "b2_begin_delete") {
            return {
              data: {
                ok: true,
                bucket_id: "duodle-media",
                object_key: mode === "path" ? "bob/" + id + ".enc" : name,
                file_id: mode === "pending" ? null : "v1",
              },
            };
          }
          assert.equal(method, "b2_confirm_delete");
          assert.equal(args.p_file_id, mode === "pending" ? null : "v1");
          confirmations++;
          return { data: { ok: true } };
        },
      },
    } as unknown as Context;
    for (mode of ["path", "wrong", "failed"]) {
      await assert.rejects(removeMedia(ctx, id));
    }
    assert.equal(confirmations, 0);
    for (mode of ["valid", "missing", "pending"]) await removeMedia(ctx, id);
    assert.equal(confirmations, 3);
  } finally {
    globalThis.fetch = original;
    keys.forEach((k, i) =>
      saved[i] === undefined ? Deno.env.delete(k) : Deno.env.set(k, saved[i]!)
    );
  }
});
