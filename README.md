# Tractus-X Bruno workspace (Community Days 2026)

One clone with everything to test Tractus-X connectors locally with [Bruno](https://www.usebruno.com/): four
collections, the OpenAPI specs of every API they call, the local EDC 1.0 stack, a glossary, and a script that starts
and stops the stacks one by one.

| Folder | What |
|---|---|
| `collections/tractusx-edc10-onboarding` | **EDC 1.0** identity layer: IdentityHub, IssuerService, BDRS; a new participant; the refusals. 33 requests, 80 tests |
| `collections/tractusx-edc10-data-exchange` | **EDC 1.0** one data exchange, step by step. 18 requests, 41 tests |
| `collections/tractusx-edc10-industry-core` | **EDC 1.0** Industry Core end to end (CX-0126, CX-0127), Management API v4, Registry API. 121 requests, 271 tests |
| `collections/tractusx-edc012-community-2026` | **EDC 0.12.3** on the Tractus-X umbrella 26.06.01 (Kubernetes): the same data exchange, the way it runs today. 18 requests, 43 tests |
| `edc-1.0-stack/` | the local EDC 1.0 stack (docker compose): three connectors, IdentityHub, IssuerService, BDRS, DTR, ICHub |
| `specs/` | 13 OpenAPI specs, shown in Bruno's **API Specs** panel; sources and licenses in [`specs/NOTICE.md`](specs/NOTICE.md) |
| `GLOSSARY.md` | EDR, DSP, DCP, DID, BPN, BDRS, DTR, AAS, VC/VP, STS, ODRL, … ([read it](GLOSSARY.md)); every collection's *Overview* has the same table |
| `tools/` | `stacks.sh` (start, stop, status), `orbstack-umbrella.sh` (install the umbrella), `sync-glossary.py`, `openapi-31-to-30.py` |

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

### Stop and start the stacks one by one

| Command | What it does |
|---|---|
| `tools/stacks.sh status` | both stacks with their memory, and the other compose projects, kind clusters and namespaces on the machine (read only) |
| `tools/stacks.sh stop edc012` | the umbrella: scales the registry, control and data planes and the data backend to 0 (about 1.6 GB). The vaults run in dev mode and BDRS in memory, so they keep running: nothing has to be seeded again |
| `tools/stacks.sh start edc012` | scales them back and waits until both data planes are registered (about 2 minutes) |
| `tools/stacks.sh stop edc10` | the EDC 1.0 stack: removes its containers (its runtimes keep everything in memory anyway) |
| `tools/stacks.sh start edc10` | `stack.sh up` and `ichub.sh up` |

The script always uses the kube context `orbstack` and only the namespace `umbrella` and the compose project
`tx-edc10`; it never touches anything else.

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

## 5. The API specs

The **API Specs** panel shows the OpenAPI document of every API the collections call: Management API v4, IdentityHub
(Identity, Credentials, Presentation, STS), IssuerService, BDRS, the DTR (AAS Registry SSP-001), the AAS Submodel
Service (SSP-003), the Industry Core unique-ID push and the ICHub backend. Open one to read its operations next to the
requests that use them.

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
