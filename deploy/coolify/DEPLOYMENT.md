# Coolify deployment (this fork)

This fork carries the upstream Dograh stack plus a few sandbox-specific changes.

## What runs

Coolify application `dograh` (uuid `nu5ytc8d1h4vqid2ajwkmtmf`), project `Dograh`,
environment `production`, server `dev-dmytro` (10.11.12.15).

Compose file: `deploy/hostinger/docker-compose.yaml` — upstream's own variant for
platforms that already run a managed Traefik (see `deploy/hostinger/README.md`).
The differences against upstream are listed below.

    postgres  pgvector/pgvector:pg17   (internal network only)
    redis     redis:7                   (internal network only)
    minio     dograhai/minio:2026.09.22 (internal network only)
    coturn    coturn/coturn:4.8.0       (publishes the TURN ports — UDP cannot be proxied)
    api       dograhai/dograh-api:1.51.0   expose 8000
    ui        dograhai/dograh-ui:1.51.0    expose 3010
    asterisk  built from deploy/asterisk  (SIP 5070/udp, RTP 20000-20019, LAN only)

## Changes against upstream

1. `expose:` for api/ui/minio — the upstream canonical compose declares the same
   ports; without them the platform cannot infer the backend port for the router.
2. `deploy/coolify/DEPLOYMENT.md` (this file).
3. api/ui pinned by digest; memory/CPU limits and log rotation per service.
4. `ENABLE_SIGNUP` defaults to `false`; telemetry is hard-coded off.
5. MinIO CORS limited to `PUBLIC_HOST`.
6. coturn: private peers denied, no TCP relay, quotas.

## Environment (the `.env` equivalent, kept in Infisical `/dograh`)

    PUBLIC_HOST=dograh.idstar.de
    TRAEFIK_NETWORK=coolify
    TRAEFIK_ENTRYPOINT=https
    TRAEFIK_CERTRESOLVER=letsencrypt
    TURN_HOST=78.94.156.46
    TURN_SECRET / OSS_JWT_SECRET / POSTGRES_PASSWORD / REDIS_PASSWORD /
    MINIO_ROOT_USER / MINIO_ROOT_PASSWORD   (Infisical /dograh)
    FORCE_TURN_RELAY=false
    ENABLE_SIGNUP=true      (only while creating an account; default false)

## Asterisk

Set in Coolify: `ASTERISK_ARI_PASSWORD`, `ASTERISK_SOFTPHONE_PASSWORD`. Without
them the container idles and the rest of the stack runs normally.

1. Redeploy. The first build compiles Asterisk (2 parallel jobs).
2. Dograh UI, `/telephony-configurations`, add Asterisk ARI:
   endpoint `http://asterisk:8088`, user `dograh`, password as above,
   WebSocket client name `dograh`.
3. Copy the generated Stasis app name into `ASTERISK_STASIS_APP`, redeploy.
4. In that configuration add phone number `8000` and assign an inbound workflow.
5. Softphone: server `10.11.12.15:5070`, user `softphone`, call `8000`.

Set your own LLM/STT/TTS keys first: without them Dograh uses its hosted
models at `services.dograh.com`.

## Verification

    https://<host>/api/v1/health  -> 200 {"status":"ok","version":"1.51.0",...}

## Remaining step: DNS

The hostname needs a Cloudflare DNS record (proxied) pointing at the idstar.de
origin. Without it the Cloudflare edge answers 404 with an empty body, while the
origin itself serves the app correctly.
