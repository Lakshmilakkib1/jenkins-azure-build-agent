# Azure Jenkins build agent lab
Reuse the existing controller `jenkins-vm`, its VNet and subnet. Provision only a new agent VM, NIC, NSG, NSG association and public IP (explicit outbound connectivity, all inbound except controller private SSH denied). This project does not manage the existing network or resource groups in Terraform. The agent group is created separately. No secrets are included.

## 1. Controller (Ubuntu SSH terminal)
Connect to existing VM via the previous SSH tunnel and check `sudo systemctl is-active jenkins` and `sudo -u jenkins terraform version`. Install Terraform on controller if missing. In this trusted lab, keep at least one built-in executor enabled. Create separate state directory:

```bash
sudo install -d -m 0700 -o jenkins -g jenkins /var/lib/jenkins/terraform-agent-state
```

## 2. Windows PowerShell (from extracted project root)

```powershell
az login
$sub = (az account show --query id -o tsv).Trim()
$region = (az vm show -g rg-jenkins-lab -n jenkins-vm --query location -o tsv).Trim()
$subnet = (az network nic show -g rg-jenkins-lab -n jenkins-nic --query 'ipConfigurations[0].subnet.id' -o tsv).Trim()
$controllerIP = (az network nic show -g rg-jenkins-lab -n jenkins-nic --query 'ipConfigurations[0].privateIPAddress' -o tsv).Trim()
az group create -n rg-jenkins-agent -l $region
az provider register --namespace Microsoft.Compute --wait
az provider register --namespace Microsoft.Network --wait
@{location=$region; existing_subnet_id=$subnet; controller_private_ip=$controllerIP} | ConvertTo-Json | Set-Content -Encoding ascii terraform/agent.auto.tfvars.json
New-Item -ItemType Directory -Force "$HOME/.ssh" | Out-Null
ssh-keygen -t rsa -b 3072 -m PEM -f "$HOME/.ssh/jenkins_build_agent"
Copy-Item "$HOME/.ssh/jenkins_build_agent.pub" terraform/agent.pub
```

If names differ, substitute actual Azure resource names. Keep the private key outside the repository; use a passphrase. Do not overwrite an existing key unintentionally.

## 3. Azure credentials (Windows PowerShell)
Create a new dedicated service principal (requires permission to create applications and role assignments):

```powershell
$sp = az ad sp create-for-rbac --name jenkins-agent-lab-sp --role Contributor --scopes "/subscriptions/$sub/resourceGroups/rg-jenkins-agent" | ConvertFrom-Json
az role assignment create --assignee $sp.appId --role "Network Contributor" --scope $subnet
```

This built-in role permits modifications to the existing subnet, not only joining; use a custom read/join-only role in stricter environments. Do not grant subscription-wide Contributor. The Terraform configuration references the subnet by ID and never manages it. Store $sp.appId, $sp.password, $sp.tenant and $sub in Jenkins Secret text credentials named agent-azure-client-id, agent-azure-client-secret, agent-azure-tenant-id and agent-azure-subscription-id respectively. Display values only privately when needed. Clear shell variables after storing. Do not screenshot secrets. If RBAC assignment fails due to replication delay, retry after verifying the service principal exists.

## 4. Jenkins and GitHub
Install SSH Build Agents, Git, Pipeline, Credentials Binding plugins as needed. Update existing PAT to include the new private repository or create a dedicated Contents read-only PAT. Edit `submitter: 'admin'` in Jenkinsfile to your actual administrator ID. Push the extracted project root (not original controller project) to a new empty private repo `jenkins-azure-build-agent` using git init, git add ., git commit, git branch -M main, git remote add origin and git push -u origin main. Check only the public key and nonsecret configuration are committed.

Create pipeline `provision-azure-agent`, Pipeline script from SCM, Git, new repo HTTPS URL, GitHub username/password credential, */main, Jenkinsfile. Click Build Now once for default plan; refresh for Build with Parameters. Choose apply, review plan (5 resources to add on a fresh lab), approve. Saved plan is applied. Record private IP in outputs. No controller resources should appear in plan.

## 5. Verify agent (Windows PowerShell)

```powershell
az vm get-instance-view -g rg-jenkins-agent -n jenkins-agent-vm --query "instanceView.statuses[].displayStatus" -o table
az vm run-command invoke -g rg-jenkins-agent -n jenkins-agent-vm --command-id RunShellScript --scripts 'set -e; cloud-init status --wait; java -version; git --version; systemctl is-active ssh; ls -ld /home/agentuser/jenkins; cat /etc/ssh/ssh_host_ed25519_key.pub' --query 'value[0].message' -o tsv
```

Verify command output, including status done and Java 21; if failed inspect /var/log/cloud-init-output.log with Run Command. Copy the trusted SSH host PUBLIC key from the Azure control-plane output (not a private key, not the login key). If controller IP changes, update config and apply before reconnecting.

## 6. Configure agent
Add Jenkins credential kind SSH Username with private key, ID azure-agent-ssh, username agentuser, enter directly private key `~/.ssh/jenkins_build_agent` from Windows, passphrase if set. Use System scope if available for node connection. Never upload private key. Manage Jenkins > Nodes > New Node > Permanent Agent, name azure-agent-01, executors 1, remote root /home/agentuser/jenkins, labels azure-agent, usage only matching labels, launch agents via SSH, Host agent private IP from Terraform, port 22, credentials azure-agent-ssh, host verification Manually provided key, paste the SSH host public key from Azure Run Command. Save and check Log for Agent successfully connected and online. Do not disable verification. Agent account is the Azure VM admin (trusted lab only).

## 7. Test
Create second Pipeline `test-azure-agent`, same SCM settings but script path Jenkinsfile.test. Build Now. Verify Running on azure-agent-01, hostname jenkins-agent-vm, whoami agentuser, Java 21, AGENT BUILD SUCCESS, Finished: SUCCESS, and artifact build/result.txt. The job fetches its Jenkinsfile from GitHub and skips checkout in the agent workspace because the sample build is self-contained.

## 8. Cleanup
Save assignment screenshots; stop agent jobs, take node offline and delete node configuration. In provision-azure-agent choose destroy and review that only five agent resources are in plan. Approve. Verify `az resource list -g rg-jenkins-agent -o table` and controller still online. Leave the dedicated empty group or delete it only if verified empty. Optionally remove the dedicated SP role assignments and SP, Jenkins agent credentials, and local key after all cleanup is complete. Keep Terraform state until cleanup is verified. Never run destroy in original controller project. VM and public IP can incur Azure charges; stopping is not equivalent to deleting all billed resources.

Example outputs are illustrative. ZIP and Bash syntax checked; Terraform/Jenkins/Azure execution not performed.
