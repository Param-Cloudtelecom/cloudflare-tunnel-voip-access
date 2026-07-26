# cloudflare-tunnel-voip-access

![License](https://img.shields.io/github/license/Param-Cloudtelecom/cloudflare-tunnel-voip-access) ![Top Language](https://img.shields.io/github/languages/top/Param-Cloudtelecom/cloudflare-tunnel-voip-access) ![Last Commit](https://img.shields.io/github/last-commit/Param-Cloudtelecom/cloudflare-tunnel-voip-access)


Secure remote access to a Cloud PBX admin UI via a **named Cloudflare
Tunnel** + **Access** (Zero Trust) policy — no inbound port open on the
firewall for the web UI at all, and authentication enforced at Cloudflare's
edge before traffic ever reaches the origin server.

## What a Tunnel does and doesn't solve

This is a narrow tool for a narrow problem, and knowing the boundary
matters:

- **Solves**: getting the admin web UI (and any other HTTP/HTTPS-only
  service, like the automation API from
  [`freeswitch-cloud-pbx`](https://github.com/Param-Cloudtelecom/freeswitch-cloud-pbx))
  off the public internet's port-scan surface entirely — `cloudflared`
  makes an outbound-only connection to Cloudflare, so there's no listening
  public port for the web UI on the origin server at all.
- **Doesn't solve**: SIP/RTP access. Cloudflare Tunnel proxies HTTP/HTTPS
  (and TCP for WARP-enrolled private network clients), not arbitrary
  public UDP — SIP signaling and RTP media still need direct, firewalled
  port exposure (see
  [`fortinet-voip-firewall`](https://github.com/Param-Cloudtelecom/fortinet-voip-firewall)
  for how I'd handle that side).

```
                    HTTPS (admin UI)              SIP/RTP (calls)
 Internet ──► Cloudflare edge ──► cloudflared ──► origin:443    origin:5061/udp+tcp
                      │              (outbound-                  + 16384-16584/udp
                      ▼               only conn)                  (direct, firewalled -
              Access policy:                                       see fortinet-voip-firewall)
              auth + MFA required
              before reaching
              cloudflared at all
```

## Files

- [`config.yml`](config.yml) — `cloudflared` ingress rules: routes the
  admin UI hostname to the local HTTPS port, and a separate hostname for
  the automation API gated behind Access.
- [`setup.sh`](setup.sh) — installs `cloudflared`, authenticates, creates a
  named tunnel, routes DNS, and installs it as a persistent system service
  (survives reboots — unlike a throwaway Quick Tunnel).
- [`access_policy.json`](access_policy.json) — example Cloudflare Access
  policy: only a specific email domain, with MFA required, can reach the
  admin hostname at all — enforced before the request ever reaches
  `cloudflared`, let alone the PBX itself.

## Setup

```bash
sudo bash setup.sh example.com pbx-admin-tunnel
# follow the browser auth prompt, then:
sudo cp config.yml /etc/cloudflared/config.yml
# edit config.yml with the tunnel UUID printed by setup.sh
sudo systemctl restart cloudflared
```

Then apply `access_policy.json`'s equivalent policy via the Cloudflare
Zero Trust dashboard (or Terraform's `cloudflare_access_application`/
`cloudflare_access_policy` resources, for anything beyond a one-off setup).

## Named tunnel vs. Quick Tunnel

A Quick Tunnel (`cloudflared tunnel --url ...` with no prior setup) is
genuinely useful for a five-minute test — it needs zero account
configuration and gives an instant public HTTPS URL. It's not appropriate
for anything ongoing: the hostname is random and changes every time the
tunnel process restarts. This repo is the difference between "let me
quickly show someone a demo" and "this is how the admin team actually
reaches this system every day."
