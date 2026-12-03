# Competitor Price Watch

**Self-hosted competitor price monitoring with instant phone alerts, deployed on a private cloud VM.**

When a competitor changes the price or stock status of a product, the seller gets a push
notification on their phone within seconds, together with a before/after diff and a price
history graph.

CSYE 6225 Network Structure & Cloud Computing, Optional Project (Option 1: deploy an open-source application).

<p align="center">
  <img src="docs/images/phone-alerts.png" alt="Price change alerts in the ntfy app on an iPhone" width="320">
</p>
<p align="center"><em>Alerts from the live deployment on an iPhone: the competitor dropped the price from
$89.99 to $67.00 (10:33), then restored it (10:34). Each alert arrived within seconds of the change.</em></p>

---

## Business goal and target users

| | |
|---|---|
| **Target users** | Small and mid-sized online sellers (Shopify / Amazon / independent stores) who compete on price with a handful of known rivals. |
| **Problem** | Checking competitor product pages by hand every day is slow, easy to forget, and reactions come late. Paid price-intelligence SaaS tools cost from tens to hundreds of dollars a month and require handing over the list of competitors you track. |
| **Goal** | Detect competitor price drops and restocks automatically, and alert the seller immediately so they can react the same day. |
| **Value** | No per-seat SaaS fee; the watch list, price history and alerts stay on infrastructure the business controls; runs on a single small VM. |

## How it works

```mermaid
flowchart LR
    subgraph VM["Pextra private cloud VM (Debian 13 + Docker)"]
        CD["changedetection.io<br/>scheduler + diff engine"]
        SHOP["fake-shop (nginx)<br/>simulated competitor page"]
        NTFY["ntfy<br/>push server"]
        VOL[("volume<br/>/datastore")]
        T1["cloudflared<br/>tunnel-app"]
        T2["cloudflared<br/>tunnel-ntfy"]
        T3["cloudflared<br/>tunnel-shop"]
        CD -- "1. fetch every minute" --> SHOP
        CD -- "2. store snapshot" --> VOL
        CD -- "3. price changed: notify" --> NTFY
        T1 --> CD
        T2 --> NTFY
        T3 --> SHOP
    end
    Seller["Seller's browser"] -- HTTPS --> T1
    Phone["Seller's phone<br/>(ntfy app)"] -- HTTPS --> T2
    Real["Real competitor sites"] -. "same flow" .- CD
```

1. **changedetection.io** fetches each watched product page on a schedule.
2. It reads the price and availability from the page's **schema.org `Product` data**
   (the structured data real stores publish for search engines), and stores every version.
3. When the price or stock changes, it sends a notification through **ntfy**, which pushes
   it to the seller's phone.
4. **Cloudflare Quick Tunnels** give each service a public HTTPS URL without opening any
   inbound port on the VM.

A **simulated competitor page** (`fake-shop/`) makes the demo deterministic: its price is
changed live with one command, so the demo does not depend on a real store happening to
change its price. Real product pages work the same way.

## Components

| Service | Image (pinned) | Role | License |
|---|---|---|---|
| changedetection | `ghcr.io/dgtlmoon/changedetection.io:0.71.1` | Scheduling, fetching, diffing, price/restock detection | Apache-2.0 |
| ntfy | `binwiederhier/ntfy:v2.38.3` | Push notification server | Apache-2.0 / GPL-2.0 |
| fake-shop | `nginx:1.30-alpine` | Simulated competitor product page | BSD-2-Clause |
| tunnel-* | `cloudflare/cloudflared:2026.12.0` | Public HTTPS entry points | Apache-2.0 |

No database server is needed: changedetection.io stores watches and history as files in a
Docker volume, and ntfy keeps a small SQLite cache.

## Deployment environment

- **Cloud:** Northeastern University Pextra CloudEnvironment (private cloud)
- **VM:** Debian 13 (trixie), 4 vCPU, 8 GB RAM, 30 GB disk
- **Access:** NEU VPN → SSH bastion `pextra1.coe.neu.edu` → VM (SSH `ProxyJump`)

## Reproduce the deployment

### 0. SSH access (on your computer)

Connect to the NEU VPN, then add the following to `~/.ssh/config` (replace the placeholders):

```
Host neu-bastion
    HostName pextra1.coe.neu.edu
    User bastion
    IdentityFile ~/.ssh/<private_key>

Host pextra
    HostName <vm_ip>
    User <username>
    ProxyJump neu-bastion
    IdentityFile ~/.ssh/<private_key>
```

```bash
ssh pextra
```

### 1. Prepare the VM (once)

```bash
git clone https://github.com/<your-account>/competitor-price-watch.git
cd competitor-price-watch
./scripts/setup-vm.sh        # fixes missing DNS if needed, installs Docker + Compose
exit                         # log back in so the docker group applies
```

### 2. Configure and start the internal services

```bash
ssh pextra
cd competitor-price-watch
cp .env.example .env
sed -i "s/price-alerts-change-me/price-alerts-$(openssl rand -hex 5)/" .env   # random topic
docker compose up -d
docker compose ps
```

At this point nothing is reachable from outside the VM: every port is bound to `127.0.0.1`.

### 3. Set the admin password (before going public)

Open an SSH port forward from your computer:

```bash
ssh -N -L 5000:127.0.0.1:5000 pextra
```

Browse to <http://localhost:5000/settings>, set a **password** under *General*, and save.

### 4. Create the competitor watch

```bash
./scripts/seed-watch.sh
```

This removes the two example watches of a fresh install and adds the competitor product
page, checked every minute, with notifications sent to your ntfy topic.

### 5. Go public

```bash
docker compose --profile public up -d
./scripts/tunnel-urls.sh
```

`tunnel-urls.sh` prints the three public URLs and writes the ntfy URL into `.env`.

### 6. Subscribe on the phone

1. Install the **ntfy** app (Android / iOS).
2. Add a subscription: topic = the `NTFY_TOPIC` from `.env`, enable *Use another server*,
   and enter the **ntfy** URL printed by `tunnel-urls.sh`.
3. Allow notifications (Android: also allow running in the background).

### 7. Try it

```bash
./scripts/set-price.sh 67.00   # competitor drops the price
./scripts/recheck.sh           # check now instead of waiting up to a minute
```

The phone shows *Competitor price change*, and the dashboard shows the diff and price history.
Restore with `./scripts/set-price.sh 89.99`.

See [docs/DEMO.md](docs/DEMO.md) for the full in-class demo script.

## Security design

| Decision | Reason |
|---|---|
| All ports bound to `127.0.0.1` | The services are not exposed on the VM's network at all; the only ways in are SSH (through the bastion) and the tunnels. |
| Admin password set **before** starting the tunnels | `ALLOW_IANA_RESTRICTED_ADDRESSES=true` lets changedetection.io fetch the private `fake-shop` container. Without a password, anyone with the public URL could make the VM fetch internal campus addresses (**SSRF**). |
| Tunnels instead of inbound ports | cloudflared makes outbound connections only; no firewall change or public IP is needed on the campus network. |
| Random ntfy topic, kept in git-ignored `.env` | ntfy topics act as shared secrets; the topic never appears in the repository. |
| API key read from the container at run time | Helper scripts never store the changedetection.io API key on disk. |
| Pinned image versions | Re-deploying gives the same versions that were tested. |
| `NTFY_UPSTREAM_BASE_URL=https://ntfy.sh` | iOS can only wake apps through Apple Push; ntfy.sh relays a "new message" poll request. Message content stays on this server. |

## Operations

**Status and logs**

```bash
docker compose --profile public ps
docker compose logs -f changedetection
```

**Backup and restore** (watches, history and settings live in the `changedetection-data` volume)

```bash
mkdir -p backups
docker compose stop changedetection
docker run --rm -v competitor-price-watch_changedetection-data:/data -v "$PWD/backups":/backup \
  alpine tar czf /backup/changedetection-$(date +%F).tar.gz -C /data .
docker compose start changedetection

# restore
docker compose stop changedetection
docker run --rm -v competitor-price-watch_changedetection-data:/data -v "$PWD/backups":/backup \
  alpine sh -c "rm -rf /data/* && tar xzf /backup/changedetection-YYYY-MM-DD.tar.gz -C /data"
docker compose start changedetection
```

**Upgrade:** change the image tag in `docker-compose.yml`, then `docker compose pull && docker compose up -d`.

**Restart behaviour:** every service uses `restart: unless-stopped` and Docker starts on boot,
so the stack comes back after a VM reboot. Quick Tunnel URLs change after a restart; run
`./scripts/tunnel-urls.sh` again.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `apt` or `docker pull` fails with *Temporary failure in name resolution* | The VM has no DNS server configured; `./scripts/setup-vm.sh` adds one. |
| Tunnel logs show `failed to dial to edge with quic` | Outbound UDP is blocked; the tunnels already use `--protocol http2` (TCP). |
| `ssh pextra` times out | Connect to the NEU VPN first; the VM is only reachable through the bastion. |
| Phone gets no alerts | Check the server URL in the app matches the current ntfy URL (`./scripts/tunnel-urls.sh`), and that notifications are allowed. |
| A real shop's page shows no price | The shop renders prices with JavaScript; add the optional Chrome fetcher (see below). |

## Limitations and future work

- **Stable URLs:** Quick Tunnels are anonymous and change on restart. A named Cloudflare
  Tunnel with a custom domain would give permanent addresses.
- **JavaScript-heavy shops:** add the `sockpuppetbrowser` Chrome container from the
  upstream compose file and set `PLAYWRIGHT_DRIVER_URL`.
- **ntfy access control:** enable ntfy user accounts (`NTFY_AUTH_DEFAULT_ACCESS=deny-all`)
  instead of relying on a secret topic name.
- **Multi-competitor dashboards:** group watches with tags per product line.

## Project structure

```
.
├── docker-compose.yml      # all services; tunnels under the "public" profile
├── .env.example            # NTFY_TOPIC, NTFY_BASE_URL (copy to .env)
├── fake-shop/index.html    # simulated competitor product page (schema.org Product data)
├── scripts/
│   ├── setup-vm.sh         # DNS check + Docker install
│   ├── seed-watch.sh       # create the competitor watch via the REST API
│   ├── set-price.sh        # change the simulated competitor's price / stock
│   ├── recheck.sh          # trigger an immediate re-check
│   ├── tunnel-urls.sh      # print public URLs, sync NTFY_BASE_URL
│   └── _api.sh             # shared API helpers
└── docs/
    ├── DEMO.md             # in-class demo script
    └── images/             # screenshots used in this README
```

## License

This repository (configuration, scripts, demo page and documentation) is released under the
[MIT License](LICENSE). The deployed applications keep their own licenses, listed in
[Components](#components).
