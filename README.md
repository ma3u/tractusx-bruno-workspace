# Tractus-X Bruno workspace (Community Days 2026)

One clone with everything to test Tractus-X connectors locally with [Bruno](https://www.usebruno.com/): four
collections, the OpenAPI specs of every API they call, the local EDC 1.0 stack, a glossary, and a script that starts
and stops the local stacks one by one (EDC 0.12, EDC 1.0, MVHD, simpl).

| Folder | What |
|---|---|
| `collections/tractusx-edc10-onboarding` | **EDC 1.0** identity layer: IdentityHub, IssuerService, BDRS; a new participant; the refusals. 33 requests, 80 tests |
| `collections/tractusx-edc10-data-exchange` | **EDC 1.0** one data exchange, step by step. 18 requests, 41 tests |
| `collections/tractusx-edc10-industry-core` | **EDC 1.0** Industry Core end to end (CX-0126, CX-0127), Management API v4, Registry API. 121 requests, 271 tests |
| `collections/tractusx-edc012-community-2026` | **EDC 0.12.3** on the Tractus-X umbrella 26.06.01 (Kubernetes): the same data exchange, the way it runs today. 18 requests, 43 tests |
| `edc-1.0-stack/` | the local EDC 1.0 stack (docker compose): three connectors, IdentityHub, IssuerService, BDRS, DTR, ICHub; `ichub-mcp.sh` and a [guide](edc-1.0-stack/docs/ichub-mcp-claude-code.md) to ask ICHub from an AI client (MCP) |
| `specs/` | 13 OpenAPI specs, shown in Bruno's **API Specs** panel; sources and licenses in [`specs/NOTICE.md`](specs/NOTICE.md) |
| `docs/` | [the two stacks in OrbStack](docs/orbstack-stacks.md), with a UML diagram |
| `GLOSSARY.md` | EDR, DSP, DCP, DID, BPN, BDRS, DTR, AAS, VC/VP, STS, ODRL, … ([read it](GLOSSARY.md)); every collection's *Overview* has the same table |
| `tools/` | `stacks.sh` (start, stop, status of edc012, edc10, mvhd, simpl), `orbstack-umbrella.sh` (install the umbrella), `sync-glossary.py`, `openapi-31-to-30.py` |

## 1. Get it

```bash
git clone https://github.com/ma3u/tractusx-bruno-workspace.git
```

Or in the Bruno app (3.x): workspace menu (top left) → **Clone Workspace**, URL
`https://github.com/ma3u/tractusx-bruno-workspace.git`. Everything is in the one repository (no submodules), so Bruno's
clone gets it all.

## 2. Open it in Bruno

Workspace menu → **Open Workspace** → this folder. The four collections appear under *Collections*, the specs under
*API Specs*. Select the environment of a collection (top right) before you send: `edc10-local` for the EDC 1.0
collections, `local-orbstack` for the EDC 0.12 one.

The collections on the left, the specs below them; a spec opens in the API Designer with its operations:

![Bruno: collections, API Specs panel, the ICHub backend spec](docs/screenshots/bruno-api-specs.jpg)

## 3. Start a stack

You need [OrbStack](https://orbstack.dev) (or Docker Desktop for the EDC 1.0 stack), the [Bruno CLI](https://docs.usebruno.com/bru-cli/overview)
for `bru run`, and about 5 GB of memory per stack.

```bash
tools/stacks.sh start edc10          # EDC 1.0 stack and ICHub, about 3 minutes
(cd collections/tractusx-edc10-onboarding && tools/sync-secrets.sh)   # after every start: Bob's STS secret is new
tools/stacks.sh status
```

The EDC 0.12 umbrella runs on OrbStack's Kubernetes. Install it once (about 15 minutes; the script's header explains
each step):

```bash
git clone https://github.com/eclipse-tractusx/tractus-x-umbrella.git ../tractus-x-umbrella
tools/orbstack-umbrella.sh preflight      # then: ingress, coredns, hosts, install
```

Both stacks in OrbStack, with a diagram (which group in OrbStack is which, versions, hostnames and ports):
[`docs/orbstack-stacks.md`](docs/orbstack-stacks.md).

### Stop and start the stacks one by one

OrbStack can stop a compose project from its window, but not a Kubernetes namespace, and it does not know which
stacks get in each other's way. `tools/stacks.sh` does both:

| Stack | What | Stop | Start |
|---|---|---|---|
| `edc012` | Tractus-X EDC 0.12.3, umbrella 26.06.01 (k8s namespace `umbrella`) | scales the registry, control and data planes, data backend and the ingress controller to 0 (about 1.6 GB; frees localhost:80 and :443). The vaults run in dev mode and BDRS in memory, so they keep running: nothing has to be seeded again | scales them back, waits until both control planes have seen their data plane again and warms up one catalog request (about 3 minutes) |
| `edc10` | Tractus-X EDC 1.0 Industry Core (compose `tractus-x-edc-1-0`) | removes its containers (its runtimes keep everything in memory anyway) | `stack.sh up` and `ichub.sh up`, about 3 minutes; then `tools/sync-secrets.sh` in the onboarding collection |
| `mvhd` | Minimum Viable Health Dataspace v2 (compose `minimumviablehealthdataspacev2`, its main checkout) | `docker compose stop`: containers and volumes stay | `docker compose start`: Vault unseals itself, the seeded data is still there. The first start is `scripts/bootstrap-jad.sh` in the MVHD checkout |
| `simpl` | the kind cluster `simpl` | stops its three containers; data stays | starts them, waits for the node |

```bash
tools/stacks.sh status               # each stack, its memory, and OrbStack's limit
tools/stacks.sh status edc10         # one stack only
tools/stacks.sh stop edc10
tools/stacks.sh start mvhd
```

Before a start the script checks the host ports and the memory, and refuses with the reason:

| Can run together? | edc012 | edc10 | mvhd | simpl |
|---|---|---|---|---|
| **edc012** | | yes | no: both want localhost:80 | no: both want localhost:443 |
| **edc10** | yes | | no: both want localhost:10013 | memory |
| **mvhd** | no | no | | memory |
| **simpl** | no | memory | memory | |

simpl alone needs about 20 GB; with OrbStack at 26 GB, stop the others first (`FORCE=1` skips the memory check).
The script uses the kube context `orbstack` only, and never touches the namespace `health-dataspace`, other compose
projects or kind clusters.

## 4. Run the tests

Read the collections in this order; each README explains its folders, tags and auth.

```bash
cd collections/tractusx-edc10-onboarding   && bru run --env edc10-local --sandbox safe -r   # 5 s
cd ../tractusx-edc10-data-exchange         && bru run --env edc10-local --sandbox safe -r   # 10 s
cd ../tractusx-edc10-industry-core         && bru run --env edc10-local --sandbox safe -r   # 100 s
cd ../tractusx-edc012-community-2026       && bru run --env local-orbstack --sandbox safe   # 20 s, umbrella
```

In the app: open a collection, select its environment, **Runner → Run**, or send the requests one by one. Each request
explains itself in its **Docs** tab; **Tests** shows what it checked. Tags run a part: `--tags=smoke` checks whether a
stack answers.

A request of the EDC 0.12 collection against the umbrella (environment `local-orbstack`): the consumer asks the
provider's catalog and gets the offer with its policy (Membership, FrameworkAgreement, UsagePurpose):

![Bruno: EDC 0.12, Find the offer in the catalog, 200 OK](docs/screenshots/bruno-edc012-catalog.jpg)

The EDC 1.0 Industry Core collection: its **Overview** with the documentation (what is tested, folder by folder), and
the Runner with every check passed (both from earlier versions of the collection, with 38 and 77 requests; today 121):

![Bruno: the Overview of the EDC 1.0 Industry Core collection](edc-1.0-stack/docs/screenshots/bruno-collection-docs.png)

![Bruno Runner: all requests passed](edc-1.0-stack/docs/screenshots/bruno-runner-77-passed.jpg)

## 5. The API specs

The **API Specs** panel shows the OpenAPI document of every API the collections call: Management API v4, IdentityHub
(Identity, Credentials, Presentation, STS), IssuerService, BDRS, the DTR (AAS Registry SSP-001), the AAS Submodel
Service (SSP-003), the Industry Core unique-ID push and the ICHub backend. Open one to read its operations next to the
requests that use them.

## 6. Ask ICHub from an AI client (MCP)

The Industry Core Hub has an MCP server (the *MCP add-on*, in newer builds *MCP KIT*): Claude Code, Claude Desktop,
Cursor or VS Code with Copilot can then list partners, discover their twins over the dataspace and read part data in
plain language. The guide [`edc-1.0-stack/docs/ichub-mcp-claude-code.md`](edc-1.0-stack/docs/ichub-mcp-claude-code.md)
connects Claude Code, with screenshots. Without an AI client, `edc-1.0-stack/ichub-mcp.sh` lists the tools and calls one:

```bash
cd edc-1.0-stack && ./ichub-mcp.sh tools                     # the local ICHub: 19 tools, 10 read-only
./ichub-mcp.sh call list_known_partners                      # [{"bpnl": "BPNL000000000002", "name": "Alice"}]
claude mcp add --transport http --scope project ichub-local http://127.0.0.1:19800/addons/mcp-addon/mcp
```

Tested on 3 December 2026 against two ICHubs, read-only tools only:

| ICHub | Tools | What worked | What did not |
|---|---|---|---|
| local, EDC 1.0 stack (Bob) | 19 (10 read-only), `/addons/mcp-addon/mcp`, no auth | partners (Alice), catalog parts (Sensor housing 09689); Claude Code called it from a session | — |
| Community Days sandbox, Caesar (`BPNL000000000065`), API key | 20 (11 read-only), `/addons/mcp-kit/mcp` | 6 partners, the same Copilot showed at the demo; 2 catalog parts; registry offers of Kleo and HARTING; Kleo's twin with 4 submodels, read over the dataspace | Artemis' connector: 502. Train Operator, Siemens Mobility: ICHub fails (`find_connector_by_bpn` on `None`). Kleo's PartTypeInformation: `governance_not_found`, Caesar has no usage policy for that aspect |

The details, and how to connect the sandbox with `--scope local` so its key stays out of the repository, are in
section 6 of the guide.

Both EDC versions work, one ICHub each: the sandbox ICHub talks to its EDC 0.12 connector (SDK dialect `saturn`), the
local one to EDC 1.0 (`neptune`), and the AI client asks both. Why one ICHub should not serve several versions or
dataspaces, with a UML diagram: section 7 of the guide
([diagram](edc-1.0-stack/docs/uml/ichub-mcp-edc-versions.png)).
With several ICHubs connected, the read-only tool `get_connector_info` (local backend only) tells the AI client which
company and which EDC version each one stands for.

## Where the collections come from

The EDC 1.0 collections and the stack are developed in their own repositories and copied here with `git subtree`:

| Folder | Repository |
|---|---|
| `collections/tractusx-edc10-onboarding` | [ma3u/tractusx-edc10-onboarding](https://github.com/ma3u/tractusx-edc10-onboarding) |
| `collections/tractusx-edc10-data-exchange` | [ma3u/tractusx-edc10-data-exchange](https://github.com/ma3u/tractusx-edc10-data-exchange) |
| `collections/tractusx-edc10-industry-core` | [ma3u/tractusx-edc10-industry-core](https://github.com/ma3u/tractusx-edc10-industry-core) |
| `edc-1.0-stack` | [ma3u/tractusx-edc10-stack](https://github.com/ma3u/tractusx-edc10-stack) |

To take their latest state:

```bash
git subtree pull --prefix=collections/tractusx-edc10-industry-core https://github.com/ma3u/tractusx-edc10-industry-core.git main --squash
```

Change a collection in its own repository (its requests are generated by `tools/generate.py`), not here. The glossary:
edit `GLOSSARY.md`, then `tools/sync-glossary.py`.

## License

Apache-2.0, except the IDTA specs in `specs/idta` and the DTR spec (CC BY 4.0, see [`specs/NOTICE.md`](specs/NOTICE.md)).
All keys and secrets in the collections and the stacks are local test values; do not reuse them anywhere else.
