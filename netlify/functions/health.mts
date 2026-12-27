export default async () =>
  new Response(
    JSON.stringify({
      ok: true,
      service: "JEBA Digital ZONE",
      time: new Date().toISOString(),
    }),
    { headers: { "content-type": "application/json" } },
  );
