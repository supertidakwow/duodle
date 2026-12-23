// B2 credentials and bucket-wide upload tokens never leave the gateway.
export function env(key: string) {
  const value = Deno.env.get(key);
  if (!value) throw Error("missing configuration");
  return value;
}

async function request(
  url: string,
  authorization: string,
  data?: unknown,
  apiKey?: string,
) {
  return await fetch(url, {
    method: data ? "POST" : "GET",
    redirect: "error",
    signal: AbortSignal.timeout(12000),
    headers: {
      Authorization: authorization,
      "Content-Type": "application/json",
      ...(apiKey ? { apikey: apiKey } : {}),
    },
    body: data ? JSON.stringify(data) : undefined,
  });
}

export async function json(...args: Parameters<typeof request>) {
  const response = await request(...args);
  if (!response.ok) throw Error("upstream failure");
  return await response.json();
}

export async function verifiedUser(url: string, token: string, pub: string) {
  const user = await request(url + "/auth/v1/user", token, undefined, pub);
  if ([401, 403].includes(user.status)) return null;
  if (!user.ok) throw Error("auth unavailable");
  return await user.json();
}

export async function digest(alg: string, bytes: ArrayBuffer) {
  return Array.from(
    new Uint8Array(await crypto.subtle.digest(alg, bytes)),
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
}

export async function authorizeB2() {
  const bucketId = env("B2_BUCKET_ID");
  const auth = await json(
    "https://api.backblazeb2.com/b2api/v3/b2_authorize_account",
    "Basic " + btoa(env("B2_KEY_ID") + ":" + env("B2_APPLICATION_KEY")),
  );
  const storage = auth.apiInfo.storageApi;
  return {
    bucketId,
    api: storage.apiUrl + "/b2api/v3/",
    downloadUrl: storage.downloadUrl,
    token: auth.authorizationToken as string,
  };
}

export async function deleteVersion(
  b2: Awaited<ReturnType<typeof authorizeB2>>,
  fileName: string,
  fileId: string,
) {
  const response = await request(b2.api + "b2_delete_file_version", b2.token, {
    fileName,
    fileId,
  });
  const result = await response.json();
  // Retry after B2 deleted this version but the database confirmation failed.
  if (
    !response.ok && [400, 404].includes(response.status) &&
    result.code === "file_not_present"
  ) return;
  if (
    !response.ok || result.fileId !== fileId || result.fileName !== fileName
  ) {
    throw Error("B2 deletion not confirmed");
  }
}
