# ClusterManagement Ansible Project - Architecture & Flow Diagrams

## Project Overview

The ClusterManagement Ansible project automates the deployment, configuration, and testing of enterprise server clusters. It handles OS installation, hardware setup, network configuration, and runtime workload execution across multiple server SKUs (G8825Z5, G4826Z5, B8267).

---

## 1. High-Level Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    CLUSTER MANAGEMENT ANSIBLE SYSTEM                        │
└─────────────────────────────────────────────────────────────────────────────┘

┌──────────────────────┐
│   Ansible Control    │
│      Node            │
│  (runs playbooks)    │
└──────────────────────┘
           │
           ├─────────────────────┬─────────────────────┬─────────────────────┐
           │                     │                     │                     │
           ▼                     ▼                     ▼                     ▼
    ┌─────────────┐      ┌─────────────┐      ┌─────────────┐      ┌─────────────┐
    │ G8825Z5 SKU │      │ G4826Z5 SKU │      │ B8267 SKU   │      │Management   │
    │   (Target   │      │   (Target   │      │  (Target    │      │   Server    │
    │   Servers)  │      │   Servers)  │      │  Servers)   │      │  (Artifact  │
    │             │      │             │      │             │      │   Storage)  │
    │  p01-r01-n01│      │mi355xs-1    │      │mi350xs-1    │      │             │
    │  p01-r01-n02│      │             │      │             │      │  Hosts:     │
    │  p01-r01-n03│      │             │      │             │      │  10.99.236.*│
    │  p01-r01-n04│      │             │      │             │      │             │
    └─────────────┘      └─────────────┘      └─────────────┘      └─────────────┘
```

---

## 2. Directory Structure & Components

```
/ClusterManagement/ansible/
│
├── ansible.cfg                          # Ansible configuration
│   └─ inventory: inventories/prod/hosts.ini
│   └─ roles_path: roles/
│
├── inventories/
│   └── prod/
│       ├── hosts.ini                    # Server groups & credentials
│       └── group_vars/                  # Per-group variables
│           ├── G8825Z5.yml              # G8825Z5 configuration
│           ├── G4826Z5.yml              # G4826Z5 configuration
│           ├── B8267.yml                # B8267 configuration
│           └── all.yml                  # Global variables
│
├── playbooks/                           # Main execution playbooks
│   ├── B8267.yml                        # B8267 cluster provisioning
│   ├── G4826Z5.yml                      # G4826Z5 cluster provisioning
│   └── G8825Z5.yml                      # G8825Z5 cluster provisioning
│
├── roles/                               # Reusable automation roles
│   ├── download/                        # Artifact download
│   ├── system_core/                     # Core system setup
│   ├── hardware/                        # Hardware drivers & config
│   ├── network/                         # Network interface setup
│   ├── workload/                        # Container/workload prep
│   └── runtime/                         # Performance testing
│
└── scripts/                             # Standalone shell scripts
    ├── os-install.sh                    # OS installation orchestrator
    ├── pxe-boot.sh                      # PXE boot trigger
    ├── UBB_allLog_collection.sh         # Log collection
    └── UBB_allLog_clear.sh              # Log cleanup
```

---

## 3. Execution Flow Diagram

```
START
  │
  ├─────────────────────────────────────────────────────────────┐
  │                                                             │
  ▼                                                             │
┌──────────────────────────┐                                    │
│  Load Inventory          │                                    │
│  (hosts.ini)             │                                    │
│  + Group Variables       │                                    │
└──────────────────────────┘                                    │
  │                                                             │
  ▼                                                             │
┌──────────────────────────────────────────────────────────────┐
│  Select Target Group (G8825Z5, G4826Z5, or B8267)            │
│  - Define serial: 4 (4 hosts at a time)                      │
│  - Create timestamp for logging                              │
└──────────────────────────────────────────────────────────────┘
  │
  ├─────────────────────────────────────────────────┐
  │       EXECUTION ORDER: 6 SEQUENTIAL ROLES       │
  │                                                 │
  ├─ [1] DOWNLOAD Role (serial)                    │
  │       └─ Fetch ROCm + artifacts from mgmt      │
  │                                                 │
  ├─ [2] SYSTEM_CORE Role (serial)                 │
  │       ├─ Set hostname + identity               │
  │       ├─ Configure GRUB                        │
  │       ├─ Deploy system binaries                │
  │       ├─ Setup cron jobs                       │
  │       ├─ Tune systemd                          │
  │       └─ Configure shell history               │
  │                                                 │
  ├─ [3] HARDWARE Role (serial)                    │
  │       ├─ Configure udev NIC naming             │
  │       ├─ Install NIC drivers (BCM n2200g)      │
  │       └─ Install/setup ROCm                    │
  │                                                 │
  ├─ [4] NETWORK Role (serial)                     │
  │       ├─ Frontend network setup (DHCP/static) │
  │       └─ Backend network setup (RTL8111)       │
  │                                                 │
  ├─ [5] WORKLOAD Role (serial)                    │
  │       ├─ Pull container images                 │
  │       ├─ Extract/prepare workloads             │
  │       ├─ Fix permissions                       │
  │       └─ Reboot if required                    │
  │                                                 │
  └─ [6] RUNTIME Role (serial)                     │
          ├─ Device info collection                │
          ├─ RCCL result parsing                   │
          └─ Optional: Performance testing         │
          (transferbench, rccl pipeline)           │
  │
  ▼
┌──────────────────────────┐
│  Log Results             │
│  - Per host: success/fail│
│  - Timestamp: YYYYMMDD_  │
│    HHMMSS               │
│  - Output: test_logs/    │
└──────────────────────────┘
  │
  ▼
 END
```

---

## 4. Playbook Execution Flow (Detailed)

### Pre-Tasks (All Playbooks)
```
PRE_TASKS:
  │
  ├─ Generate Timestamp
  │   └─ {{ timestamp }} = YYYYMMDD_HHMMSS (run_once: true)
  │
  └─ Ensure Log Directory
      └─ {{ playbook_dir }}/test_logs
          ├─ Owner: $USER
          └─ Group: mctadmins (if mctadmin) or $USER
```

### Role Execution Pattern
```
FOR EACH HOST IN GROUP (serial: 4):
  │
  ├─ Role: download
  │   │
  │   ├─ Detect OS: Ubuntu 22.04 / 24.04 / RHEL 9.6
  │   ├─ Select ROCm installer (rocm-offline-install-7.2)
  │   ├─ Download artifacts list
  │   ├─ Create /opt/artifacts/
  │   └─ Download from mgmt_server_ip
  │
  ├─ Role: system_core
  │   │
  │   ├─ host_identity.yml      → Set hostname
  │   ├─ grub.yml               → Configure boot loader
  │   ├─ deploy_binaries.yml    → Copy system tools
  │   ├─ cron.yml               → Setup scheduled tasks
  │   ├─ systemd_tuning.yml     → Performance tuning
  │   └─ history.yml            → Shell history config
  │
  ├─ Role: hardware
  │   │
  │   ├─ udev_nic_naming.yml    → NIC naming rules
  │   ├─ install_nic_bcm_n2200g.yml → Driver install
  │   └─ install_rocm.yml       → ROCm setup (GPU drivers)
  │
  ├─ Role: network
  │   │
  │   ├─ frontend.yml           → Primary NIC (DHCP/static)
  │   └─ backend.yml            → Secondary NIC (RTL8111)
  │
  ├─ Role: workload
  │   │
  │   ├─ container.yml          → Pull Docker/container images
  │   ├─ extract.yml            → Extract workload binaries
  │   ├─ fix_permissions.yml    → Set ownership/permissions
  │   │
  │   ├─ [CONDITIONAL REBOOT]
  │   │   └─ If kernel or system changes
  │   │
  │   └─ Wait for SSH ready (post-reboot)
  │
  └─ Role: runtime
      │
      ├─ device-info.yml       → Collect device info (GPUs, CPUs)
      ├─ parse-rccl-result.yml → Parse test results
      │
      └─ [OPTIONAL PERFORMANCE TESTS]
          ├─ transferbench.yml          (disabled)
          ├─ transferbench-a2a.yml      (disabled)
          ├─ transferbench-a2a_n.yml    (disabled)
          ├─ transferbench-a2a_n_10.yml (disabled)
          └─ rccl_pipeline.yml          (disabled)
```

---

## 5. PXE Boot & OS Install Flow

```
┌─────────────────────────────────────────────────────────────────┐
│              BOOT & OS INSTALLATION WORKFLOW                    │
└─────────────────────────────────────────────────────────────────┘

START: os-install.sh
  │
  ├─ Read INVENTORY: ../inventories/prod/hosts.ini
  │
  ├─ FOR EACH GROUP (G8825Z5, G4826Z5, B8267):
  │   │
  │   ├─ GET_GROUPS()
  │   │   └─ Extract group names from inventory [headers]
  │   │
  │   ├─ GET_HOSTS(group)
  │   │   └─ Parse all hosts under [group] section
  │   │
  │   ├─ FOR EACH HOST:
  │   │   │
  │   │   ├─ Call ./pxe-boot.sh <hostname>
  │   │   │   │
  │   │   │   ├─ Map hostname → IPMI_IP
  │   │   │   │   ├─ server01 / p01-r01-n01 → 10.99.236.29
  │   │   │   │   └─ server02 / p01-r01-n02 → 10.99.236.63
  │   │   │   │
  │   │   │   ├─ IPMI Boot Setup:
  │   │   │   │   ├─ ipmitool chassis bootdev pxe (EFI boot)
  │   │   │   │   └─ ipmitool chassis power cycle (reboot)
  │   │   │   │
  │   │   │   └─ RETURNS: Server boots from PXE
  │   │   │
  │   │   └─ WAIT_READY(host)
  │   │       ├─ Timeout: 1800s (30 min)
  │   │       ├─ Poll interval: 5s
  │   │       │
  │   │       ├─ CHECK 1: Ping test (ping -c 1)
  │   │       │   └─ if FAIL: wait 5s, retry
  │   │       │
  │   │       └─ CHECK 2: SSH test (ssh mctadmin@host "echo")
  │   │           ├─ if SUCCESS: mark READY, continue
  │   │           └─ if FAIL: wait 5s, retry ping+ssh
  │   │
  │   └─ ALL HOSTS READY for next phase
  │
  ├─ SLEEP 5s (allow settling)
  │
  ├─ LAUNCH ANSIBLE PLAYBOOKS
  │   │
  │   ├─ ansible-playbook \
  │   │    -i inventories/prod/hosts.ini \
  │   │    playbooks/G8825Z5.yml \
  │   │    --vault-password-file ~/.vault_pass
  │   │
  │   └─ [ROLES EXECUTE AS DESCRIBED IN SECTION 4]
  │
  ▼
 END: Cluster fully provisioned & tested
```

---

## 6. Role Dependencies & Sequence Diagram

```
DEPENDENCY CHAIN:
┌─────────────────────────────────────────────────────────────────┐
│                      ROLE EXECUTION ORDER                       │
└─────────────────────────────────────────────────────────────────┘

[1] download
    │   └─ Must run first: Artifacts needed by hardware role
    │
    ▼
[2] system_core
    │   └─ Configure OS fundamentals (hostname, grub, cron)
    │       Required before hardware/network changes
    │
    ▼
[3] hardware
    │   └─ Install drivers (NIC, ROCm)
    │       Cannot run until system_core sets up environment
    │
    ▼
[4] network
    │   └─ Configure network after drivers installed
    │       Depends on hardware role completing NIC setup
    │
    ▼
[5] workload
    │   └─ Pull containers + prepare workloads
    │       Network must be ready for downloads
    │       May trigger reboot for kernel changes
    │
    ▼
[6] runtime
    │   └─ Collect device info & run tests
    │       Must run last after all setup complete
    │
    └─── Produces: test_logs/device_info_*.log
         Produces: test_logs/rccl_result_*.log
```

---

## 7. Inventory & Group Structure

```
hosts.ini LAYOUT:
┌─────────────────────────────────────┐
│ [G8825Z5]                           │
├─────────────────────────────────────┤
│ p01-r01-n01  pod_id=1 rack_id=1     │
│ p01-r01-n02  pod_id=1 rack_id=1     │
│ p01-r01-n03  pod_id=1 rack_id=1     │
│ p01-r01-n04  pod_id=1 rack_id=1     │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ [G4826Z5]        (currently disabled)│
├─────────────────────────────────────┤
│ # mi355xs-1  pod_id=1               │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ [B8267]          (currently disabled)│
├─────────────────────────────────────┤
│ # mi350xs-1  pod_id=1               │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ [all:vars]   (Global Configuration) │
├─────────────────────────────────────┤
│ ansible_python_interpreter=python3  │
│ ansible_user=mctadmin               │
│ ansible_become=true                 │
│ ansible_become_method=sudo           │
│ ansible_become_user=root             │
│ ssh_key_file=~/.ssh/id_rsa          │
└─────────────────────────────────────┘

HOST VARIABLES:
  └─ pod_id:   Physical pod/datacenter (1-N)
  └─ rack_id:  Rack position within pod
  └─ node_id:  Node position within rack
```

---

## 8. Task Execution Details by Role

### Role: download
```
TASKS:
  1. Detect OS type & version
     └─ Ubuntu 22.04 → rocm-offline-install-7.2.run
     └─ Ubuntu 24.04 → rocm-offline-install-7.2.run
     └─ RHEL 9.6     → rocm-offline-install-7.2.run

  2. Build artifact download list
     └─ Base artifacts (defined in group_vars)
     └─ + ROCm installer (OS-specific)

  3. Create /opt/artifacts/ directory structure

  4. Download from management server
     └─ {{ artifact_base_url }}/{{ item }}
     └─ force: no (skip if exists)

  5. Make shell scripts executable
     └─ chmod +x *.sh
```

### Role: system_core
```
TASKS:
  1. host_identity.yml     → /etc/hostname
  2. grub.yml              → /etc/default/grub
  3. deploy_binaries.yml   → Copy custom tools to /usr/local/bin
  4. cron.yml              → Setup cron jobs
  5. systemd_tuning.yml    → Tune systemd-services
  6. history.yml           → Configure shell history
```

### Role: hardware
```
TASKS:
  1. udev_nic_naming.yml
     └─ Create udev rules for consistent NIC naming
     └─ Example: eth0, enp4s0, etc.

  2. install_nic_bcm_n2200g.yml
     └─ Install Broadcom n2200g driver
     └─ Configuration for network adapters

  3. install_rocm.yml
     └─ Run ROCm offline installer
     └─ Setup GPU drivers for MI325X / MI350X / MI355X
     └─ Configure /opt/rocm symlinks
```

### Role: network
```
TASKS:
  1. frontend.yml
     └─ Primary network interface
     └─ DHCP or static IP configuration
     └─ May use Netplan/NetworkManager

  2. backend.yml
     └─ Secondary backend network
     └─ RTL8111 network interface
     └─ Inter-node communication
```

### Role: workload
```
TASKS:
  1. container.yml
     └─ Pull Docker/container images
     └─ Store in local registry

  2. extract.yml
     └─ Extract workload binaries
     └─ Prepare test suites

  3. fix_permissions.yml
     └─ chown: mctadmin:docker
     └─ chmod: 755

  [CONDITIONAL]
  4. Reboot if system changes detected
     └─ Timeout: 600s
     └─ Test: whoami

  5. Wait for SSH after reboot
     └─ Timeout: 60s
     └─ Retries: unlimited (5s interval)
```

### Role: runtime
```
TASKS:
  1. device-info.yml
     └─ Collect GPU info
     └─ Collect CPU topology
     └─ Collect memory info
     └─ Log to: test_logs/device_info_{{ timestamp }}.log

  2. parse-rccl-result.yml
     └─ Parse RCCL test outputs
     └─ Log to: test_logs/rccl_result_{{ timestamp }}.log

  [OPTIONAL - Currently Disabled]
  3. transferbench.yml
  4. transferbench-a2a.yml
  5. transferbench-a2a_n.yml
  6. rccl_pipeline.yml
```

---

## 9. Logging Architecture

```
LOG STRUCTURE:
/ClusterManagement/ansible/test_logs/
├── device_info_<timestamp>.log
│   ├─ GPU device enumeration
│   ├─ GPU firmware versions
│   ├─ CPU info
│   └─ Memory info
│
├── rccl_result_<timestamp>.log
│   ├─ RCCL test results
│   ├─ Bandwidth measurements
│   └─ Latency metrics
│
├── ansible_run_<timestamp>.log
│   ├─ Full playbook output
│   ├─ Per-host execution log
│   └─ Error/warning messages
│
└── [All logs cleared by: UBB_allLog_clear.sh]
    [All logs collected by: UBB_allLog_collection.sh]

TIMESTAMP FORMAT: YYYYMMDD_HHMMSS
  └─ Example: 20260527_173514
```

---

## 10. Hardware Configuration Overview

```
TARGET HARDWARE:

┌────────────────────────────────────────────────────────────┐
│                     G8825Z5 SKU                            │
├────────────────────────────────────────────────────────────┤
│ • CPU:      AMD EPYC 9004 series                           │
│ • GPU:      4x AMD MI325X (128GB HBM3 each)                │
│ • Network:  10x 100GbE (Broadcom n2200g)                   │
│ • Memory:   1TB DRAM                                       │
│ • Storage:  Multiple NVMe SSDs                             │
│ • IPMI:     Baseboard Management Controller                │
│ • Boot:     PXE over 10GbE management network              │
│ • Nodes:    p01-r01-n01, n02, n03, n04 (Pod 1, Rack 1)    │
└────────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────┐
│                     G4826Z5 SKU (Disabled)                 │
├────────────────────────────────────────────────────────────┤
│ • GPU:      AMD MI355X                                     │
│ • Nodes:    mi355xs-1                                      │
└────────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────┐
│                     B8267 SKU (Disabled)                   │
├────────────────────────────────────────────────────────────┤
│ • GPU:      AMD MI350X                                     │
│ • Nodes:    mi350xs-1                                      │
└────────────────────────────────────────────────────────────┘
```

---

## 11. Variable Hierarchy & Overrides

```
VARIABLE PRECEDENCE (highest to lowest):
┌─────────────────────────────────────────────────────────────┐
│ 1. Host variables (hosts.ini)                              │
│    └─ p01-r01-n01 pod_id=1 rack_id=1 node_id=1            │
│
│ 2. Group variables (group_vars/<GROUP>.yml)                │
│    └─ inventories/prod/group_vars/G8825Z5.yml              │
│
│ 3. Common variables (group_vars/all.yml)                   │
│    └─ Shared across all groups                             │
│
│ 4. Role defaults (roles/<role>/defaults/main.yml)          │
│    └─ per-role defaults                                    │
│
│ 5. Role vars (roles/<role>/vars/main.yml)                  │
│    └─ per-role constants                                   │
│
│ 6. Playbook vars (playbooks/*.yml vars:)                   │
│    └─ Per-playbook defaults                                │
│
└─────────────────────────────────────────────────────────────┘

EXAMPLE: artifact_base_url
  ├─ Defined in: group_vars/<GROUP>.yml
  ├─ Example: artifact_base_url: http://10.99.236.1/artifacts
  └─ Used by: download role
```

---

## 12. Command Reference

```
# Run full playbook for G8825Z5 cluster
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml \
  --vault-password-file ~/.vault_pass

# Run only specific role (e.g., system_core)
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml \
  --tags system_core

# Run on specific host
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml \
  --limit p01-r01-n01

# Dry-run (check mode)
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml \
  --check

# Verbose output
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml \
  -vvv

# Run bootstrap scripts
cd scripts
./os-install.sh          # Full PXE boot + Ansible deployment
./pxe-boot.sh p01-r01-n01  # Single host PXE boot
./UBB_allLog_collection.sh  # Collect all test logs
./UBB_allLog_clear.sh       # Clear all test logs
```

---

## 13. Security & Authentication

```
AUTHENTICATION FLOW:

1. SSH Key-based auth (preferred)
   ├─ File: ~/.ssh/id_rsa
   ├─ Public key: ~/.ssh/id_rsa.pub
   └─ Target: mctadmin user account

2. Privilege escalation
   ├─ ansible_become: true
   ├─ ansible_become_method: sudo
   ├─ ansible_become_user: root
   └─ Requires: NOPASSWD sudoers entry

3. Vault encryption (for sensitive data)
   ├─ File: ~/.vault_pass
   ├─ Usage: --vault-password-file ~/.vault_pass
   └─ Encrypted vars: BMC credentials, API keys, etc.

4. IPMI/BMC control
   ├─ Tool: ipmitool
   ├─ Protocol: LAN+
   ├─ Auth: admin / MiTAC00123 (hardcoded in script)
   └─ Commands: chassis bootdev, chassis power
```

---

## 14. Monitoring & Log Collection

```
RUNTIME LOGS:
├─ Ansible stdout        → console + syslog
├─ Per-role logs         → test_logs/
├─ Device info           → device_info_<ts>.log
├─ Test results          → rccl_result_<ts>.log
└─ Custom logs           → Various /var/log files

LOG COLLECTION:
  └─ Scripts:
      ├─ UBB_allLog_collection.sh
      │   └─ Aggregates all test_logs/ files
      │   └─ Creates: logs_<timestamp>.tar.gz
      │
      └─ UBB_allLog_clear.sh
          └─ Removes all test_logs/ files

MONITORING POINTS:
  ├─ GPU health        (via rocm-smi)
  ├─ Network bandwidth (via transferbench - optional)
  ├─ RCCL performance  (via rccl_pipeline - optional)
  └─ Device inventory  (device-info.yml)
```

---

## 15. Common Workflows

### Full Cluster Deployment
```bash
cd /ClusterManagement/ansible/scripts
./os-install.sh
# Automates: PXE boot → OS install → Ansible provisioning
```

### Incremental Update (All Nodes)
```bash
cd /ClusterManagement/ansible
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml
# Re-runs all roles on all nodes
```

### Single Node Troubleshooting
```bash
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml \
  --limit p01-r01-n01 --tags hardware -vvv
# Run only hardware role on n01 with verbose output
```

### Collect All Logs
```bash
cd /ClusterManagement/ansible/scripts
./UBB_allLog_collection.sh
# Creates tarball with all test results
```

---

## Summary

This Ansible project implements a **multi-stage, role-based cluster provisioning framework**:

1. **Boot Stage**: PXE boot & OS installation (via pxe-boot.sh)
2. **Configuration Stage**: 6 sequential roles handle system setup
3. **Verification Stage**: Runtime role collects device info & performance metrics
4. **Logging Stage**: Centralized log collection & management

The architecture supports **multiple SKUs** (hardware variants) with **per-group configuration** while maintaining **consistent execution order** and **comprehensive logging**.
