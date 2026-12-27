# Secure Status API

A small Python API with a pipeline that refuses to deploy insecure code.

```
Pull request -> tests + 4 security scans -> merge -> AWS -> health alerts
```

| Risk | Control |
|---|---|
| Password or key committed to Git | Gitleaks |
| Unsafe code | Semgrep |
| Vulnerable package or base image | Trivy |
| Insecure cloud settings | Checkov |
| Stolen deployment keys | None exist: GitHub uses short-lived OIDC logins |
| Container break-in | Non-root, read-only, all Linux capabilities dropped |
| Open SSH port | None: access is through Session Manager |
| Bad release | Health check with automatic rollback |

## Known limits

HTTP only and one server, reachable from a single IP address. A real service
would add HTTPS, a load balancer, a private network and a second server.

## Evidence

<!-- Add your screenshots here: blocked secret, blocked package, deploy, alert -->

## What I broke and how I fixed it

<!-- Your notes from GUIDE.md go here. Interviewers will ask about these. -->
