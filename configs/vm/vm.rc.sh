vm-init() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-init"
    echo "Install virtualization packages (libvirt, QEMU/KVM, virt-manager, virt-viewer, guestfs-tools)."
    return 0
  }
  sudo dnf install -y @virtualization virt-manager virt-viewer \
    qemu-kvm qemu-img virt-install virt-top virt-what guestfs-tools
  echo "vm-init complete"
}

vm-create() {
  local version=44
  local netinstall=false
  local vm_name="fedora-vm"
  local ram=8192
  local vcpus=4
  local disk_size=60

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        echo "Usage: vm-create [--netinstall|--net] [--version N]"
        echo "  --netinstall, --net  Use Fedora network installer instead of Live ISO"
        echo "  --version N          Fedora release version (default: 44)"
        echo ""
        echo "Create a Fedora VM (name: fedora-vm, 8GB RAM, 4 vCPUs, 60GB qcow2 disk) in qemu:///session."
        return 0
        ;;
      --netinstall|--net) netinstall=true ;;
      --version) version="$2"; shift ;;
      *) echo "Usage: vm-create [--netinstall] [--version N]"; return 1 ;;
    esac
    shift
  done

  if virsh -c qemu:///session list --all --name | grep -qx "$vm_name"; then
    echo "VM '$vm_name' already exists"; return 1
  fi

  local disk_dir="${XDG_DATA_HOME:-$HOME/.local/share}/libvirt/images"
  local disk="${disk_dir}/${vm_name}.qcow2"
  mkdir -p "$disk_dir"
  local os_variant="fedora-unknown"

  if $netinstall; then
    virt-install --connect qemu:///session --name "$vm_name" --ram "$ram" --vcpus "$vcpus" \
      --disk path="$disk",size="$disk_size",format=qcow2 \
      --location "https://download.fedoraproject.org/pub/fedora/linux/releases/${version}/Everything/x86_64/os/" \
      --network user --graphics spice --os-variant "$os_variant"
  else
    local iso_dir="${XDG_DATA_HOME:-$HOME/.local/share}/libvirt/boot"
    mkdir -p "$iso_dir"
    local iso="${iso_dir}/Fedora-Workstation-Live-${version}-1.7.x86_64.iso"
    if [[ ! -f "$iso" ]]; then
      curl -fLo "$iso" \
        "https://download.fedoraproject.org/pub/fedora/linux/releases/${version}/Workstation/x86_64/iso/Fedora-Workstation-Live-${version}-1.7.x86_64.iso"
    fi
    virt-install --connect qemu:///session --name "$vm_name" --ram "$ram" --vcpus "$vcpus" \
      --disk path="$disk",size="$disk_size",format=qcow2 \
      --cdrom "$iso" --network user --graphics spice \
      --os-variant "$os_variant"
  fi
}

vm-status() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-status"
    echo "List all VMs and their status in qemu:///session."
    return 0
  }
  virsh -c qemu:///session list --all
}

vm-remove() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-remove [vm-name]"
    echo "  vm-name  VM to destroy and undefine (default: fedora-vm)"
    echo ""
    echo "Force-stop a VM and remove its definition and all associated storage."
    return 0
  }
  local vm_name="${1:-fedora-vm}"
  virsh -c qemu:///session destroy "$vm_name" 2>/dev/null
  virsh -c qemu:///session undefine --remove-all-storage "$vm_name"
}

vm-snapshot() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-snapshot [vm-name] [snapshot-name]"
    echo "  vm-name        VM to snapshot (default: fedora-vm)"
    echo "  snapshot-name  Snapshot name (default: snap-YYYYMMDD-HHMMSS)"
    echo ""
    echo "Create a snapshot of a VM."
    return 0
  }
  local vm_name="${1:-fedora-vm}"
  local snap_name="${2:-snap-$(date +%Y%m%d-%H%M%S)}"
  virsh -c qemu:///session snapshot-create-as "$vm_name" "$snap_name"
}

vm-restore() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-restore [vm-name] <snapshot-name>"
    echo "  vm-name        VM to revert (default: fedora-vm)"
    echo "  snapshot-name  Snapshot name to restore (required)"
    echo ""
    echo "Revert a VM to the specified snapshot."
    return 0
  }
  local vm_name="${1:-fedora-vm}"
  local snap_name="$2"
  if [[ -z "$snap_name" ]]; then
    echo "Usage: vm-restore [vm-name] snapshot-name"; return 1
  fi
  virsh -c qemu:///session snapshot-revert "$vm_name" "$snap_name"
}

vm-snapshots() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-snapshots [vm-name]"
    echo "  vm-name  VM to inspect (default: fedora-vm)"
    echo ""
    echo "List all snapshots for a VM."
    return 0
  }
  local vm_name="${1:-fedora-vm}"
  echo "Snapshots for: $vm_name"
  virsh -c qemu:///session snapshot-list "$vm_name"
}

vm-start() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-start [vm-name]"
    echo "  vm-name  VM to start (default: fedora-vm)"
    echo ""
    echo "Start a stopped VM in qemu:///session."
    return 0
  }
  virsh -c qemu:///session start "${1:-fedora-vm}"
}

vm-stop() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-stop [vm-name]"
    echo "  vm-name  VM to stop (default: fedora-vm)"
    echo ""
    echo "Force-stop (destroy) a running VM."
    return 0
  }
  virsh -c qemu:///session destroy "${1:-fedora-vm}"
}

vm-connect() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: vm-connect [vm-name]"
    echo "  vm-name  VM to connect to (default: fedora-vm)"
    echo ""
    echo "Open a graphical console to a VM with virt-viewer."
    return 0
  }
  virt-viewer --connect qemu:///session "${1:-fedora-vm}"
}
