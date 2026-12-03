# Tractus-X EDC 0.12 data exchange on the umbrella (Bruno)

End-to-end data exchange against the local **Tractus-X umbrella 26.06.01** (decentralized IdentityHub profile,
EDC 0.12.3) on **OrbStack Kubernetes**. Provider = Bob (`BPNL000000000001`), consumer = Alice (`BPNL000000000002`).

| Folder | What it proves |
|---|---|
| 00-Preflight | Both wallets hold Membership, BPN, DataExchangeGovernance and UsagePurpose credentials |
| 01-Provide | Submodel data, asset, access policy (Membership + FrameworkAgreement + consumer BPN), usage policy (+ `cx.core.industrycore:1`), contract definition |
| 02-Consume | Catalog shows exactly this offer → negotiation → EDR (polled) → data address + token → fetch returns the stored submodel |
| 03-Refusals | A never-published asset isn't in the catalog. The data plane refuses a call without a token (401) |
| 04-Cleanup | Deletes contract definition and both policies (204). The asset is kept by EDC because a contract agreement references it (409) |

Every run generates fresh ids (`run_id`), so the collection can run again and again.

## Run it

**Bruno app on the Mac:** open this folder, select the environment **local-orbstack**, click *Run collection*.
The host names must resolve on the Mac first (once, needs sudo):
```bash
../../tools/orbstack-umbrella.sh hosts | sudo tee -a /etc/hosts
```

**CLI from inside the cluster** (works without hosts entries):
```bash
kubectl --context orbstack -n umbrella run bruno-runner --image=node:22-alpine --restart=Never --command -- sleep 14400
kubectl --context orbstack -n umbrella exec bruno-runner -- npm i -g @usebruno/cli@3.2.2
kubectl --context orbstack -n umbrella cp . bruno-runner:/local/c        # from this folder
kubectl --context orbstack -n umbrella exec bruno-runner -- sh -c 'cd /local/c && bru run -r --env local-orbstack'
```

Last result (1 Dec 2026): **PASS in the Bruno desktop app: 18/18 requests via the Runner**, and also request by request with single *Send*
clicks. **CLI: 43/43 checks** from the Mac and from inside the cluster. 3 Dec 2026: 18/18 again after
`tools/stacks.sh stop edc012` and `start edc012`.

## Install, stop and start the umbrella

```bash
../../tools/orbstack-umbrella.sh preflight      # then: ingress, coredns, hosts, install (see the script's header)
../../tools/stacks.sh stop edc012               # frees about 1.6 GB, keeps vaults, databases and wallets
../../tools/stacks.sh start edc012              # about 3 minutes, waits for the data planes
```

## Notes
- **Single Send works:** `03-Wait for the EDR` polls by itself (up to 15 × 2 s). 04/05 stop with a clear message if an earlier step is missing
  (no more "Invalid URL").
- `*.local` names take about **5 s** to resolve on macOS (Bonjour/mDNS is tried first), so `05-Fetch the data` and `02-No token` are slow
  (5–8 s). That's expected, not an error.
- Without credentials (fresh umbrella), run the umbrella's `Issuance` folder once first (`tractus-x-umbrella/docs/common/api/bruno/Data-exchange-decentralized-identityhub`).
- All keys in `environments/local-orbstack.yml` are the umbrella's local test values (`password`, seeded wallet keys). There are no secrets.
- The data plane answers **401** when the `Authorization` header is missing, and **403** (`Failed to decode token`) for an empty or invalid token.
