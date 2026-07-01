# AI Usage

## Overview

AI tools were used during this project, but not as a replacement for the actual
implementation, testing, or debugging work.

The main AI tools used were:

- GPT-4
- Claude

I used AI mainly as a support tool to understand unfamiliar technologies faster,
compare possible implementation approaches, and draft first versions of commands,
manifests, or documentation. The final decisions were based on the real project
files, the running Kubernetes cluster, logs, and manual testing.

---

## How AI Was Used

AI was useful for topics where I needed a faster starting point, for example:

- CloudNativePG configuration
- Keycloak clustering options
- Kubernetes NetworkPolicy syntax
- Guacamole and Keycloak OIDC integration
- automatic user provisioning approaches
- debugging Kubernetes errors

I did not copy generated output without checking it. Every important suggestion
was reviewed manually and tested in the actual cluster before being accepted.

My general process was:

```text
AI suggestion -> manual review -> cluster test -> log check -> keep, change, or reject
```

This was important because some AI answers were incomplete, outdated, or simply
wrong for our exact setup.

---

## Example: Automatic User Provisioning

One difficult task was automatic user provisioning.

The requirement was that a user created in Keycloak should be able to log in and
get a working desktop session without manually creating a Linux account or a
Guacamole user.

The first attempted solution was based on PAM. A teammate added a
`pam_exec` hook in the `session` phase to run a `create-user.sh` script during
login. This did not work because PAM processes login in this order:

```text
auth -> account -> session
```

The Linux user did not exist yet, so `pam_unix` rejected the login during the
`auth` phase before PAM ever reached the `session` phase. This meant the script
could not create the user in time.

After that, I used AI to compare possible alternatives. The first implemented
solution was a Kubernetes CronJob that periodically fetched users from Keycloak
and provisioned them before login. This worked, but testing showed practical
problems:

- tools were installed again on every CronJob run
- new users could wait up to 60 seconds before being provisioned
- a slow run could be killed by the job deadline
- the first version duplicated Keycloak users into Guacamole manually

After checking these problems, I used AI again to compare more realistic options.
The final solution became a continuously running `user-sync` Deployment with a
custom image. The tools are pre-installed in the image, and the sync loop runs
every 30 seconds.

The final version also removed the need to insert every user manually into
Guacamole. Instead, Guacamole access is handled through the `all-users` OIDC
group claim from Keycloak, while `sync.sh` only creates Linux users inside the
desktop pods.

This example shows how AI helped with comparing options, but the final design was
chosen after implementation and testing.

---

## Example: AI Suggestion That Was Rejected

Not every AI suggestion was correct.

One example was an early suggestion to use `https://` for the Keycloak OIDC
issuer. This looked reasonable in theory because production OIDC setups usually
use HTTPS.

However, our local project did not have proper TLS termination and forwarded
header configuration. After applying the change, the browser showed certificate
problems and the Guacamole-Keycloak redirect flow failed.

I tested direct Keycloak login separately, checked the logs, and confirmed that
the problem was the OIDC redirect configuration. The fix was to revert the OIDC
URLs back to `http://` so that all OIDC endpoints used the same scheme as the
local cluster setup.

This confirmed that AI suggestions had to be tested against the real deployment
instead of trusted directly.

---

## Example: Debugging with AI Support

AI was also useful during debugging, but the actual fix still had to be verified
in the cluster.

For example, `kubectl` commands inside the `user-sync` pod failed with:

```text
dial tcp [::1]:8080: connect: connection refused
```

After checking the commands directly inside the pod, the cause was identified as
the `--request-timeout=15s` flag. With the used `kubectl` client version, this
flag broke in-cluster API server discovery. Removing it fixed the issue.

The fix was accepted only after reproducing the failure with the flag and the
success without it.

---

## Final Reflection

AI helped me work faster and understand complex topics, but it was not the final
source of truth.

The real project work included:

- editing Kubernetes manifests
- building Docker images
- applying changes to the cluster
- checking logs
- testing login and failover behavior
- comparing AI suggestions with the actual project state
- correcting wrong or incomplete suggestions

The final architecture, testing results, and trade-offs were based on manual
verification and real behavior in the Kubernetes environment.
