#!/usr/bin/env bash
set -euo pipefail
export AWS_DEFAULT_REGION=ap-south-1 AWS_PAGER=""
stack=UC01-CampusPulse
cf(){ aws cloudformation "$@"; }
output(){ cf describe-stacks --stack-name "$stack" --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue|[0]" --output text; }
mkdir -p evidence
case "${1:-status}" in
deploy)
  cf validate-template --template-body file://portal.yaml
  cf create-stack --stack-name "$stack" --template-body file://portal.yaml --capabilities CAPABILITY_IAM --tags Key=Project,Value=UC01
  cf wait stack-create-complete --stack-name "$stack";;
status)
  cf describe-stacks --stack-name "$stack" --query 'Stacks[0].[StackStatus,Outputs]' --output json;;
proof|load)
  url=$(output Portal)
  group=$(output Group)
  [[ "$url" == http://*.ap-south-1.elb.amazonaws.com && "$group" == UC01-CampusPulse-* ]] || exit 1
  record(){
    date -u
    curl --fail --max-time 10 -sS "$url/counts"; echo
    aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$group" --query 'AutoScalingGroups[0].{Desired:DesiredCapacity,Instances:Instances[*].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]}' --output json
    aws elbv2 describe-target-health --target-group-arn "$(output TargetGroup)" --query 'TargetHealthDescriptions[*].[Target.Id,TargetHealth.State]' --output table
    aws autoscaling describe-scaling-activities --auto-scaling-group-name "$group" --max-items 8 --query 'Activities[*].[StartTime,StatusCode,Cause]' --output json
    aws rds describe-db-instances --db-instance-identifier "$(output Database)" --query 'DBInstances[0].[Engine,MultiAZ,PubliclyAccessible,StorageEncrypted,AvailabilityZone,SecondaryAvailabilityZone]' --output json
  }
  run=evidence/$(date -u +%Y%m%dT%H%M%SZ)
  record | tee "$run-before.txt"
  if [[ "$1" == load ]]; then
    command -v ab >/dev/null || { echo 'Install ApacheBench first'; exit 1; }
    # One bounded run against the stack output. Never pass a third-party URL.
    ab -t 360 -c 4 "$url/preview" 2>&1 | tee "$run-ab.txt"
    record | tee "$run-after.txt"
  fi;;
cleanup)
  id=$(cf describe-stacks --stack-name "$stack" --query 'Stacks[0].StackId' --output text)
  echo "$id"
  read -rp 'After final demo only. Delete all stack resources and demo records? Type UC01-CampusPulse: ' confirm
  [[ "$confirm" == "$stack" ]] || exit 1
  cf delete-stack --stack-name "$id"
  cf wait stack-delete-complete --stack-name "$id"
  cf describe-stacks --stack-name "$id" --query 'Stacks[0].[StackName,StackStatus,DeletionTime]' --output table | tee evidence/cleanup.txt;;
*) echo 'Use deploy, status, proof, load or cleanup';exit 2;;
esac
