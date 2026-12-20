#!/usr/bin/env python3
"""Run PowerShell on the ASU TP lab VMs over WinRM.

Usage:
    pip install pywinrm
    python vm_winrm.py codesys-lab "hostname"
    python vm_winrm.py siemens-lab "Get-Service | Select -First 5"

Lab only. Do not use these credentials on production systems.
"""
import argparse
import sys

try:
    import winrm
except ImportError:
    sys.exit("pywinrm is not installed: pip install pywinrm")

VMS = {
    # name: (ip, transport, user, password)
    "codesys-lab": ("192.168.122.146", "basic", "labadmin", "LabPass2026"),
    "alpha-lab": ("192.168.122.68", "basic", "labadmin", "LabPass2026"),
    "siemens-lab": ("192.168.122.50", "ntlm", "labadmin", "LabPass2026"),
}


def main() -> int:
    p = argparse.ArgumentParser(description="Run PowerShell on a lab VM via WinRM")
    p.add_argument("vm", choices=sorted(VMS))
    p.add_argument("command", help="PowerShell command or script")
    args = p.parse_args()

    ip, transport, user, password = VMS[args.vm]
    session = winrm.Session(
        f"http://{ip}:5985/wsman",
        auth=(user, password),
        transport=transport,
    )
    result = session.run_ps("$ProgressPreference='SilentlyContinue'; " + args.command)
    out = result.std_out.decode(errors="replace")
    err = result.std_err.decode(errors="replace")
    if out:
        print(out, end="" if out.endswith("\n") else "\n")
    if err:
        print(err, file=sys.stderr, end="" if err.endswith("\n") else "\n")
    return result.status_code


if __name__ == "__main__":
    raise SystemExit(main())
