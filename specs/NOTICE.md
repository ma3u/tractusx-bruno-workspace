# Where the specs come from

Copies of published OpenAPI documents, so Bruno's **API Specs** panel works offline. The only changes: a readable
`info.title` (Bruno lists the specs by it), an `info` block where the source had none, and the ICHub conversion below.

| File | Source | License |
|---|---|---|
| `eclipse-edc/edc-management-api-4.4.0.yaml` | Eclipse EDC Connector, Management API v4 4.4.0 (EDC 1.0.0-RC8), [eclipse-edc/Connector](https://github.com/eclipse-edc/Connector) | Apache-2.0 |
| `eclipse-edc/edc-sts-api-1.0.0.yaml` | Eclipse EDC IdentityHub 1.0, STS API, [eclipse-edc/IdentityHub](https://github.com/eclipse-edc/IdentityHub) | Apache-2.0 |
| `eclipse-edc/identityhub-identity-api-1.0.0.yaml` | IdentityHub 1.0, Identity API | Apache-2.0 |
| `eclipse-edc/identityhub-credentials-api-1.0.0.yaml` | IdentityHub 1.0, Credentials API | Apache-2.0 |
| `eclipse-edc/identityhub-presentation-api-1.0.0.yaml` | IdentityHub 1.0, Presentation API | Apache-2.0 |
| `eclipse-edc/issuerservice-issuer-admin-api-1.0.0.yaml` | IdentityHub 1.0, IssuerService Issuer Admin API | Apache-2.0 |
| `eclipse-edc/issuerservice-issuer-api-1.0.0.yaml` | IdentityHub 1.0, IssuerService Issuer API | Apache-2.0 |
| `tractusx/bdrs-management-api.yaml`, `bdrs-directory-api.yaml` | built from [eclipse-tractusx/bpn-did-resolution-service](https://github.com/eclipse-tractusx/bpn-did-resolution-service) `main` (0.8.0-SNAPSHOT); `info` added | Apache-2.0 |
| `tractusx/dtr-aas-registry-api-0.13.yaml` | [eclipse-tractusx/sldt-digital-twin-registry](https://github.com/eclipse-tractusx/sldt-digital-twin-registry) 0.13.0, `backend/src/main/resources/static/aas-registry-openapi.yaml` (IDTA AAS Part 2, SSP-001) | CC BY 4.0 (IDTA) |
| `idta/aas-submodel-service-ssp-003-3.0.1.yaml` | [eclipse-tractusx.github.io](https://github.com/eclipse-tractusx/eclipse-tractusx.github.io) `openApi/digital-twin/kit_digital-twin-submodel-openAPI_V3-0-1_SSP-003.yaml` (IDTA AAS Part 2) | CC BY 4.0 (IDTA) |
| `catena-x/industry-core-unique-id-push-2.1.0.yaml` | eclipse-tractusx.github.io `openApi/industry-core/kit_industry-core-unique-id-push-openAPI_2-1-0.yaml` | Apache-2.0 |
| `tractusx/ichub-backend-api.yaml` | the running [Industry Core Hub](https://github.com/eclipse-tractusx/industry-core-hub) backend (`/openapi.json`), converted from OpenAPI 3.1 to 3.0.3 with `tools/openapi-31-to-30.py` | Apache-2.0 |

**Why the ICHub conversion:** FastAPI writes OpenAPI 3.1. Bruno's API Specs panel cannot resolve the `$ref`s of a 3.1
document ("Resolver error … Could not resolve reference: Evaluation failed on URI file:///…index.html#/components/…").
The converter only rewrites 3.1 constructs: `anyOf` with `null` → `nullable: true`, schema `examples` → `example`.

The IDTA documents are licensed CC BY 4.0 by the Industrial Digital Twin Association; the attribution is in their
`info` block. Everything else in this repository is Apache-2.0.
