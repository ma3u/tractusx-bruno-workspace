# The two Tractus-X stacks in OrbStack

Two local dataspaces run side by side in [OrbStack](https://orbstack.dev) on one Mac: **Tractus-X EDC 0.12** as the
Tractus-X *umbrella* on OrbStack's Kubernetes, and **Tractus-X EDC 1.0** as a docker compose project. They are
separate: own connectors, own wallets, own issuer and BDRS, and no data flows between them. There is one umbrella; the
EDC 1.0 stack is not an umbrella.

![The two stacks in OrbStack](uml/orbstack-stacks.png)

(PlantUML source: [`uml/orbstack-stacks.puml`](uml/orbstack-stacks.puml); render with
`plantuml -tpng docs/uml/orbstack-stacks.puml`.)

## Where you find them in OrbStack

| OrbStack window | Group | What it is |
|---|---|---|
| **Kubernetes → Pods** | `umbrella` | **EDC 0.12**: the Helm release `umbrella` (chart `umbrella-26.06.01`), plus test tools (`tck-*`, `bruno-runner`, `testlab-runner`) |
| Kubernetes → Pods | `ingress-nginx` | the ingress controller in front of the umbrella; holds localhost:80 and :443 |
| Kubernetes → Pods | `kube-system` | Kubernetes itself |
| Kubernetes → Pods | `health-dataspace` | not part of these stacks (MVHD's UI); never touched by the tools here |
| **Containers** | `tractus-x-edc-1-0` | **EDC 1.0**: the compose project of [`edc-1.0-stack/`](../edc-1.0-stack), 19 containers with ICHub |

**Kubernetes → Pods**, group `umbrella`: the EDC 0.12 umbrella (here the consumer's control plane is selected),
next to `ingress-nginx`, `kube-system` and `health-dataspace`:

![OrbStack: Pods, group umbrella (EDC 0.12)](screenshots/orbstack-pods-umbrella.jpg)

**Containers**, group `tractus-x-edc-1-0`: the EDC 1.0 stack, one container per service (here the ICHub backend with
its port 127.0.0.1:19800 and its compose labels):

![OrbStack: Containers, group tractus-x-edc-1-0 (EDC 1.0)](screenshots/orbstack-containers-edc10.jpg)

The bin icon next to a pod or container deletes it. In `umbrella` that loses data (see below); use
`tools/stacks.sh` to stop and start.

## The two stacks

| | EDC 0.12 (`edc012`) | EDC 1.0 (`edc10`) |
|---|---|---|
| Runs as | Kubernetes, namespace `umbrella`, Helm release `umbrella` | docker compose, project `tractus-x-edc-1-0` |
| Connectors | provider and consumer: Tractus-X EDC **0.12.3** (control plane + data plane each) | Bob (provider), Alice (consumer), Charlie (partner): Tractus-X EDC **1.0.0-RC8** (fork `ma3u/tractusx-edc`, branch `edc-1.0`), data planes: siglet |
| Management API | v3 | v4 |
| Wallets, issuer | IdentityHub 0.3.2 (one per connector), IssuerService 0.3.2 | one IdentityHub and one IssuerService (upstream 1.0.0-RC8) for all three |
| BPN to DID | BDRS 0.6.0 (in memory) | BDRS (in memory) |
| Digital twins | Digital Twin Registry 0.12.0, simple data backend | DTR, submodel server, tx-data-proxy, Industry Core Hub (backend and frontend) |
| Reached from the Mac | hostnames through ingress-nginx on localhost:80: `provider.local`, `consumer.local`, `issuerservice.local`, `bdrs-server.tx.test`, `dataprovider-dtr.tx.test`, `dataprovider-submodelserver.tx.test` (`/etc/hosts` lines from `tools/orbstack-umbrella.sh hosts`) | ports on 127.0.0.1 (below) |
| Bruno | `collections/tractusx-edc012-community-2026`, environment `local-orbstack` | the three `collections/tractusx-edc10-*`, environment `edc10-local` |
| Memory | about 3 GB | about 3.7 GB |
| State | vaults in dev mode, Postgres without volumes, BDRS in memory: wiped if those pods restart | everything in memory: a new start onboards again |

Ports of the EDC 1.0 stack (all on 127.0.0.1):

| Port | Service |
|---|---|
| 19181 / 29181 / 39181 | Management API of Bob / Alice / Charlie (`x-api-key: password`) |
| 17081, 17082, 17083, 17084 | IdentityHub: Identity API, Credentials API (DCP), DIDs, STS |
| 10012, 10013, 10015, 10016 | IssuerService: DCP issuance, admin, identity API (participant contexts), its DID |
| 18581 / 18582 | BDRS: management / directory |
| 14243 | Digital Twin Registry |
| 19080, 19190 | submodel server, tx-data-proxy |
| 29280 | Alice's siglet: token API (cached access tokens of her transfers) |
| 18200 | Vault |
| 19800, 19300 | ICHub backend (`/docs`, MCP at `/addons/mcp-addon/mcp`), ICHub frontend |

## Start and stop them

OrbStack can stop a compose project from its window, but not a Kubernetes namespace, and it does not know which parts
must keep running. [`tools/stacks.sh`](../tools/stacks.sh) does both:

```bash
tools/stacks.sh status          # both stacks (and MVHD, simpl), memory, OrbStack's limit
tools/stacks.sh status edc10    # one stack
tools/stacks.sh stop edc012     # umbrella: scales the stateless deployments and ingress-nginx to 0
tools/stacks.sh start edc012    # scales them back, waits until both data planes are registered (about 2 minutes)
tools/stacks.sh stop edc10      # edc-1.0-stack/stack.sh down
tools/stacks.sh start edc10     # stack.sh up and ichub.sh up (about 3 minutes)
```

- **`stop edc012`** keeps the vaults, the Postgres databases, the IdentityHubs, the IssuerService and BDRS running:
  their state lives in memory, so stopping them would mean installing and seeding the umbrella again. It stops the
  registry, the control and data planes, the data backend, `tck-echo` and ingress-nginx, which frees localhost:80
  and :443. Never delete pods of the namespace `umbrella` by hand (the bin icon in OrbStack) for the same reason.
- **`start edc10`** builds the stack again from scratch. Afterwards run `tools/sync-secrets.sh` in
  `collections/tractusx-edc10-onboarding`: Bob's STS secret is new. `./ichub-journey.sh` in `edc-1.0-stack` registers
  Alice in ICHub and shares a part again.
- The two run together (no shared ports, together about 7 GB of OrbStack's 26 GB). MVHD and simpl do not run next to
  them: see the table in the [README](../README.md#stop-and-start-the-stacks-one-by-one).
