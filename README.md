# GhostTask Vulnerability Validator

Automated Blue Team pipeline to test Windows "Gold Images" for **GhostTask** vulnerability (persistence via Task Scheduler Registry injection with EventLog triggers).

This tool creates a disposable lab using **Hyper-V** and **Vagrant**, injects a "Ghost" task (hidden from ``schtasks`` / GUI) into a Windows VM, triggers it via a custom Event Log entry, and verifies if the code execution was successful.

## 🏗 Architecture

* **Orchestrator:** PowerShell + Vagrant (Hyper-V Provider).
* **Attack Vector:** Registry Key manipulation (removing Security Descriptor from Task Tree).
* **Trigger Mechanism:** Windows Event Log (Source: ``GhostTest``, ID: ``777``). This bypasses the need for user interaction/logon.
* **Verification:** Checks for the creation of a proof-of-concept file (``C:\pwned.txt``) while the task remains invisible to standard admin tools.

## 📋 Prerequisites

* **OS:** Windows 10/11 Pro or Enterprise (Host).
* **Hyper-V:** Enabled (``Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All``).
* **Vagrant:** Installed and added to PATH.
* **PowerShell:** Run as Administrator.

## 🚀 Installation

1.  **Clone the repository:**
    ```powershell
    git clone [https://github.com/your-username/ghosttask-validator.git](https://github.com/your-username/ghosttask-validator.git)
    cd ghosttask-validator
    ```

2.  **Add Vagrant Boxes:**
    Place your ``.box`` files (Hyper-V compatible) into the ``boxes/`` directory.
    * Example: ``boxes/win10.box``, ``boxes/winsrv2019.box``.

## 🛠 Usage

### 1. Bootstrap (One-time setup)
Checks system requirements, creates the necessary SMB user for Vagrant, and validates scripts.

```powershell
.\run-pipeline.ps1
On the first run, the script will automatically execute the bootstrap process.

2. Run the Pipeline
The main script will:

Detect all .box files in the boxes/ folder.

Ask you to select a Hyper-V Switch (once).

For each box:

Spin up the VM.

Inject the GhostTask exploit (Step 1).

Reboot the VM to reload the Task Scheduler engine.

Trigger the task via Event Log (Step 2).

Verify if the system is VULNERABLE or RESISTANT.

Destroy the VM.

PowerShell
.\run-pipeline.ps1
📊 Results
Reports are generated in the logs/ directory in CSV format: report_final_YYYYMMDD_HHmm.csv

Verdict Legend:

🔴 VULNERABLE: The hidden task successfully executed code.

🟢 RESISTANT: The OS blocked the task execution or the exploit failed (patched system).

📂 Repository Structure
Plaintext
ghosttask-validator/
├── boxes/               # Place your .box files here
├── logs/                # CSV Reports are saved here
├── scripts/
│   ├── bootstrap.ps1    # Host setup & checks
│   ├── step1-attack.ps1 # Injects malicious registry keys
│   └── step2-verify.ps1 # Triggers event & verifies artifact
├── Vagrantfile          # VM Configuration
└── run-pipeline.ps1     # Main entry point
⚠️ Disclaimer
This tool is for educational and defensive testing purposes only. Use it only on systems you own or have explicit permission to test.