# Campus Pulse | Highly available event registration on AWS

Campus Pulse issues anonymous passes for three college fest events. A single [CloudFormation template](portal.yaml) provisions the two-zone network, web application, private MySQL database, monitoring and test function in Mumbai.

**Verified scale-out** · During the [live AWS test](EVIDENCE.md), target tracking increased desired capacity from **2 → 3 → 4**. All four instances passed load balancer health checks. Eight reads across both zones returned the same count after registration.

## Architecture

```mermaid
flowchart TD
    Users[Students] -->|HTTP 80| ALB[Application Load Balancer]
    Test[Manual Lambda test] --> ALB
    subgraph Web[EC2 Auto Scaling · 2 to 4 instances]
        A[Python server · Zone A]
        B[Python server · Zone B]
    end
    ALB -->|8080| A
    ALB -->|8080| B
    A -->|TLS 3306| DB
    B -->|TLS 3306| DB
    subgraph Private[Private database subnets]
        DB[(MySQL primary)] -->|Synchronous replication| Standby[(Standby in second zone)]
    end
    Web -->|Average CPU| CW[CloudWatch]
    CW -->|7% demo target| Web
```

[Detailed architecture and six pillars](architecture.html) · [Test evidence](EVIDENCE.md)

## Try it locally

Run these commands from the repository root with Python 3.9 or newer. The local version uses disposable SQLite data and requires no AWS credentials.

```bash
python3 rehearse.py --test
python3 rehearse.py
```

Open http://127.0.0.1:8080 and select **Get demo pass**. Stop with Ctrl+C.

> AWS deployment consumes credits or incurs charges. Use synthetic data only. The demo uses public HTTP and anonymous registration. See the cleanup instructions below.

## Live Load Balancing Monitor

Open the portal and select **Test Load Balancing** below the event cards. The monitor makes ten sequential, uncached GET requests to `/counts`. Each response identifies the Availability Zone and the last eight characters of the responding EC2 instance ID. The bars count responses out of ten attempts. Failed requests get their own cards and do not count toward any zone. Each run replaces the previous history.

**Page server** identifies the instance that returned the HTML. **Registration server** identifies the server that last returned counts or a pass. A refresh makes multiple requests, so the same label can repeat even when both zones receive traffic. A single test need not split evenly. Check the ALB target health if one zone is missing repeatedly.

Use the Lambda event `{"monitor":true}` for the same ten reads from AWS. This check creates no passes and does not call the CPU workload. The offline rehearsal has a single local server.

When updating a running stack from two instances, CloudFormation rolls the fleet one instance at a time. It can temporarily add capacity to keep two instances in service. Allow for startup, then verify target health and the monitor on the new instances. This deployment activity is separate from CPU-driven scaling.

## Start the evaluation

1. In Mumbai, open CloudFormation → UC01-CampusPulse → Outputs. Use **Portal**. A completed stack can precede healthy targets. Check EC2 → Target groups → the group named by TargetGroup → Targets for two healthy instances in separate AZs.
2. Open architecture.html in a browser. Show the six pillars below the diagram.
3. Open CloudWatch → Dashboards → UC01-CampusPulse-Pulse. Select the last 30 minutes, refresh every minute. Open EC2 → Auto Scaling groups → Group output → Activity in another tab.
4. Click **Get demo pass** once and note the count. Run **Test Load Balancing** to inspect the responding servers. Refresh to check that the count persists.
5. Run **one** test below. Record baseline, CPU, desired capacity, scaling cause and healthy target count with timestamps. Wait for new instances to boot. Save screenshots outside the stack before cleanup.

## Test options

- AWS CLI and ApacheBench on your laptop with an authorized AWS session and Bash. On Arch, ApacheBench comes with apache. Run `bash demo.sh proof`, then `bash demo.sh load`. After targets stabilize run `bash demo.sh proof` again. Look in evidence/. The CLI uses the currently authenticated account. Compare the stack name and region before running.
- AWS console when TestFunction appears in Outputs. Open that Lambda → Test → use a private event with {} → invoke once. It sends up to four concurrent GETs to this stack's /preview for about 350 seconds. For a registration-only check use {"smoke":true} instead. No schedule, public function URL or AWS API permissions. The result counts status codes. A console timeout may occur while the function continues. Watch the dashboard before retrying.
- On a laptop open load.html locally, paste Portal and click Start once. Leave the page foregrounded. Stop if needed. Browser security may block requests. The counter tracks attempts only. Confirm actual requests in CloudWatch.

Preview calculates a fixed synthetic hash to simulate CPU work without creating fake registrations. Three concurrent computations per web server are allowed, then HTTP 429 protects capacity. This measures a CPU scaling policy, not maximum registration throughput. A high alarm can take multiple one-minute periods. Desired capacity rising is a scaling decision. InService and healthy target counts prove actual capacity. Scale-in is deliberately slower. Never force desired capacity and present it as automatic scaling.

## Recreate only if needed

A running stack needs no redeployment. For a new account with permissions for all template services use Mumbai, CloudFormation → Create stack → Upload portal.yaml → UC01-CampusPulse → keep MultiAZ true → acknowledge IAM → Submit. Alternatively use `bash demo.sh deploy` then `bash demo.sh status`. Use a dedicated authorized role, SSO or CloudShell. Never save credentials in this project. MultiAZ=false is a reduced fallback that fails the full HA requirement.

- The ALB uses both public subnets. Web instances use public IPv4 for outbound package downloads and Secrets Manager. Their only inbound rule permits the ALB security group on 8080. No public SSH. The DB subnets use the VPC local route only. MySQL accepts 3306 from the web group.
- AL2023 installs PyMySQL, downloads the RDS CA and starts a systemd service as nobody. A role can read just the managed DB secret. The Python client verifies the DB certificate. A fresh connection resolves the writer endpoint for each request.
- Health is intentionally independent of MySQL once running. A shared DB outage should not cause fleet-wide replacement. Check /counts for end-to-end health. RDS failover may briefly interrupt writes. Verify the count before retrying a failed submission.
- CloudWatch shows one-minute fleet CPU, desired and in-service capacity, ALB requests and target 5xx, and DB connections. LowCapacity watches for fewer than two healthy hosts. Check CloudFormation Events, ASG Activity and RDS Events for service history. Application logs stay in the instance journal (fest.service), bootstrap output in /var/log/cloud-init-output.log. No direct login or central app log export is enabled.
- This is an exam sandbox. Public HTTP, unauthenticated demo writes, the synthetic endpoint, master DB access and a Python development server are unsuitable for real student records. For production use ACM HTTPS, authentication, a restricted SQL user, throttling, private app subnets with egress, centralized logs and tested backup recovery. Remove /preview and the tester.

## Troubleshooting

| Symptom | Check |
|---|---|
| Portal returns 503 | Target health and bootstrap time. Check ASG Activity for launch failures and EC2 system log for package or IAM errors. |
| /health works but /counts fails | RDS status, secret access, TLS and DB group source. Do not expose port 3306. |
| CPU low | Check ALB RequestCount and preview responses, browser throttling and T3 credits. Use one test client at a time. |
| CPU high but no new targets | Check alarm history, warmup, maximum size, regional vCPU quotas and ASG Activity. |
| Stack fails | Find the first CREATE_FAILED event with a specific service error. Later cancellations are often consequences. |

## Cost and mandatory cleanup

The largest ongoing items include Multi-AZ RDS, EC2/EBS, public IPv4 and ALB hours plus capacity usage. Metrics, alarms, secrets, storage, requests, test compute and data transfer can consume credits too. The four-instance cap limits web capacity only. No NAT gateway is provisioned. Credits are finite.

After the evaluator finishes, save the evidence first. Deletion permanently removes demo records without a final snapshot. Delete only UC01-CampusPulse in CloudFormation or run `bash demo.sh cleanup` and confirm. Wait for DELETE_COMPLETE under Deleted stacks and capture it. If DELETE_FAILED, inspect Events for the named dependency and retry after resolving it. Verify no project ASG, EC2 volumes, ALB, RDS, retained snapshots, dashboard, secret, Lambda or project ENIs remain. Console uploads are outside the stack. Remove only the UC01 template objects identified in the stack template URLs, never a shared bucket. AWS service-linked roles can be shared. Leave unrelated resources untouched. Recheck billing later for delayed usage.

## Offline rehearsal and Git

`python3 rehearse.py --test` uses in-memory HTTP streams and a temporary SQLite database. `python3 rehearse.py` serves a practice portal at http://127.0.0.1:8080 until Ctrl+C. It requires Python 3.9+ and the adjacent trusted template. This adapter cannot verify AWS.
