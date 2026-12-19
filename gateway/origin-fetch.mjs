const audiences = new Map([
  ["seismik-api-331950364408.us-east1.run.app", "https://seismik-api-izkzxyaukq-ue.a.run.app"],
  ["internal.api.seismik.org", "https://seismik-api-izkzxyaukq-ue.a.run.app"],
  ["seismik-web-331950364408.us-east1.run.app", "https://seismik-web-izkzxyaukq-ue.a.run.app"],
  ["seismik-waves-izkzxyaukq-ue.a.run.app", "https://seismik-waves-izkzxyaukq-ue.a.run.app"],
]);
const metadata = "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/identity";

export function authenticatedOriginFetch(fetchImpl = fetch, now = Date.now) {
  const credentials = new Map();

  async function getToken(audience) {
    const existing = credentials.get(audience);
    if (existing && existing.until > now()) return existing.promise;
    const request = new URL(metadata);
    request.searchParams.set("audience", audience);
    const entry = { until: now() + 45 * 60 * 1000 };
    entry.promise = (async () => {
      const response = await fetchImpl(request, {
        headers: { "Metadata-Flavor": "Google" }, redirect: "error", signal: AbortSignal.timeout(3000),
      });
      if (!response.ok) throw new Error("Cloud Run identity unavailable");
      const token = (await response.text()).trim();
      if (!/^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(token)) {
        throw new Error("Cloud Run identity response invalid");
      }
      return token;
    })();
    credentials.set(audience, entry);
    try {
      return await entry.promise;
    } catch (error) {
      if (credentials.get(audience) === entry) credentials.delete(audience);
      throw error;
    }
  }

  return async (input, init) => {
    const url = new URL(input instanceof Request ? input.url : input);
    const audience = url.protocol === "https:" && !url.port && audiences.get(url.hostname);
    if (!audience) return fetchImpl(input, init);
    const headers = new Headers(init?.headers ?? (input instanceof Request ? input.headers : undefined));
    headers.set("X-Serverless-Authorization", "Bearer " + await getToken(audience));
    return fetchImpl(input, { ...init, headers, redirect: "manual" });
  };
}

export const originFetch = authenticatedOriginFetch();

