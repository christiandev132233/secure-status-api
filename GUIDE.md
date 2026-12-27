# Build guide

Work through one stage per session. Each has commands, a **checkpoint** and
something to **break**. Don't move on until the checkpoint passes.

All the code is already here. Before you run a file, open it and read the
comments: you should be able to say what it does.

---

## Stage 0: Set up (45 min)

Use Linux, macOS, or WSL2 (Ubuntu) on Windows. Install:

- [Docker](https://docs.docker.com/get-started/get-docker/)
- [GitHub CLI](https://cli.github.com)
- [Terraform](https://developer.hashicorp.com/terraform/install) 1.10 or newer
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) 2.32 or newer
- Python 3.13, Git, `jq` and `curl`

**Checkpoint:** these all print a version.

```bash
docker run --rm hello-world
gh --version; terraform version; aws --version; python3 --version; jq --version
```

---

## Stage 1: Run the app (1 hour)

Read `app/main.py`, `tests/test_app.py` and `Dockerfile`. Then, from the
project folder:

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
pytest -v
```

Now run it in Docker:

```bash
docker build -t secure-status-api .
docker run --rm -d --name status -p 8080:8080 secure-status-api
curl localhost:8080/health
docker exec status whoami
```

**Checkpoint:** you see `{"status":"ok"}`, and `whoami` prints `appuser`, not `root`.

**Break it:** in `app/main.py`, change `"ok"` to `"broken"` and run `pytest`.
Read the failure, then change it back.

Clean up: `docker stop status`

---

## Stage 2: Turn on the pipeline (1 hour)

Read `.github/workflows/pipeline.yml`. Then:

```bash
gh auth login
git init -b main
git add .
git commit -m "First version"
gh repo create secure-status-api --public --source . --push
gh run watch
```

The repo is public so that branch rules are free. Never put a secret in it.

**Checkpoint:** five green jobs. `Deploy to AWS` is skipped, which is correct for now.

Now protect `main`. On GitHub: **Settings > Rules > Rulesets > New branch ruleset**

1. Set enforcement to **Active** and target the **default branch**.
2. Tick **Require a pull request before merging** (0 approvals, as you work alone).
3. Tick **Require status checks to pass** and add the five green jobs.

> A scan can fail on code that passed yesterday, because new vulnerabilities
> are published daily. Read what it found and update the version it names.
> That is a normal DevSecOps task.

---

## Stage 3: Attack your own pipeline (1 to 2 hours)

This is the heart of the project. Take a screenshot of each blocked pull request.

**Attack 1: leak a (fake) AWS key**

```bash
git switch -c leak-test
python3 -c "import random; print('key = \"AK' + 'IA' + ''.join(random.choices('ABCDEFGHIJKLMNOPQRSTUVWXYZ234567', k=16)) + '\"')" > oops.py
git add oops.py && git commit -m "Leak test" && git push -u origin leak-test
gh pr create --fill
gh pr checks --watch
```

**Checkpoint:** the secret scan fails. Now delete the file, commit and push again.
It *still* fails, because the key is in Git history. In real life you would
revoke the key first, then clean up.

```bash
gh pr close leak-test --delete-branch
```

**Attack 2: add a vulnerable package**

```bash
git switch main && git switch -c vuln-test
echo "urllib3==1.24.1" >> requirements.txt
git commit -am "Vulnerable package test" && git push -u origin vuln-test
gh pr create --fill
gh pr checks --watch
```

**Checkpoint:** the Trivy job fails and names the CVE and the fixed version.
Close it: `gh pr close vuln-test --delete-branch`

**Attack 3: do it yourself.** On a new branch, set `encrypted = false` in
`terraform/server.tf`. Which job catches it, and what is the check's ID?

---

## Stage 4: Build the AWS side (2 hours)

**Protect your account first**

1. Turn on MFA for the root user.
2. In **IAM**, create a user for yourself with the `AdministratorAccess` policy
   and MFA. Use it from now on instead of root.
3. In **Billing > Budgets**, create a small monthly cost budget with email alerts.

> **This stage can cost money.** The server, its disk and its public IP address
> are charged while they exist, unless your free credits cover them. A budget
> only warns you; it doesn't stop spending. Destroy everything when you finish
> a session.

Read the files in `terraform/`. Then log in and get the values you need:

```bash
aws login
aws sts get-caller-identity
curl -4 https://checkip.amazonaws.com
gh api "repos/$(gh repo view --json nameWithOwner --jq .nameWithOwner)/actions/oidc/customization/sub" --jq .sub_claim_prefix
```

The last command prints your repo's identity, like `repo:name@123/secure-status-api@456`.
Many older tutorials leave out those numbers, and login fails on new repos.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # put your three values in it
terraform init
terraform fmt
terraform validate
terraform plan
```

Read the plan. When you understand what it will create, run `terraform apply`.

**Checkpoint:** apply finishes and prints an `app_url`. The page won't load yet,
because nothing is deployed. Confirm the subscription email from AWS. You'll
also get a "down" alert, which is right: there is no app yet.

---

## Stage 5: Deploy (1 hour)

From the project folder (`cd ..`):

```bash
./scripts/save-github-variables.sh
gh variable list
git switch main && git pull
git switch -c first-deploy
git add terraform/.terraform.lock.hcl
git commit -m "Pin Terraform provider versions"
git push -u origin first-deploy
gh pr create --fill
gh pr checks --watch
gh pr merge --squash --delete-branch
gh run watch
```

**Checkpoint:** `/version` shows the same commit as `git rev-parse origin/main`.

```bash
curl "$(terraform -chdir=terraform output -raw app_url)/version"
git fetch && git rev-parse origin/main
```

No AWS key is stored anywhere in GitHub. Be ready to explain how that works.

---

## Stage 6: Cause an incident (1 hour)

In the AWS console: **EC2 > your instance > Connect > Session Manager**. Then:

```bash
sudo docker ps
sudo docker stop app
```

Wait about 5 minutes for the email. Investigate as if you didn't know the cause:

```bash
sudo docker ps -a
sudo docker inspect app --format '{{.State.Status}} {{.State.ExitCode}}'
systemctl list-timers report-health.timer
```

The app's logs are in **CloudWatch > Log groups > /secure-status-api**.
Fix it with `sudo docker start app`.

**Checkpoint:** you get a "down" email, then an "OK" email. Write half a page:
what happened, the impact, how you found it, the fix, and how to prevent it.

---

## Every time you finish

```bash
gh variable delete AWS_ROLE_ARN          # makes the pipeline skip deploys
terraform -chdir=terraform destroy
```

Check in the EC2 console that no instance is left. To carry on another day, run
`terraform apply` in the `terraform` folder, then
`./scripts/save-github-variables.sh` from the project folder, then merge any
small change to deploy again.

---

## When something fails

| Problem | Look at |
|---|---|
| `port is already allocated` | Something else uses 8080. Use `-p 8081:8080` |
| Terraform: no valid credentials | Run `eval "$(aws configure export-credentials --format env)"`. If they expire, open a new terminal, run `aws login`, then repeat it |
| Terraform: no matching VPC | Your account has no default VPC. Run `aws ec2 create-default-vpc --region eu-west-1` |
| Terraform: OIDC provider already exists | Your account has one from another project. Bring it in with `terraform import` |
| Deploy: `Not authorized to perform sts:AssumeRoleWithWebIdentity` | `github_sub_prefix` doesn't match your repo. Run the stage 4 command again |
| Deploy: `InvalidInstanceId` | The server isn't ready. Wait 3 minutes and re-run the job |
| The app page times out | Your home IP changed. Update `terraform.tfvars` and apply |
| `docker: command not found` on the server | Setup failed. Read `/var/log/cloud-init-output.log` |

Read the **first** error in a log, not the last. Give each one 30 minutes
before you ask for help.

---

## Make it yours

Pick one, so the project isn't only a copy of this kit:

- Move Terraform state to an encrypted S3 bucket with locking
- Add HTTPS with a load balancer and a domain
- Generate an SBOM and sign the image with Cosign
- Add a `terraform plan` that comments on pull requests

## Interview questions you should now be able to answer

1. Why scan the exact image you deploy, instead of building it again?
2. Why is OIDC safer than an access key saved in GitHub?
3. Why pin an action to a commit SHA instead of `v1`?
4. A key was pushed to GitHub. What do you do first?
5. Trivy finds a critical CVE with no fix yet. Do you block the release?
