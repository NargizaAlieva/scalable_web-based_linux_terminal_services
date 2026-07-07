# AI Usage

This document describes my own AI usage for my contribution as Altynai
Munduzbaeva (Guacamole and guacd layer, browser access flow, OIDC integration
and desktop backend connection). It does not describe the work of the whole
team.

AI tools used:

- Claude (Anthropic), mainly through Claude Code

I used AI as a development assistant, not as a replacement for the actual
implementation and testing work. Typical uses were drafting first versions of
Kubernetes manifests and shell scripts, explaining Guacamole, guacd and OIDC
concepts, reviewing my changes before committing, and helping with the
structure and wording of the documentation.

Every AI-generated suggestion was reviewed manually and verified against the
real deployment before being accepted. My general process was:

```text
AI suggestion -> manual review -> apply to kind cluster -> test in browser / logs -> keep, change, or reject
```

---

## Example: Session Affinity — a Corrected Approach

For the high-availability work (Week 8), sticky sessions were needed so that a
running Guacamole session is not routed to a different replica mid-session.

The first implemented approach added `sessionAffinity: ClientIP` with a 3-hour
timeout to the Guacamole Service. This looked correct in isolation, but after
reviewing how traffic actually reaches the pods, it turned out to be redundant
and misleading: all browser traffic enters through the NGINX ingress, which
already does cookie-based session affinity (`GUACAMOLE_ROUTE` cookie). The
Service-level ClientIP affinity would only have affected in-cluster traffic
and would have suggested a guarantee it does not provide.

The change was reverted, and the ingress cookie configuration became the
single, documented mechanism (48-hour cookie timeout via
`session-cookie-max-age`/`session-cookie-expires`). This is an example where
an AI-drafted configuration was technically valid YAML but wrong for our
architecture, and the correction came from checking the real traffic path.

---

## Example: OIDC Group Claim Instead of Manual User Provisioning

Guacamole originally required every user to exist in its own PostgreSQL
database before OIDC login worked. The early setup duplicated Keycloak users
into Guacamole with a database trigger.

I used AI to compare alternatives and understand the Guacamole OIDC extension
options. The final solution removed the duplication entirely: Keycloak sends
an `all-users` group claim in the OIDC token (groups protocol mapper), and
Guacamole is configured with `OPENID_GROUPS_CLAIM_TYPE` so membership in that
group grants access. The database trigger and the manual user duplication were
removed, and the `user-sync` component was simplified to manage only Linux
accounts in the desktop pods.

AI helped map out the configuration options faster, but the decision was made
after testing the login flow end to end: creating a user in Keycloak, logging
in through the browser, and confirming the desktop session starts without any
manual Guacamole-side step.

---

## Example: Debugging the Week 3 Black Screen

In Week 3, RDP connections from Guacamole to the desktop backend
authenticated successfully but showed a black screen. I used AI to narrow
down the possible causes (Guacamole protocol settings, guacd, xrdp, XFCE
session startup). The analysis correctly separated what was already working
(authentication, networking, the guacd connection) from what was not (the
XFCE session startup inside the desktop container), which kept the problem
out of my layer's configuration and avoided unnecessary changes to the
Guacamole manifests. The root cause was fixed in Week 4 in the desktop
backend integration.

---

## Example: CI Validation and Security Hardening

AI-assisted review of my manifests suggested several hardening and robustness
improvements that I then verified and committed:

- pod `securityContext` for Guacamole and guacd (drop all capabilities,
  disallow privilege escalation), verified by redeploying and confirming both
  pods still start and serve sessions
- pinning the Docker Compose images from `latest` to `1.6.0` to match the
  Kubernetes manifests
- replacing the naive YAML check in the Gitea workflow with
  `kubectl apply --dry-run=client` validation (with a stricter Python
  fallback for runners without kubectl)
- a script (`scripts/setup/generate-guacamole-tls.sh`) that generates a
  self-signed TLS certificate for the ingress, so the OIDC session cookie no
  longer has to travel over plaintext HTTP in local development

Each change was a suggestion first; I reviewed the diff, applied it to the
cluster or ran the workflow, and only committed after confirming the behavior.

---

## Final Reflection

AI made me faster at drafting manifests, comparing configuration options and
writing documentation, but it was not the source of truth. The real work —
applying changes to the kind cluster, testing the browser login and RDP flow,
reading Guacamole and guacd logs, and deciding which suggestions fit our
actual architecture — was done and verified manually. Several AI suggestions
were rejected or reverted after testing, which confirmed that every change
had to be validated against the running system.
