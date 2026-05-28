# Ansible Architecture - Mermaid Diagrams

## 1. Overall System Architecture

```mermaid
graph TB
    subgraph "Control Plane"
        AC["Ansible Control Node<br/>(Playbook Executor)"]
    end
    
    subgraph "Target Infrastructure"
        subgraph "G8825Z5 SKU"
            N1["p01-r01-n01<br/>AMD MI325X"]
            N2["p01-r01-n02<br/>AMD MI325X"]
            N3["p01-r01-n03<br/>AMD MI325X"]
            N4["p01-r01-n04<br/>AMD MI325X"]
        end
        
        subgraph "G4826Z5 SKU (Disabled)"
            N5["mi355xs-1<br/>AMD MI355X"]
        end
        
        subgraph "B8267 SKU (Disabled)"
            N6["mi350xs-1<br/>AMD MI350X"]
        end
    end
    
    subgraph "Management Infrastructure"
        MgmtSvr["Management Server<br/>(10.99.236.1)<br/>- Artifact Storage<br/>- PXE/DHCP<br/>- IPMI Gateway"]
        Vault["Vault Storage<br/>(~/.vault_pass)<br/>Encrypted Credentials"]
    end
    
    AC -->|SSH + Playbooks| N1 & N2 & N3 & N4
    AC -->|IPMI Commands| MgmtSvr
    AC -->|Vault| Vault
    MgmtSvr -->|Artifacts/ISO| N1 & N2 & N3 & N4
    MgmtSvr -->|PXE Boot| N1 & N2 & N3 & N4
```

---

## 2. Playbook Execution Flow

```mermaid
flowchart LR
    Start([START]) --> LoadInv["Load Inventory<br/>(hosts.ini)"]
    LoadInv --> SelectGrp["Select Target Group<br/>(G8825Z5/G4826Z5/B8267)"]
    SelectGrp --> GenTS["Generate Timestamp<br/>(YYYYMMDD_HHMMSS)"]
    GenTS --> MkLog["Create Log Directory<br/>(test_logs/)"]
    
    MkLog --> Role1["[1] download"]
    Role1 --> Role2["[2] system_core"]
    Role2 --> Role3["[3] hardware"]
    Role3 --> Role4["[4] network"]
    Role4 --> Role5["[5] workload"]
    Role5 --> Role6["[6] runtime"]
    
    Role6 --> LogRx["Log Results<br/>(test_logs/*.log)"]
    LogRx --> End([END])
    
    style Role1 fill:#e1f5ff
    style Role2 fill:#f3e5f5
    style Role3 fill:#fff3e0
    style Role4 fill:#e8f5e9
    style Role5 fill:#ffe0b2
    style Role6 fill:#f1f8e9
```

---

## 3. Role Dependency Chain

```mermaid
graph TD
    A["<b>[1] download</b><br/>Fetch ROCm + Artifacts<br/>from Management Server"]
    
    B["<b>[2] system_core</b><br/>Hostname, GRUB, Cron,<br/>Systemd Tuning"]
    
    C["<b>[3] hardware</b><br/>NIC Drivers, ROCm Setup,<br/>udev Rules"]
    
    D["<b>[4] network</b><br/>Frontend + Backend<br/>Network Config"]
    
    E["<b>[5] workload</b><br/>Containers, Workload Prep,<br/>Optional Reboot"]
    
    F["<b>[6] runtime</b><br/>Device Info, RCCL Tests,<br/>Performance Metrics"]
    
    A --> B
    B --> C
    C --> D
    D --> E
    E --> F
    
    F -.->|Produces Logs| G["test_logs/"]
    
    style A fill:#e3f2fd
    style B fill:#f3e5f5
    style C fill:#fff3e0
    style D fill:#e8f5e9
    style E fill:#ffe0b2
    style F fill:#f1f8e9
    style G fill:#eceff1
```

---

## 4. PXE Boot & Installation Flow

```mermaid
flowchart TD
    Start([os-install.sh]) --> ReadInv["Parse Inventory<br/>(hosts.ini)"]
    ReadInv --> GetGrps["Extract Groups:<br/>[G8825Z5], [G4826Z5], [B8267]"]
    
    GetGrps --> ForGrp["FOR EACH GROUP"]
    
    ForGrp --> GetHosts["Get Hosts from Group"]
    GetHosts --> ForHost["FOR EACH HOST"]
    
    ForHost --> PXE["pxe-boot.sh &lt;hostname&gt;<br/>├─ Map hostname → IPMI IP<br/>├─ ipmitool chassis bootdev pxe<br/>└─ ipmitool chassis power cycle"]
    
    PXE --> Wait["wait_ready() Function<br/>Timeout: 1800s (30 min)<br/>Poll: 5s interval"]
    
    Wait --> Ping{"Ping<br/>Success?"}
    Ping -->|No| WaitPing["Sleep 5s, Retry"]
    WaitPing --> Ping
    
    Ping -->|Yes| SSH{"SSH<br/>Ready?"}
    SSH -->|No| WaitSSH["Sleep 5s, Retry Ping+SSH"]
    WaitSSH --> Ping
    
    SSH -->|Yes| Ready["✓ Host Ready<br/>Continue to next host"]
    Ready --> Sleep5["Sleep 5s (settling)"]
    
    Sleep5 --> AllReady{"All Hosts<br/>Ready?"}
    AllReady -->|No| ForHost
    AllReady -->|Yes| AnsibleDeploy["Launch Ansible<br/>ansible-playbook playbooks/G8825Z5.yml"]
    
    AnsibleDeploy --> ExecRoles["Execute 6 Roles<br/>(download → system_core → hardware<br/>→ network → workload → runtime)"]
    
    ExecRoles --> End([Cluster Fully Provisioned])
    
    style PXE fill:#ffe0b2
    style Wait fill:#fff9c4
    style Ready fill:#c8e6c9
    style AnsibleDeploy fill:#bbdefb
    style ExecRoles fill:#e1bee7
```

---

## 5. Download Role Execution

```mermaid
flowchart TD
    Start["download role<br/>START"] --> DetectOS["Detect OS Type<br/>& Version"]
    
    DetectOS --> OS{OS Type?}
    
    OS -->|Ubuntu 22.04| ROCm22["rocm-offline-install-7.2-ubuntu2204.run"]
    OS -->|Ubuntu 24.04| ROCm24["rocm-offline-install-7.2-ubuntu2404.run"]
    OS -->|RHEL 9.6| ROCmRHEL["rocm-offline-install-7.2-rhel96.run"]
    
    ROCm22 --> BuildList["Build Download Artifact List<br/>├─ Base artifacts<br/>└─ + ROCm installer"]
    
    ROCm24 --> BuildList
    ROCmRHEL --> BuildList
    
    BuildList --> MkDir["Create /opt/artifacts/<br/>directory structure"]
    
    MkDir --> Download["Download all artifacts<br/>from Management Server<br/>(artifact_base_url)"]
    
    Download --> Chmod["chmod +x *.sh<br/>(make scripts executable)"]
    
    Chmod --> End["download role<br/>END"]
    
    style DetectOS fill:#e0f2f1
    style ROCm22 fill:#b2dfdb
    style ROCm24 fill:#b2dfdb
    style ROCmRHEL fill:#b2dfdb
    style Download fill:#a5d6a7
```

---

## 6. System Core Role Tasks

```mermaid
flowchart TD
    Start["system_core role<br/>START"] --> Task1["host_identity.yml<br/>Set /etc/hostname<br/>Configure FQDN"]
    
    Task1 --> Task2["grub.yml<br/>Edit /etc/default/grub<br/>Configure bootloader<br/>params"]
    
    Task2 --> Task3["deploy_binaries.yml<br/>Copy custom tools<br/>to /usr/local/bin/"]
    
    Task3 --> Task4["cron.yml<br/>Setup cron jobs<br/>for periodic tasks"]
    
    Task4 --> Task5["systemd_tuning.yml<br/>Tune systemd services<br/>Performance optimization"]
    
    Task5 --> Task6["history.yml<br/>Configure shell history<br/>User environment"]
    
    Task6 --> End["system_core role<br/>END"]
    
    style Task1 fill:#c8e6c9
    style Task2 fill:#a5d6a7
    style Task3 fill:#81c784
    style Task4 fill:#66bb6a
    style Task5 fill:#4caf50
    style Task6 fill:#388e3c
```

---

## 7. Hardware Role - Driver Installation

```mermaid
flowchart TD
    Start["hardware role<br/>START"] --> Task1["udev_nic_naming.yml<br/>Create udev rules<br/>├─ Persistent NIC naming<br/>├─ Example: enp4s0, eth0<br/>└─ Survives reboot"]
    
    Task1 --> Task2["install_nic_bcm_n2200g.yml<br/>Install NIC drivers<br/>├─ Broadcom n2200g<br/>├─ 10x100GbE support<br/>└─ Configure adapters"]
    
    Task2 --> Task3["install_rocm.yml<br/>Install ROCm Stack<br/>├─ Run offline installer<br/>├─ GPU driver setup<br/>├─ Setup /opt/rocm<br/>└─ hipcc, rocm-smi tools"]
    
    Task3 --> End["hardware role<br/>END"]
    
    style Start fill:#fff3e0
    style Task1 fill:#ffe0b2
    style Task2 fill:#ffcc80
    style Task3 fill:#ffb74d
    style End fill:#ff9800
```

---

## 8. Network Role Configuration

```mermaid
flowchart TD
    Start["network role<br/>START"] --> Task1["frontend.yml<br/>Primary Interface Setup<br/>├─ Interface: Primary NIC<br/>├─ DHCP or Static IP<br/>├─ Gateway config<br/>└─ DNS nameservers"]
    
    Task1 --> Task2["backend.yml<br/>Backend Network Setup<br/>├─ Interface: RTL8111<br/>├─ Secondary/private net<br/>├─ Inter-node communication<br/>└─ No external routing"]
    
    Task2 --> End["network role<br/>END"]
    
    style Task1 fill:#e1f5fe
    style Task2 fill:#b3e5fc
    style End fill:#81d4fa
```

---

## 9. Workload & Runtime Roles

```mermaid
flowchart TD
    Start["workload role<br/>START"] --> Task1["container.yml<br/>Pull Container Images<br/>├─ From registry<br/>├─ Store locally<br/>└─ Verify checksums"]
    
    Task1 --> Task2["extract.yml<br/>Extract Workload Binaries<br/>├─ Unpack test suites<br/>├─ RCCL benchmarks<br/>└─ transferbench tools"]
    
    Task2 --> Task3["fix_permissions.yml<br/>Fix Ownership<br/>├─ chown mctadmin:docker<br/>├─ chmod 755<br/>└─ Verify structure"]
    
    Task3 --> Reboot{Reboot<br/>Needed?}
    Reboot -->|Yes| RebootNode["Reboot System<br/>├─ Timeout: 600s<br/>├─ Test: whoami<br/>└─ Wait for SSH"]
    Reboot -->|No| End
    
    RebootNode --> End["workload role<br/>END"]
    
    End --> Start2["runtime role<br/>START"]
    
    Start2 --> RT1["device-info.yml<br/>Collect Hardware Info<br/>├─ GPU enumeration<br/>├─ GPU firmware versions<br/>├─ CPU topology<br/>└─ Memory info"]
    
    RT1 --> RT2["parse-rccl-result.yml<br/>Parse Test Results<br/>├─ Bandwidth metrics<br/>├─ Latency metrics<br/>└─ Error checking"]
    
    RT2 --> RT3["Optional Tests<br/>(currently disabled)<br/>├─ transferbench.yml<br/>├─ transferbench-a2a.yml<br/>├─ rccl_pipeline.yml<br/>└─ More variants"]
    
    RT3 --> RTEnd["runtime role<br/>END"]
    
    RTEnd --> Logs["Generate Logs<br/>├─ device_info_&lt;ts&gt;.log<br/>├─ rccl_result_&lt;ts&gt;.log<br/>└─ ansible_run.log"]
    
    style Task1 fill:#ffe0b2
    style Task2 fill:#ffcc80
    style Task3 fill:#ffb74d
    style Reboot fill:#ffa726
    style RebootNode fill:#ff9800
    style RT1 fill:#f1f8e9
    style RT2 fill:#dcedc8
    style RT3 fill:#c5e1a5
    style RTEnd fill:#aed581
    style Logs fill:#9ccc65
```

---

## 10. Inventory & Host Grouping

```mermaid
graph TB
    Inv["hosts.ini<br/>(Ansible Inventory)"]
    
    Inv --> G1["[G8825Z5]<br/>Active Cluster"]
    Inv --> G2["[G4826Z5]<br/>Disabled"]
    Inv --> G3["[B8267]<br/>Disabled"]
    Inv --> GAll["[all:vars]<br/>Global Config"]
    
    G1 --> N1["p01-r01-n01<br/>pod_id=1<br/>rack_id=1<br/>node_id=1"]
    G1 --> N2["p01-r01-n02<br/>pod_id=1<br/>rack_id=1<br/>node_id=2"]
    G1 --> N3["p01-r01-n03<br/>pod_id=1<br/>rack_id=1<br/>node_id=3"]
    G1 --> N4["p01-r01-n04<br/>pod_id=1<br/>rack_id=1<br/>node_id=4"]
    
    G2 --> MI5["mi355xs-1"]
    G3 --> MI3["mi350xs-1"]
    
    GAll --> Auth["ansible_user: mctadmin<br/>ansible_become: sudo<br/>ssh_key_file: ~/.ssh/id_rsa"]
    
    style G1 fill:#c8e6c9
    style G2 fill:#ffccbc
    style G3 fill:#ffccbc
    style GAll fill:#e1f5fe
    style Auth fill:#f3e5f5
```

---

## 11. Logging & Artifact Structure

```mermaid
graph TD
    BasePath["/ClusterManagement/ansible/"]
    
    BasePath --> Playbooks["playbooks/"]
    BasePath --> Roles["roles/ (6 roles)"]
    BasePath --> Inventories["inventories/prod/"]
    BasePath --> Scripts["scripts/"]
    BasePath --> Logs["test_logs/"]
    
    Logs --> L1["device_info_&lt;timestamp&gt;.log<br/>GPU/CPU inventory"]
    Logs --> L2["rccl_result_&lt;timestamp&gt;.log<br/>Performance metrics"]
    Logs --> L3["ansible_run_&lt;timestamp&gt;.log<br/>Full playbook output"]
    
    Scripts --> S1["os-install.sh<br/>Full deployment"]
    Scripts --> S2["pxe-boot.sh<br/>PXE trigger"]
    Scripts --> S3["UBB_allLog_collection.sh<br/>Log aggregation"]
    Scripts --> S4["UBB_allLog_clear.sh<br/>Log cleanup"]
    
    style Logs fill:#fff9c4
    style L1 fill:#ffeb3b
    style L2 fill:#fdd835
    style L3 fill:#fbc02d
    style Scripts fill:#c8e6c9
```

---

## 12. Serial Execution Pattern

```mermaid
timeline
    title Parallel Execution with Serial=4
    
    Time 1:
        Node 1: Role[1]
        Node 2: Role[1]
        Node 3: Role[1]
        Node 4: Role[1]
    
    Time 2:
        Node 1: Role[2]
        Node 2: Role[2]
        Node 3: Role[2]
        Node 4: Role[2]
    
    Time 3:
        Node 1: Role[3]
        Node 2: Role[3]
        Node 3: Role[3]
        Node 4: Role[3]
    
    Time 4:
        Node 1: Role[4]
        Node 2: Role[4]
        Node 3: Role[4]
        Node 4: Role[4]
    
    Time 5:
        Node 1: Role[5]
        Node 2: Role[5]
        Node 3: Role[5]
        Node 4: Role[5]
    
    Time 6:
        Node 1: Role[6]
        Node 2: Role[6]
        Node 3: Role[6]
        Node 4: Role[6]
```

---

## 13. Variable Precedence Hierarchy

```mermaid
graph TD
    A["Playbook vars<br/>(playbooks/G8825Z5.yml)"]
    B["Role defaults<br/>(roles/&lt;role&gt;/defaults/)"]
    C["Role vars<br/>(roles/&lt;role&gt;/vars/)"]
    D["Common variables<br/>(group_vars/all.yml)"]
    E["Group variables<br/>(group_vars/G8825Z5.yml)"]
    F["Host variables<br/>(hosts.ini)"]
    
    F -->|Override| E
    E -->|Override| D
    D -->|Override| C
    C -->|Override| B
    B -->|Override| A
    
    style F fill:#ffcdd2
    style E fill:#ffb3ba
    style D fill:#ff8a9b
    style C fill:#ff6078
    style B fill:#ff3860
    style A fill:#d91e63
```

---

## 14. Connectivity Matrix

```mermaid
graph LR
    Ctrl["Ansible<br/>Control Node<br/>(Control Host)"]
    
    Mgmt["Management<br/>Server<br/>(10.99.236.1)"]
    
    subgraph Cluster["Target Nodes (G8825Z5)"]
        N1["N01<br/>(10.99.236.101)"]
        N2["N02<br/>(10.99.236.102)"]
        N3["N03<br/>(10.99.236.103)"]
        N4["N04<br/>(10.99.236.104)"]
    end
    
    Ctrl -->|SSH Port 22<br/>mctadmin user| N1 & N2 & N3 & N4
    Ctrl -->|IPMI Cmds| Mgmt
    Mgmt -->|PXE/DHCP| N1 & N2 & N3 & N4
    Mgmt -->|Artifact Storage| N1 & N2 & N3 & N4
    N1 -.->|Backend Net| N2 & N3 & N4
    N2 -.->|Backend Net| N1 & N3 & N4
    N3 -.->|Backend Net| N1 & N2 & N4
    N4 -.->|Backend Net| N1 & N2 & N3
    
    style Ctrl fill:#bbdefb
    style Mgmt fill:#fff9c4
    style N1 fill:#c8e6c9
    style N2 fill:#c8e6c9
    style N3 fill:#c8e6c9
    style N4 fill:#c8e6c9
```

---

## 15. Execution Timeline (Sequential)

```mermaid
gantt
    title Full Cluster Deployment Timeline
    dateFormat YYYY-MM-DD HH:mm
    
    section Pre-Tasks
    PXE Boot & Wait      :pb, 2025-01-01 08:00, 40m
    
    section Role 1
    download            :r1, 2025-01-01 08:40, 15m
    
    section Role 2
    system_core         :r2, 2025-01-01 08:55, 20m
    
    section Role 3
    hardware            :r3, 2025-01-01 09:15, 25m
    
    section Role 4
    network             :r4, 2025-01-01 09:40, 10m
    
    section Role 5
    workload            :r5, 2025-01-01 09:50, 30m
    Reboot              :rb, 2025-01-01 10:20, 5m
    
    section Role 6
    runtime             :r6, 2025-01-01 10:25, 20m
    
    section Total
    Complete            :done, 2025-01-01 10:45, 1m
```

---

## Key Characteristics

| Aspect | Value |
|--------|-------|
| **Execution Model** | Serial=4 (4 nodes parallel per role) |
| **Role Count** | 6 sequential roles |
| **Target Groups** | G8825Z5 (active), G4826Z5/B8267 (disabled) |
| **Nodes per Group** | 4 nodes (p01-r01-n01 to n04) |
| **Authentication** | SSH key + sudo (password-less) |
| **Encryption** | Vault-based secrets |
| **Estimated Time** | ~45-60 min per node (parallel execution faster) |
| **Log Location** | ./test_logs/ |
| **Reboot Policy** | Conditional (system changes only) |

