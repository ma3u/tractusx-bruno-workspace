# Tractus-X EDC 1.0 data exchange (Bruno)

The walkthrough of `../tractusx-local-data-exchange`, ported to two Tractus-X connectors on **Eclipse EDC 1.0.0-RC8**
(fork `ma3u/tractusx-edc`, branch `edc-1.0`) in the local stack `../../edc-1.0-stack`. Provider = Bob (`BPNL000000000001`),
consumer = Alice (`BPNL000000000002`). Local test values only.

```bash
cd ../../edc-1.0-stack && ./stack.sh up && cd -
bru run -r --env edc10-local
```

In the Bruno app: open this folder, select the environment **edc10-local**, then use Runner → Run.

## What differs from the 0.12.3 version

| | 0.12.3 umbrella | EDC 1.0 stack |
|---|---|---|
| Management API | `/v3`, `@vocab` context | `/v4`, context `https://w3id.org/edc/connector/management/v2`, typed `Criterion` / `QuerySpec`, `@type` on assets |
| Policies | constraint object, empty rule arrays | `@id` inside `policy`, `constraint` always an array, no empty rule arrays, `UsagePurpose` as an array (Catena-X policy schema) |
| Data plane | Tractus-X data plane `provider.local/dataplane/api/public` | siglet issues the token, `tx-data-proxy` serves the data (`http://tx-data-proxy:8080/provider`, rewritten to `localhost:19190`) |
| EDR token | stored in the EDR | held and renewed by the consumer's siglet, returned by `/v4/edrs/{id}/dataaddress` (`tx.edc.edr.dataplane.token.url`) |
| Wallets | IdentityHub 0.x, `v1alpha`, base64 participant ids | IdentityHub 1.0, `/v1/participants/<id>`, plain ids, super-user API key of the stack |
| Credentials | VCDM 1.1 JWT, incl. UsagePurposeCredential | VCDM 2.0 JOSE: Membership, BPN, DataExchangeGovernance |

## Tags and auth

The connectors' API key is set **once**, on the collection (*Collection settings → Auth*: API Key,
`X-Api-Key: {{connector_api_key}}`); folders and the Management API requests inherit it. The requests to the data plane
and the data server have no auth: the data plane wants the EDR token.

Every request carries tags for the Runner's **Include / Exclude tags** and the CLI's `--tags` / `--exclude-tags`:

| You want | CLI | Requests |
|---|---|---|
| Is the stack up? | `--tags=smoke` | 2 |
| Everything but the refusals | `--exclude-tags=negative` | 16 |

Tags: `smoke`, `provide`, `consume`, `cleanup` (the folders), `positive` / `negative`, and the component: `edc`,
`dataplane`, `submodel-server`, `identityhub`.

## The other collections

[Onboarding and identity](https://github.com/ma3u/tractusx-edc10-onboarding) first (who the participants are), then
this one, then the [Industry Core](https://github.com/ma3u/tractusx-edc10-industry-core).

## The workspace

All collections, the OpenAPI specs, the glossary and a script that starts and stops the stacks are in one
repo: [tractusx-bruno-workspace](https://github.com/ma3u/tractusx-bruno-workspace).
