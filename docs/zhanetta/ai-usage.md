# AI Usage — Backend Desktop Layer (Zhanetta Tynymbekova)

My part of the project is the Backend Desktop Layer: the Debian 13 + XFCE +
xrdp container image, its Kubernetes Deployment, Service, autoscaling,
persistent home directories and the validation of scaling and recovery
behaviour. This page documents where AI played a role in that work and where
it did not. It covers only my contribution; the other team members document
their own usage.

Tool: Claude (Anthropic). For most of the project I used the regular Claude
chat for questions and debugging help; in the last one to two weeks I
additionally used Claude Code for the documentation revision and the final
review work described in sections 3 and 4.

I used AI selectively, not as a constant companion. Most of the day-to-day
work — building and rebuilding the image, deploying to the kind cluster,
scaling and recovery testing, writing down results — was ordinary manual work
that did not involve AI at all. I reached for AI in specific situations:
when a topic was completely new to me (PAM internals, seccomp profiles), when
I was stuck on a concrete error, and for review — from quick sanity checks of
single manifests during the project up to a systematic review of the whole
layer before submission.

In the hardest parts of the layer, AI also helped me write code, not only
understand it. The two clearest cases: the PAM configuration for xrdp (the
`xrdp-sesman` PAM file and the `pam_exec` user-creation script), where I had
no prior PAM experience, and the in-cluster NFS storage for shared home
directories (`nfs-server.yaml` with its provisioner RBAC, StorageClass and
fixed-ClusterIP service), which was the most complex manifest of my layer.
In both cases the first draft was created with AI assistance; I then adapted
it, deployed it and checked pods, logs and test results before adopting it.

---

## 1. AI-Assisted Planning

At the start of the desktop backend work I used AI to research and compare
technology options: which desktop environment fits containers best, how 
xrdp works together with a display server inside a
container, and how dynamic Linux user creation could be handled. The research 
results and the final decisions are documented in `setup.md`.

The decisions themselves were made based on the project requirements (Debian
13 base image, horizontal scalability of the backend layer) and on what
actually worked when tested, not on the AI answer alone. A concrete example:
the PAM-based user creation script was planned and implemented first, but
real login testing showed that PAM runs its `auth` phase before the `session`
phase, so the script cannot create an account in time for a user's first
login. Instead of hiding this, the limitation is documented honestly in
`setup.md` and `deployment.md`, and the team's `user-sync` component became
the primary provisioning mechanism, with the PAM script kept only as a
fallback.

## 2. AI-Assisted Debugging

Most problems in this layer were solved the usual way — reading logs,
`kubectl describe`, trial runs. In a few harder cases I additionally used AI
as a debugging hint by describing the symptom or pasting the error output,
and then verified the explanation on the running system:

- **xrdp not starting after container restart** — root cause were stale PID
  files; the fix (cleaning PID files in the entrypoint) was verified with
  `docker restart` and reconnection tests.
- **Unstable XFCE sessions** — analysis pointed to D-Bus; installing
  `dbus-x11` and understanding that `startxfce4` starts the session bus
  itself fixed the sessions and corrected an earlier wrong description in the
  documentation.
- **Scripts failing inside the container although they looked correct** —
  the cause were invisible Windows line endings (CRLF) in the shell scripts,
  since the files were edited on Windows. The fix was a proper shebang plus
  stripping `\r` during the image build (`sed -i 's/\r$//'` in the
  Dockerfile), so the problem cannot come back for any team member.
- **False-positive liveness probe failures under load** — after the HPA
  scaled several deployments at once, `pgrep`-based probes timed out with the
  default 1-second timeout and pods were restarted although xrdp was healthy.
  The fix (probe `timeoutSeconds: 5`, higher `failureThreshold`) was applied
  after reproducing and understanding the behaviour, and the reasoning is
  documented in `deployment.md`.

## 3. AI-Assisted Documentation

The documentation under `docs/zhanetta/` was written by me based on the real
deployment and my own validation runs; all commands, test results and
observed behaviour in those files are actual outputs. AI support was used for
later revision passes — improving structure and wording, keeping the files
consistent with each other after the implementation changed — and for
drafting the troubleshooting guide, which was deliberately limited to failure
modes that actually occurred during the project, so that every entry can be
defended.

## 4. AI-Assisted Code Review

I used AI review in two different ways, matching how the layer evolved.

During the project it took the form of small, targeted checks: when a
manifest or script was about to be finalized, I sometimes asked whether the
configuration had obvious weaknesses or whether a chosen value made sense.
These spot checks fed into the normal, testing-driven iteration of the layer
— the health probes for example went through several rounds (adding probes,
tuning the `failureThreshold`, replacing TCP checks with exec checks on
`xrdp-sesman`, raising the timeout after real false-positive restarts under
load), and hardening steps like pinning the image version, `0700` home
directories and the PodDisruptionBudget were added as I learned about the
corresponding failure scenarios. The driver of these iterations was
always observed behaviour on the cluster; the review questions helped me
double-check conclusions, not replace them.

At the end of the project the review became systematic: before submission I
asked Claude Code for a strict review of the complete layer (image,
manifests, tests, documentation), with the explicit instruction to propose
only technically justified changes and nothing cosmetic. The review confirmed
that the layer was in good shape overall and pointed out a few remaining
polish items (network policy, security context, startup robustness, CI
coverage), which I verified, adjusted where needed and applied as separate
commits — each validated with `kubectl apply --dry-run`, shell syntax checks
and the automated desktop test script.

This verification step proved necessary in practice: one AI-drafted
improvement, a startup readiness check for `xrdp-sesman`, assumed the TCP
control port used by older xrdp versions. On the real cluster the pods went
into `CrashLoopBackOff`, because xrdp 0.10 on Debian 13 uses a unix socket
instead. The check was corrected to wait for the socket and re-verified with
the automated tests — a concrete example of why AI-drafted changes were only
accepted after being deployed and tested.

## 5. Human Implementation and Verification

The implementation and validation of this layer were my work: I built the
desktop image and iterated on it, loaded it into the kind cluster, deployed
and scaled the manifests, and carried out the scaling (1/3/5 replicas),
recovery and RDP/browser session tests on the real environment. Concretely:

- the results recorded in `testing.md`, `persistence.md` and
  `scaling-report.md` are actual observed outputs from these runs, not
  generated text;
- decisions about what to accept, change or reject were mine; AI answers
  that turned out to be wrong or not applicable to our architecture were
  discarded;
- known limitations are documented openly instead of being hidden.