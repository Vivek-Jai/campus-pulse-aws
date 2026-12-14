# UC01 · Live experiment log

14 December 2026 · AWS Mumbai · UC01-CampusPulse · times in IST. Transcribed from the AWS consoles. No simulated metrics are included.

## Provisioning and persistence

- 12:26:28 — stack creation started. 12:45:40 — CREATE_COMPLETE. The subsequent test-function and policy updates both reached UPDATE_COMPLETE.
- RDS Configuration showed Available, MySQL Community, db.t3.micro, encrypted storage, Multi-AZ Yes, primary ap-south-1a and secondary ap-south-1b.
- ASG Activity at 12:45:29 reported initial capacity changing from 0 to 2 in response to the stack constraints. This is baseline provisioning, not scale-out evidence. The target group showed two healthy targets on port 8080, one in each zone.
- The smoke event read [0,0,0] and registered Code Sprint pass A47863B21727. The returned counts became [1,0,0]. All eight subsequent reads returned [1,0,0] across both ap-south-1a and ap-south-1b. This checks shared persistence and routing. No forced database failover was performed.

## Run 1 · 25% CPU

The fixed-target Lambda sent synthetic preview requests for 350 seconds. HTTP 200 = 1,998. HTTP 429 = 209. The handler rejects extra preview work while all three local slots are occupied. CPU briefly peaked around 38% but did not sustain the target. The group stayed at two during this run. CPU credit exhaustion was not independently measured.

## Run 2 · 7% CPU

CloudFormation change preview showed exactly two modifications, Board and Scaling, both without replacement. The fleet and its desired capacity were unchanged in the template. The second run used the same function, workload and duration. This lower target is for classroom demonstration only.

| Time IST | AWS observation |
|---|---|
| 12:58:20 | TargetTracking AlarmHigh entered ALARM and invoked the CPU policy. Desired capacity changed from 2 to 3. |
| 12:58:23 | EC2 launch began for the third instance, ID ending 83c29b. All three later passed target health checks. |
| 13:01:20 | The same alarm triggered the policy again. Desired capacity changed from 3 to 4. |
| 13:01:26 | Fourth instance launch began, ID ending 50b942. |
| Final verification | Activity showed four successful launches. Target group UC01-C-Targe-VZOCBVRHUBI3 had four healthy instances, two per AZ. |

Lambda request 32d9cb5f-a26d-425e-a297-a9c49166c547 returned 1,762 HTTP 200 and 181 HTTP 429 responses. Total 1,943. The preview workload ended. CloudWatch showed CPU near 10% during the sustained load. The automatic actions prove horizontal scale-out. These two runs do not establish an improvement in throughput. The second followed the first closely and the alarm could see recent samples from both.

## Show the evaluator

Open CloudWatch → UC01-CampusPulse-Pulse and select 14 Dec 2026, 07:10–07:40 UTC (12:40–13:10 IST). Compare CPU and desired/in-service capacity. Open EC2 → Auto Scaling groups → UC01-CampusPulse-Fleet-78vP953xwFO1 → Activity. Expand both AlarmHigh causes. The policy name ends in Scaling-Cf9YNtt6NTG3. The current count may drop after load ends. Show these historical events even if capacity has returned to two.

Cleanup is intentionally pending until the evaluation ends. Save screenshots before deleting. The CloudFormation console created three template uploads during creation and updates. Identify those specific portal.yaml objects in the regional cf-templates bucket by their timestamps and contents. Do not delete unrelated objects or the bucket.
