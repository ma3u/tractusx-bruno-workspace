# Words and acronyms

The words the Bruno collections use, in alphabetical order. Each collection's *Overview* carries the same table
(`tools/sync-glossary.py` copies it there).

<!-- glossary:begin -->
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
