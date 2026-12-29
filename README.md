# Azure Enterprise Landing Zone | Architecture Case Study

**Status:** Design and Terraform starter lab · Not deployed · Mocked test execution pending

This independent portfolio project designs a secure Azure foundation for a fictional organization, Northstar Services, migrating an internal records application to Azure. It separates platform responsibilities from workload responsibilities and demonstrates how architecture decisions become testable infrastructure configuration. No client data, employer diagrams, or production credentials are used.

## 1. Requirements and design assumptions

- Separate production from nonproduction subscriptions and access boundaries.
- Provide a consistent network design, centralized security controls, and approved hybrid access.
- Keep the application and its storage private; users reach it only through the approved corporate network.
- Use Microsoft Entra ID, least-privilege RBAC, managed identities, Azure Policy and required ownership tags.
- Monitor application availability and dependencies, not just virtual machine or network status.
- Centralize logs and define cost budgets; specify recovery objectives with application owners before production acceptance.

## 2. Target enterprise architecture

```mermaid
flowchart TB
  users[Corporate users] --> hybrid[ExpressRoute or site-to-site VPN]
  subgraph platform[Platform landing zone]
    hub[Connectivity subscription: Hub VNet]
    security[Azure Firewall and approved routing]
    resolver[Azure DNS Private Resolver]
    logs[Management subscription: Azure Monitor and Log Analytics]
    hub --- security
    hub --- resolver
  end
  hybrid --> hub
  subgraph nonprod[Nonproduction workload subscription]
    dev[DEV / TEST workload spoke]
  end
  subgraph prod[Production workload subscription]
    app[Application spoke: private frontend and compute]
    pep[Private endpoint subnet]
    storage[Storage account: public network access disabled]
    app --> pep --> storage
  end
  hub <-->|VNet peering| dev
  hub <-->|VNet peering| app
  resolver -.->|Private DNS| pep
  app -.->|App telemetry| logs
  dev -.->|Logs and metrics| logs
  gov[Entra ID / management groups / RBAC / Azure Policy] -.-> platform
  gov -.-> nonprod
  gov -.-> prod
```

### Governance hierarchy (design)

```text
Tenant root group
└── Enterprise
    ├── Platform
    │   ├── Connectivity     (hub, hybrid network, DNS)
    │   └── Management       (observability, security operations)
    └── Landing Zones
        └── Corp             (internal workloads)
            ├── Nonproduction subscription
            └── Production subscription
```

Policy assignments inherit through the hierarchy; separate environment subscriptions support workload isolation, budget ownership and different RBAC assignments. The platform team owns the shared network and DNS; the workload team owns application deployment, service identity and workload alerts. The security team approves exceptions and reviews policy compliance.

### Example IP plan (fictional, non-overlapping)

| Network | CIDR | Purpose |
| --- | --- | --- |
| Hub | 10.70.0.0/16 | Shared connectivity and security |
| Hub firewall | 10.70.0.0/26 | Reserved AzureFirewallSubnet |
| Hub gateway | 10.70.0.64/26 | Reserved GatewaySubnet |
| Hub DNS inbound | 10.70.1.0/28 | Dedicated resolver subnet |
| Hub DNS outbound | 10.70.1.16/28 | Dedicated resolver subnet |
| DEV / TEST | 10.71.0.0/16 | Nonproduction workload |
| PROD | 10.72.0.0/16 | Production workload |
| Example app subnet | 10.72.1.0/24 | Private application compute |
| Example endpoint subnet | 10.72.2.0/24 | Private endpoints |

In production, add approved route tables and firewall rules; peering is not transitive. Configure actual hybrid routing and resolver conditional forwarding for on-premises clients, and verify the private DNS zone links. A private endpoint alone does not prove correct routing, DNS, authorization or app health.

## 3. Architecture decisions

| Decision | Rationale and tradeoff |
| --- | --- |
| Hub/spoke rather than flat network | Centralized connectivity and policy; multiple peerings, route tables and DNS links must be maintained. |
| Private ingress and Private Link to storage | Reduce exposure; approved callers need correct private DNS, routes and authentication. |
| Separate prod and nonprod subscriptions | Reduce blast radius and separate ownership; requires consistent subscription provisioning. |
| Central monitoring + app-level checks | Faster triage; distinguish network reachability, app functionality and dependency performance. |
| Terraform plan tests | Reject unsafe configuration before deployment; mocked tests do not prove a live environment works. |

## 4. Terraform starter lab: one scoped workload foundation

The `terraform/` example represents a single lab subscription with two resource groups, hub/spoke VNets, bidirectional peering, a workload subnet and a storage private endpoint connected to a centrally owned Blob private DNS zone. The starter intentionally does **not** create tenant management groups, new subscriptions, VPN/ExpressRoute, firewall, DNS Resolver, application compute, production alerting, or Azure Policy assignments. These are separate design and implementation stages. The hub and spoke resources are not a complete production landing zone. Do not deploy this library as-is to a work account.

`terraform/tests/guardrails.tftest.hcl` uses a mocked AzureRM provider. The test checks public storage access, anonymous blob access, ownership tags and private endpoint configuration. No real resource deployment or cloud sign-in is needed for these mocked tests; provider installation still needs registry access.

```bash
cd terraform
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
terraform test
```

For a negative test, temporarily change `public_network_access_enabled = false` to `true` in `main.tf`, rerun `terraform test`, and confirm that the first assertion fails. Restore it and retest. Never run `terraform apply` against a real tenant for this exercise. There is no remote backend or CI apply job configured.

### Validation status

| Check | Result |
| --- | --- |
| Terraform 1.11.4 installation / SHA-256 check | Passed |
| AzureRM 4.66.0 provider installation | Passed (signed provider) |
| `terraform fmt -check -recursive` | Passed |
| `terraform validate` | Blocked: local provider handshake failed because the runtime did not permit its Unix socket |
| `terraform test` | Not run; requires the provider handshake |
| Azure deployment | Not performed |

The lock file is included for reproducible provider selection. The next learning step is running `terraform validate` and `terraform test` in a normal local terminal or authorized sandbox and recording actual pass/fail results. No deployment is needed.

## 5. Acceptance checklist for a later authorized sandbox

| Requirement | Evidence to collect |
| --- | --- |
| Private access | Resolve service name from an approved client to the private endpoint IP; verify connection and an authenticated read. Confirm access from an unauthorized network fails. |
| Governance | Inspect inherited effective policy, role assignments and resource tags. Validate an intentionally disallowed plan without deploying it. |
| Network | Check bidirectional peering, effective routes, firewall logs and DNS forwarding from representative clients. |
| Application health | From approved internal source, verify expected HTTP response or a read-only transaction, response time, App Insights telemetry and dependency traces where instrumented. |
| Alerting | Exercise a safe synthetic failure and recovery; confirm alert delivery and recovery state. |
| Recovery | Confirm RTO/RPO agreed, then test an approved restore or failover and application readiness. |
| Cost | Validate estimated spend, budget/alerts and responsible owner; delete lab resources after authorized testing. |

## 6. Implementation roadmap

1. Design and review the target architecture (this version).
2. Run the mocked Terraform test and record pass/fail evidence.
3. Add policy-as-code and subscription/environment structure.
4. Build an approved sandbox implementation, then capture actual networking and app health evidence.

## References

- [Microsoft Cloud Adoption Framework: Azure landing zones](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone)
- [Microsoft Azure Architecture Center: Hub-spoke network topology](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hub-spoke)
- [Microsoft Azure Architecture Center: Private Link in hub-spoke](https://learn.microsoft.com/azure/architecture/guide/networking/private-link-hub-spoke-network)
- [HashiCorp: Terraform test provider mocking](https://developer.hashicorp.com/terraform/language/tests/mocking)
