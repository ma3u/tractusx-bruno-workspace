# Tractus-X data exchange: local walkthrough

Two companies exchange one piece of **Industry Core** data under a contract, the Catena-X way:
**Bob (provider, BPNL000000000001)** offers a submodel, and **Alice (consumer, BPNL000000000002)** finds it, signs a contract and fetches it.
Everything runs locally on the **Tractus-X EDC 1.0 stack** (`edc-1.0-stack/`): two Tractus-X connectors ported to Eclipse EDC 1.0.0-RC8 (Management API v4), IdentityHub and IssuerService 1.0, siglet as data plane. The umbrella version of this walkthrough is `bruno/tractusx-local-data-exchange`.

## How to use it
1. Select the environment **edc10-local** (top right).
2. Either click **Runner → Run** (all 18 requests, about 20 s), or go **request by request** with *Send*. Each request's **Docs** tab explains it.
3. After each Send, open **Tests** to see what was checked.

## The picture

```
            BOB (provider)                                      ALICE (consumer)
 ┌───────────────────────────────┐                     ┌───────────────────────────────┐
 │ IdentityHub (wallet)          │◄─── DCP: verify ───►│ IdentityHub (wallet)          │
 │  Membership, BPN, Framework,  │    credentials      │  Membership, BPN, Framework,  │
 │  UsagePurpose credentials     │                     │  UsagePurpose credentials     │
 ├───────────────────────────────┤                     ├───────────────────────────────┤
 │ EDC control plane             │◄─── DSP 2025-1 ────►│ EDC control plane             │
 │  asset · policies · contract  │  catalog,           │  catalog request, EDR         │
 │  definition (= the offer)     │  negotiation,       │                               │
 │                               │  transfer           │                               │
 ├───────────────────────────────┤                     └───────────────┬───────────────┘
 │ EDC data plane  ◄─────────────┼──── GET data + EDR token ───────────┘
 │        │                      │
 │        ▼                      │       IssuerService issued the credentials,
 │ backend (submodel server)     │       BDRS maps BPN ↔ DID
 └───────────────────────────────┘
```

## The requests in one table

| Step | Actor → API | What it means |
|---|---|---|
| 00-Preflight | wallets | both companies hold the 4 Catena-X credentials |
| 01-Provide/01 | Bob → backend | the business data (a submodel) exists |
| 01-Provide/02–05 | Bob → his EDC | asset + access policy + usage policy + contract definition = **offer** |
| 02-Consume/01 | Alice → her EDC → Bob's EDC | **catalog**: Alice sees the offer (access policy passed) |
| 02-Consume/02 | Alice → her EDC → Bob's EDC | **negotiation**: contract agreed (usage policy passed), transfer starts |
| 02-Consume/03 | Alice → her EDC | wait for the **EDR** (endpoint + token) |
| 02-Consume/04 | Alice → her EDC | read the data plane address and token |
| 02-Consume/05 | Alice → **Bob's data plane** | **the data arrives** |
| 03-Refusals | Alice | unknown offer: nothing; no token: 401 |
| 04-Cleanup | Bob → his EDC | withdraw offer and policies (the asset stays, 409, because an agreement references it) |

## Words
- **EDC**: Eclipse Dataspace Connector, the company's "door" to the dataspace. The *control plane* negotiates, and the *data plane* moves data.
- **DSP**: Dataspace Protocol, how two connectors talk (catalog, negotiation, transfer).
- **DCP**: Decentralized Claims Protocol, how a connector proves its identity with credentials from its wallet.
- **BPN / DID**: business partner number (BPNL…) and decentralized identifier (`did:web:…`). DSP identifies participants by DID.
- **Access policy**: who may *see* an offer. **Usage policy**: what the partner must *agree to*.
- **EDR**: Endpoint Data Reference, the data plane URL plus a short-lived token.

Variables (`asset_id`, `offer_id`, `edr_token` …) are passed from request to request. See the *Vars* or the environment.

<!-- glossary:begin -->
## Words and acronyms (all collections)

| Word | Stands for | What it is here |
|---|---|---|
| **AAS** | Asset Administration Shell | The IDTA standard for digital twins. The registry stores one AAS *shell descriptor* per twin: its ids and where its submodels are. |
| **Access / usage policy** | | Two ODRL policies on an offer. The *access* policy decides who sees the offer in the catalog; the *usage* policy is what the contract says (for example the purpose). |
| **Agreement** | contract agreement | The result of a finalised negotiation. Provider and consumer each store it, under different ids. |
| **Asset** | | What a connector offers: a name for a data address (the submodel server, the registry). Never the data itself. |
| **BDRS** | BPN-DID Resolution Service | Maps BPNs to DIDs, so a policy with a BPN can be checked against the DID in a presentation. Answers only members who show a MembershipCredential. |
| **BOM** | Bill of Material | *As planned* (CX-0126): which part types go into a part type. *As built* (CX-0127): which serialized parts went into a serialized part. |
| **BPN, BPNL** | Business Partner Number (Legal entity) | The Catena-X id of a company (`BPNL…`); `BPNS` a site, `BPNA` an address. Bob is `BPNL000000000001`. |
| **Catalog** | DSP catalog | The offers a provider shows one consumer, filtered by the access policies. |
| **Contract definition** | offer | Management API object that binds assets to an access and a usage policy. |
| **Control plane / data plane** | | The control plane negotiates and manages (Management API, DSP); the data plane moves the data. On EDC 1.0 the data plane is siglet with `tx-data-proxy`; on the 0.12 umbrella it is the Tractus-X data plane. |
| **CX-0126, CX-0127** | Catena-X standards | Industry Core: Part Type (twin of a part number) and Part Instance (twin of one serialized part). |
| **DCP** | Decentralized Claims Protocol | Eclipse protocol: how a connector asks another participant's credential service for a presentation, and how an issuer issues credentials. |
| **DID, did:web** | Decentralized Identifier | A participant's id with a DID document (keys, service endpoints). `did:web` serves the document over HTTP(S); `%3A` in the DID is the port colon. |
| **DSP** | Dataspace Protocol | Eclipse protocol between connectors: catalog, contract negotiation, transfer process. |
| **DTR** | Digital Twin Registry | The Tractus-X AAS registry (`/api/v3`). Consumers reach it through the provider's connector. |
| **EDC** | Eclipse Dataspace Components | The connector framework. **Tractus-X EDC** is the Catena-X distribution of it (0.12.3 on the umbrella, the 1.0 port here). |
| **EDR** | Endpoint Data Reference | What a consumer gets when a transfer starts: the data plane's address plus a short-lived token. The consumer then calls the data plane like any HTTP API with `Authorization: <token>`. Tractus-X adds `/edrs` (Management API v3 and v4): negotiate and transfer in one call, keep the EDR, refresh its token. |
| **Edc-Bpn** | | Header the provider's data plane adds with the consumer's BPN. The registry filters the twins by it. |
| **ICHub** | Industry Core Hub | Tractus-X app that creates twins and submodels and offers them through the connector. |
| **IdentityHub** | | Eclipse component that holds a participant's DID, keys and credentials. It contains the STS and the credential service. One IdentityHub serves several *participant contexts*. |
| **IssuerService** | | Eclipse component that issues credentials over DCP. |
| **JWT, JOSE** | JSON Web Token; JSON Object Signing and Encryption | The signed envelope of tokens, credentials and presentations (`header.payload.signature`, base64url). |
| **Management API** | | The connector's admin API: assets, policies, contract definitions, negotiations, transfers, EDRs. v3 on the 0.12 umbrella, v4 on EDC 1.0. |
| **MembershipCredential** | | The VC that says a participant is a Catena-X member. BDRS and the connectors check it. |
| **Negotiation** | contract negotiation | The DSP exchange that turns an offer into an agreement: REQUESTED → … → FINALIZED (or TERMINATED). |
| **ODRL** | Open Digital Rights Language | The W3C policy language of offers: permissions with constraints (`leftOperand`, `operator`, `rightOperand`). |
| **Participant context** | | IdentityHub's tenant for one participant: its DID, keys, STS account and credentials. |
| **PartType / PartInstance** | | A twin of a part type (all parts of one part number) or of one serialized part (`partInstanceId`). |
| **SAMM** | Semantic Aspect Meta Model | Describes a submodel's aspect; its semantic id (`urn:samm:io.catenax…`) tells which model a submodel follows. |
| **specificAssetId** | | An id partners search a twin by (`manufacturerPartId`, `partInstanceId`, …), with the BPNs allowed to see it (`externalSubjectId`). |
| **SSP-001 … 003** | Service Specification Profile | IDTA profiles of the AAS API: SSP-001 (full) and SSP-002 (read only) for the registry, SSP-003 for the submodel service. |
| **STS** | Secure Token Service | Signs a participant's self-issued ID tokens. With a scope it adds an access token for the participant's credential service. |
| **Submodel** | | One aspect of a twin (PartTypeInformation, SerialPart, SingleLevelBomAsBuilt, …), served by the submodel server behind the connector. |
| **TCK** | Technology Compatibility Kit | Conformance tests: the DSP and DCP TCKs check a connector against the protocols. |
| **Transfer process** | | The DSP exchange after an agreement: STARTED gives the EDR; TERMINATED ends it. |
| **VC, VP** | Verifiable Credential, Verifiable Presentation | W3C: a signed claim about a participant, and a signed bundle of credentials for one verifier. VCDM 2.0 envelopes each as a JWT. |

<!-- glossary:end -->
