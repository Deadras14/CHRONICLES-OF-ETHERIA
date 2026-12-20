# CHRONICLES OF ETHERIA — Asia-First Regional Server Architecture (Planning)

- **Date:** 2026-12-20
- **Status:** **PLANNED ONLY — No production regional servers are deployed.**
- **Configuration Template:** `config/regions.example.json`

> [!IMPORTANT]
> Every region listed below is **planned**, not deployed. Client UI must **never** display fake "Online" status or invent IP addresses/endpoints for undeployed regions.

## 1. Planned Launch & Expansion Regions

| Priority | Region ID | Country / Territory | City | Community Role | Status | Endpoint / IP |
|---:|---|---|---|---|---|---|
| 1 | `ph-mnl` | Philippines | Manila | **Initial featured community region** | `planned` | `null` (not deployed) |
| 2 | `sg-sin` | Singapore | Singapore | Primary SEA hub / expansion | `planned` | `null` (not deployed) |
| 3 | `jp-tyo` | Japan | Tokyo | East Asia expansion | `planned` | `null` (not deployed) |
| 4 | `kr-sel` | South Korea | Seoul | East Asia expansion | `planned` | `null` (not deployed) |
| 5 | `hk-hkg` | Hong Kong | Hong Kong | Greater China / East Asia bridge | `planned` | `null` (not deployed) |
| 6 | `th-bkk` | Thailand | Bangkok | SEA expansion | `planned` | `null` (not deployed) |
| 7 | `id-jkt` | Indonesia | Jakarta | SEA expansion | `planned` | `null` (not deployed) |
| 8 | `my-kul` | Malaysia | Kuala Lumpur | SEA expansion | `planned` | `null` (not deployed) |

## 2. Regional Server Discovery Requirements (Future Phase)

When regional deployment begins:
1. **Control Plane API (Go):** Expose a versioned read-only discovery endpoint (e.g. `GET /api/v1/regions`) returning live region metadata derived from actual heartbeats (not hardcoded client lists).
2. **Real Health Status:** Regions report `online`, `degraded`, `maintenance`, `offline`, or `planned` based strictly on server heartbeat age and drain state.
3. **No Client-Hardcoded IPs:** Clients never embed production IPs. After authentication, the Go backend issues a short-lived signed realm ticket pointing to the selected region's verified endpoint.
4. **Latency Guidance (Optional Future Feature):** Client may measure RTT only to endpoints explicitly advertised as reachable by the discovery API; undeployed (`planned`) regions show `"Coming Soon"` / `"Planned"` and cannot be joined.
5. **Data Residency & Isolation:**
   - Account identity (Go + PostgreSQL) is global or regionally federated.
   - World/character state is explicitly bound to `region_id` so migrations, backups, and maintenance windows remain isolated per region.
6. **Failover & Maintenance:** Each region supports graceful drain announcements (`_rpc_client_server_shutdown`), maintenance flags, and read-only fallback messaging.
