#!/bin/bash

echo -e "\nMake a backup of the current grub.cfg! No excuses!"
sudo cp /efi/EFI/steamos/grub.cfg /efi/EFI/steamos/grub.cfg.bak

echo -e "\n\nMake the .service file that magically gets copied over to the new partition"
sudo tee /etc/systemd/system/steamos-intel-ucode.service > /dev/null << 'EOF'
[Unit]
Description=Update SteamOS GRUB custom.cfg and Intel Microcode
After=local-fs.target network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/bin/bash -c 'if [ ! -s /efi/EFI/steamos/custom.cfg ] || [ /efi/EFI/steamos/grub.cfg -nt /efi/EFI/steamos/custom.cfg ]; then awk '\''BEGIN { print "set timeout_style=menu\\nset timeout=3\\nset default=\\"SteamOS (Intel Microcode)\\"\\n" } /^menuentry \\x27SteamOS\\x27/ { b=1 } b { c+=gsub(/\\{/,"{"); c-=gsub(/\\}/,"}"); sub(/\\x27SteamOS\\x27/, "\\x27SteamOS (Intel Microcode)\\x27"); sub(/\\$menuentry_id_option \\x27[^\\x27]*\\x27/, "$menuentry_id_option \\x27steamos-intel-ucode\\x27"); gsub(/amd_iommu=off/, "intel_iommu=on"); gsub(/ ?amdgpu\\.lockup_timeout=5000,10000,10000,5000/, ""); gsub(/ ?amdgpu\\.sched_hw_submission=4 amdgpu\\.dcdebugmask=0x20000/, ""); if ($1 == "initrd") { match($0, /^[[:space:]]*/); print substr($0, RSTART, RLENGTH) "search --no-floppy --file --set=ucode_dev /intel-ucode.img"; sub(/\\/boot\\/amd-ucode\\.img/, "($ucode_dev)/intel-ucode.img") } print; if (c==0) exit }'\'' /efi/EFI/steamos/grub.cfg > /efi/EFI/steamos/custom.cfg; fi; if [ ! -s /esp/intel-ucode.img ]; then pacman -Syw --noconfirm --cachedir /tmp intel-ucode && tar --zstd -xO -f /tmp/intel-ucode-*.pkg.tar.zst boot/intel-ucode.img >> /esp/intel-ucode.img && rm -f /tmp/intel-ucode-*.pkg.tar.zst; fi'

[Install]
WantedBy=multi-user.target
EOF

echo -e "\n\nReload systemd Services"
sudo systemctl daemon-reload

echo -e "\n\nEnable the service"
sudo systemctl enable --now steamos-intel-ucode.service

echo -e "\n\nIs the service enabled?"
sudo systemctl is-enabled steamos-intel-ucode.service

echo -e "\n\nDoes the service file exist?"
sudo ls /etc/systemd/system/steamos-intel-ucode.service

echo -e "\n\nTouch grub.cfg"
sudo touch /efi/EFI/steamos/grub.cfg

echo -e "\n\nDoes custom.cfg exist?"
sudo ls /efi/EFI/steamos/custom.cfg

echo -e "\n\nDoes it say status=0 SUCESS?"
sudo systemctl status steamos-intel-ucode.service

echo -e "\n\nDoes intel-ucode.img exist?"
sudo ls /esp/intel-ucode.img

echo -e "If it all checks out, reboot at your convience"
