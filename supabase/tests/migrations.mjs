import { PGlite } from "@electric-sql/pglite";
import { pgcrypto } from "@electric-sql/pglite/contrib/pgcrypto";
import fs from "node:fs";
import assert from "node:assert/strict";
const db = new PGlite({ extensions: { pgcrypto } });
const [a, b, c, r, m] = [1, 2, 3, 4, 5].map((n) =>
  "00000000-0000-0000-0000-00000000000" + n
);
try {
  await db.exec(`
create role anon; create role authenticated; create role service_role bypassrls;
create schema auth;create schema storage;
create function auth.uid() returns uuid language sql stable as $$ select current_setting('app.uid')::uuid $$;
grant usage on schema auth,storage to authenticated;
create table auth.users(id uuid primary key);
create table auth.sessions(id uuid,user_id uuid,created_at timestamptz default now());
create table storage.buckets(id text, public boolean, file_size_limit bigint, allowed_mime_types text[]);

create table storage.objects(bucket_id text,name text,metadata jsonb);
create function storage.foldername(text) returns text[] language sql as $$ select string_to_array($1,'/') $$;
`);
  if (process.argv.includes("--legacy")) {
    await db.exec(`insert into storage.buckets
      select unnest(array['duodle-personal','duodle-shared']), false,
        2097152, array['application/octet-stream'];`);
  }
  const dir = "supabase/migrations/";
  for (
    const name of fs.readdirSync(dir).filter((n) => n.endsWith(".sql")).sort()
  ) {
    console.log(name);
    const sql = fs.readFileSync(dir + name, "utf8");
    if (
      process.argv.includes("--legacy") &&
      /_(e2ee_revision|b2_gateway)\.sql$/.test(name)
    ) {
      // A failed migration must leave the legacy fixture intact.
      await db.exec(
        "insert into storage.objects values ('duodle-shared','fixture','{}')",
      );
      await assert.rejects(
        db.exec(sql),
        /Migrate existing media|Media not empty/,
      );
      await db.exec("rollback");
      assert.equal(
        (await db.query("select name from storage.objects")).rows[0].name,
        "fixture",
      );
      await db.exec("delete from storage.objects where name='fixture'");
    }
    await db.exec(sql);
  }
  const policies = await db.query(`select policyname from pg_policies
    where schemaname='storage' and tablename='objects'`);
  assert.deepEqual(policies.rows, [{
    policyname: "duodle_b2_no_supabase_storage",
  }]);
  await db.exec(`insert into auth.users values ('${a}'),('${b}'),('${c}');
insert into couples(id,status) values ('${r}','active');
insert into couple_members(couple_id,user_id,slot) values ('${r}','${a}',1), ('${r}','${b}',2);
set role authenticated;`);
  const pk = fs.readFileSync("packages/krippqc/tests/vectors/public.kpgp")
    .toString(
      "base64",
    );
  const env = fs.readFileSync("packages/krippqc/tests/vectors/key.kpge")
    .toString(
      "base64",
    );
  for (const id of [b, a]) {
    await db.exec("set app.uid='" + id + "'");
    await db.query("insert into room_public_keys values($1,$2,$3)", [
      r,
      id,
      pk,
    ]);
  }
  async function rpc(name, params) {
    const result = (await db.query(
      "select public." + name + "(" + params.map((_, i) =>
        "$" + (i + 1)
      ).join(",") + ") as result",
      params,
    )).rows[0].result;
    console.log(name, result.ok, result.error ?? result.status);
    return result;
  }
  const sha = "a".repeat(64);
  const reserve = () =>
    rpc("reserve_media", [m, "shared", "memory", 92, {
      format: "KPGF1",
      sha256: sha,
    }, r]);
  assert.equal(
    (await rpc("reserve_media", [m, "private", "avatar", 92, {}, null])).error,
    "INVALID_SCOPE",
  );
  assert.equal(
    (await rpc("reserve_media", [m, "shared", "memory", 92, {}, r])).error,
    "INVALID_MEDIA",
  );
  assert.equal((await db.query("select * from media_objects")).rows.length, 0);
  assert.equal((await reserve()).status, "pending");
  assert.equal((await reserve()).status, "pending");
  assert.equal(
    (await rpc("attach_memory_envelopes", [m, b, env, env])).ok,
    true,
  );
  assert.equal((await rpc("finalize_media", [m])).ok, false);
  const lease = () => rpc("b2_upload_lease", [m, a, 92, "b".repeat(40), sha]);
  await assert.rejects(lease());
  await assert.rejects(rpc("b2_begin_account_deletion", [a, a]));
  await assert.rejects(rpc("b2_begin_delete", [m, a]));
  await db.exec("set role service_role");
  assert.equal((await lease()).ok, true);
  assert.equal((await lease()).ok, false);
  assert.equal(
    (await rpc("b2_begin_account_deletion", [a, a])).error,
    "UPLOAD_RECONCILIATION_REQUIRED",
  );
  assert.equal(
    (await rpc("b2_begin_delete", [m, a])).error,
    "UPLOAD_RECONCILIATION_REQUIRED",
  );
  await db.exec(
    "reset role;update media_objects set b2_upload_started_at=now()-interval '10 minutes';set role service_role",
  );
  assert.equal((await lease()).reconcile, true);
  assert.equal(
    (await rpc("b2_record_upload", [m, a, "testfile", 92, "b".repeat(40)])).ok,
    true,
  );
  assert.equal((await lease()).recorded, true);
  await db.exec("set role authenticated");
  assert.equal((await rpc("finalize_media", [m])).status, "ready");
  assert.equal((await reserve()).status, "ready");
  for (const id of [a, b, c]) {
    await db.exec("set app.uid='" + id + "'");
    assert.equal((await rpc("b2_read_media", [m])).ok, id !== c);
    assert.equal(
      (await db.query("select * from public.media_key_envelopes")).rows.length,
      id === c ? 0 : 1,
    );
  }
  // Revocation must also hide metadata from an otherwise active member.
  await db.exec(`reset role; delete from media_access_grants;
  insert into auth.sessions(id,user_id) values ('${a}','${a}');
  set role authenticated; set app.uid='${b}'`);
  assert.equal((await rpc("b2_read_media", [m])).ok, false);
  for (const table of ["media_objects", "media_key_envelopes"]) {
    assert.equal((await db.query("select * from " + table)).rows.length, 0);
  }
  await db.exec("set role service_role");
  assert.equal(
    (await rpc("begin_account_deletion", [a, a])).error,
    "B2_DELETE_REQUIRED",
  );
  assert.equal(
    (await rpc("begin_media_deletion", [a, m])).error,
    "B2_DELETE_REQUIRED",
  );
  await db.exec("reset role");
  assert.equal(
    (await db.query("select status from couples")).rows[0].status,
    "active",
  );
  assert.equal(
    (await db.query("select status from media_objects")).rows[0].status,
    "ready",
  );
  // live_locations: opt-in RLS, PostgREST upsert, server updated_at, and purge-on-couple-end trigger.
  await db.exec(`set role authenticated; set app.uid='${a}'`);
  await assert.rejects(
    db.query(
      "insert into public.live_locations(couple_id,user_id,latitude,longitude) values($1,$2,95,106.8)",
      [r, a],
    ),
  );
  const inserted = (await db.query(
    `insert into public.live_locations(couple_id,user_id,latitude,longitude,accuracy_meters,heading,speed_mps,is_sharing,updated_at)
     values($1,$2,-6.175392,106.827153,12.5,90.0,1.2,true,'2020-01-01T00:00:00Z')
     returning updated_at`,
    [r, a],
  )).rows[0];
  assert.ok(
    new Date(inserted.updated_at).getTime() >
      new Date("2025-01-01T00:00:00Z").getTime(),
  );
  // PostgREST merge-duplicates includes PK columns in DO UPDATE SET.
  const upserted = (await db.query(
    `insert into public.live_locations(couple_id,user_id,latitude,longitude,accuracy_meters,heading,speed_mps,is_sharing,updated_at)
     values($1,$2,-6.180000,106.830000,8.0,180.0,0.5,true,'2020-01-01T00:00:00Z')
     on conflict (couple_id,user_id) do update set
       couple_id = excluded.couple_id,
       user_id = excluded.user_id,
       latitude = excluded.latitude,
       longitude = excluded.longitude,
       accuracy_meters = excluded.accuracy_meters,
       heading = excluded.heading,
       speed_mps = excluded.speed_mps,
       is_sharing = excluded.is_sharing,
       updated_at = excluded.updated_at
     returning latitude, longitude, updated_at`,
    [r, a],
  )).rows[0];
  assert.equal(upserted.latitude, -6.18);
  assert.equal(upserted.longitude, 106.83);
  assert.ok(
    new Date(upserted.updated_at).getTime() >
      new Date("2025-01-01T00:00:00Z").getTime(),
  );
  await db.exec(`set app.uid='${b}'`);
  assert.equal(
    (await db.query("select * from public.live_locations")).rows.length,
    1,
  );
  assert.equal(
    (await db.query(
      "update public.live_locations set latitude=0 where user_id=$1 returning user_id",
      [a],
    )).rows.length,
    0,
  );
  assert.equal(
    (await db.query(
      "delete from public.live_locations where user_id=$1 returning user_id",
      [a],
    )).rows.length,
    0,
  );
  await db.exec(`set app.uid='${c}'`);
  assert.equal(
    (await db.query("select * from public.live_locations")).rows.length,
    0,
  );
  await db.exec(`set app.uid='${a}'`);
  await db.query(
    "update public.live_locations set is_sharing=false where couple_id=$1 and user_id=$2",
    [r, a],
  );
  assert.equal(
    (await db.query("select * from public.live_locations")).rows.length,
    1,
  );
  await db.exec(`set app.uid='${b}'`);
  assert.equal(
    (await db.query("select * from public.live_locations")).rows.length,
    0,
  );
  await db.exec(`set app.uid='${a}'`);
  assert.equal(
    (await db.query(
      "delete from public.live_locations where couple_id=$1 and user_id=$2 returning user_id",
      [r, a],
    )).rows.length,
    1,
  );
  await db.query(
    `insert into public.live_locations(couple_id,user_id,latitude,longitude,is_sharing)
     values($1,$2,-6.175392,106.827153,true)`,
    [r, a],
  );
  await db.exec("set role service_role");
  assert.equal((await rpc("b2_begin_delete", [m, b])).ok, false);
  assert.equal(
    (await rpc("b2_begin_account_deletion", [a, b])).error,
    "REAUTH_REQUIRED",
  );
  assert.equal((await rpc("b2_begin_account_deletion", [a, a])).ok, true);
  await db.exec("reset role");
  assert.equal(
    (await db.query("select * from public.live_locations")).rows.length,
    0,
  );
  await db.exec("set role service_role");
  assert.equal((await rpc("account_deletion_batch", [a])).items[0].media_id, m);
  assert.equal(
    (await rpc("check_account_deletion", [a])).error,
    "MEDIA_REMAINING",
  );
  assert.equal((await rpc("b2_begin_delete", [m, a])).file_id, "testfile");
  assert.equal((await rpc("b2_confirm_delete", [m, a, "wrong"])).ok, false);
  assert.equal((await rpc("b2_confirm_delete", [m, a, "testfile"])).ok, true);
  assert.equal((await rpc("b2_begin_delete", [m, a])).already_deleted, true);
  assert.equal((await rpc("account_deletion_batch", [a])).items.length, 0);
  assert.equal((await rpc("check_account_deletion", [a])).ok, true);
  console.log("PASS");
} catch (e) {
  console.error(e.message, e.detail, e.where, e.position);
  process.exitCode = 1;
}
await db.close();
