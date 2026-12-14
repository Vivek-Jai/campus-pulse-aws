# UC01 | Three-person live demonstration

**Before speaking** — Open Portal, architecture.html, CloudFormation Outputs, target health, RDS Configuration, CloudWatch and ASG Activity. Capture baseline first. Begin one load test before the architecture explanation so metrics can accumulate.

### Member 1 · Problem, network and infrastructure as code

“During fest registration, one server can get overloaded. We use a single CloudFormation template to reproduce the entire environment. Each of our two zones has a public subnet and an isolated database subnet. Only the load balancer accepts traffic from the internet.”

Show the template resources Network, PublicA/B, PrivateA/B and the three security groups. Trace 80 → 8080 → 3306. Show the actual stack resources. Explain why public IPs on web instances do not authorize inbound traffic.

### Member 2 · Application, data and reliability

“Each click creates an anonymous pass in shared MySQL. A different server can handle the next request without losing previous registrations.”

Register and refresh. Point to the server label, count and two healthy targets. Show RDS Configuration → Multi-AZ, secondary zone and encryption. Explain that the standby handles failover, not read scaling. Show ManageMasterUserPassword and the single-secret role in the template. Never reveal the secret.

### Member 3 · Monitoring, scaling and cleanup

“Our policy tracks average CPU at 7 percent across the group. We start at two and cap at four. The test simulates computational work. The policy decides how many instances to request.”

Compare baseline and current CPU. Show the actual alarm cause in Activity, the change in desired capacity and the healthy targets. If still pending say exactly which step has completed. Explain slower scale-in and T3 credit limits. Show the teardown command without executing until the evaluator finishes.

### Fast viva

- **Why both ALB and ASG?** ALB distributes traffic. ASG launches and replaces instances.
- **What survives a web failure?** Saved passes remain in RDS. An in-flight request might fail. Healthy servers take subsequent traffic.
- **What if an AZ fails?** The other zone can continue serving. RDS can promote its standby. Recovery takes time and available capacity may drop.
- **Why 7%?** It is a demonstration threshold to make scale-out visible. Production targets require measurement against latency and cost.
- **Why no NAT?** Instances use public IPv4 for egress. The database needs no internet route.
- **Why a launch template?** Each replacement boots from the same image, network settings, role and startup script.
- **Why does the graph lag?** Metrics arrive in periods. Alarm evaluation, boot, health checks and warmup add time.
- **How do you prove automatic scaling?** Match CPU and alarm timestamps to the ASG activity cause, then show more healthy targets. A manually changed desired count proves nothing about the CPU policy.
- **What evidence remains after teardown?** Saved screenshots, CLI output, Git history and the deleted stack status.
