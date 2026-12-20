# Intel-microcode-installer-for-SteamOS
Self-contained systemd service for SteamOS A/B updates to inject Intel microcode and Intel kernel flags into GRUB custom.cfg


I find it hard to just mash all the things into one description and I like to see a breakdown of what each command does (it also helps someone to undo/uninstall this service and the 3 or 4 total files)
# How it works

We are going to make a backup of the current grub.cfg! No excuses!

`sudo cp /efi/EFI/steamos/grub.cfg /efi/EFI/steamos/grub.cfg.bak`

Then make the .service file that "magically" gets copied over to the new partition

`sudo tee /etc/systemd/system/steamos-intel-ucode.service > /dev/null << 'EOF'`

`[Unit]`

`Description=Update SteamOS GRUB custom.cfg and Intel Microcode`

`After=local-fs.target network-online.target`

`Wants=network-online.target`


`[Service]`

`Type=oneshot`

`ExecStart=/bin/bash -c 'if [ ! -s /efi/EFI/steamos/custom.cfg ] || [ /efi/EFI/steamos/grub.cfg -nt /efi/EFI/steamos/custom.cfg ]; then awk '\''BEGIN { print "set timeout_style=menu\\nset timeout=3\\nset default=\\"SteamOS (Intel Microcode)\\"\\n" } /^menuentry \\x27SteamOS\\x27/ { b=1 } b { c+=gsub(/\\{/,"{"); c-=gsub(/\\}/,"}"); sub(/\\x27SteamOS\\x27/, "\\x27SteamOS (Intel Microcode)\\x27"); sub(/\\$menuentry_id_option \\x27[^\\x27]*\\x27/, "$menuentry_id_option \\x27steamos-intel-ucode\\x27"); gsub(/amd_iommu=off/, "intel_iommu=on"); gsub(/ ?amdgpu\\.lockup_timeout=5000,10000,10000,5000/, ""); gsub(/ ?amdgpu\\.sched_hw_submission=4 amdgpu\\.dcdebugmask=0x20000/, ""); if ($1 == "initrd") { match($0, /^[[:space:]]*/); print substr($0, RSTART, RLENGTH) "search --no-floppy --fs-uuid --set=ucode_dev 6A91-E947"; sub(/\\/boot\\/amd-ucode\\.img/, "($ucode_dev)/intel-ucode.img") } print; if (c==0) exit }'\'' /efi/EFI/steamos/grub.cfg >> /efi/EFI/steamos/custom.cfg; fi; if [ ! -s /esp/intel-ucode.img ]; then pacman -Syw --noconfirm --cachedir /tmp intel-ucode && tar --zstd -xO -f /tmp/intel-ucode-*.pkg.tar.zst boot/intel-ucode.img > /esp/intel-ucode.img && rm -f /tmp/intel-ucode-*.pkg.tar.zst; fi'`


`[Install]`

`WantedBy=multi-user.target`

`EOF`


The breakdown of that monstrous command in ExecStart:

We check to see if "custom.cfg" already exists or not and if it is older or newer than "grub.cfg"

`if [ ! -s /efi/EFI/steamos/custom.cfg ] || [ /efi/EFI/steamos/grub.cfg -nt /efi/EFI/steamos/custom.cfg ]; then`

If "custom.cfg" already exists, the script stops, there is no point in rewriting it and wearing out your SSD, if it does not exist or is older than the "grub.cfg" then we make or add to "custom.cfg"

`    awk ' `

`    BEGIN {`

I added these so I could actually see the GRUB boot menu since stock SteamOS sets the menu to hidden and no timeout making it never respond to me tapping the "Esc" nor "Shift" keys during boot

`        print "set timeout_style=menu"`

`        print "set timeout=3"`

`        print "set default=\"SteamOS (Intel Microcode)\"\n"`

`    }`

No modifications are made to "grub.cfg", only the "SteamOS" boot entry is COPIED from "grub.cfg" into a new file that "grub.cfg" actively looks for called "custom.cfg" that also NEEDS to be in the same folder as "grub.cfg" :rolling_eyes:

`    /^menuentry \x27SteamOS\x27/ { b=1 }`

`    b {`

`        c += gsub(/\{/, "{")`

`        c -= gsub(/\}/, "}")`

We replace in the "custom.cfg" the menu entry name "SteamOS" for "SteamOS (Intel Microcode)"

`        sub(/\x27SteamOS\x27/, "\x27SteamOS (Intel Microcode)\x27")`

We replace in the "custom.cfg" everything in the single quotes after "menuentry_id_option" for "steamos-intel-ucode"

`        sub(/\$menuentry_id_option \x27[^\x27]*\x27/, "$menuentry_id_option \x27steamos-intel-ucode\x27")`

We replace in the "custom.cfg" the "amd_iommu=off" for "intel_iommu=on" because I would like to be able to pass through my Virtual Machines

`        gsub(/amd_iommu=off/, "intel_iommu=on")`

We remove in the "custom.cfg" anything else that says AMD because I am actually using "richstokes/SteamOS-Nvidia-Drivers"

`        gsub(/ ?amdgpu\.lockup_timeout=5000,10000,10000,5000/, "")`

`        gsub(/ ?amdgpu\.sched_hw_submission=4 amdgpu\.dcdebugmask=0x20000/, "")`


`        if ($1 == "initrd") {`

`            match($0, /^[[:space:]]*/)`

We add in the "custom.cfg" the line "search --no-floppy --fs-uuid --set=ucode_dev 6A91-E947" to mount the "/esp" partition

`            print substr($0, RSTART, RLENGTH) "search --no-floppy --fs-uuid --set=ucode_dev 6A91-E947"`

We replace in the "custom.cfg" the "/boot/amd-ucode.img" for "($ucode_dev)/intel-ucode.img" as the "intel-ucode.img" will be installed into the "/esp" partition

`            sub(/\/boot\/amd-ucode\.img/, "($ucode_dev)/intel-ucode.img")`

`        }`

`        print`

`        if (c == 0) exit`

We read only "grub.cfg" and write "custom.cfg"

`    }' /efi/EFI/steamos/grub.cfg > /efi/EFI/steamos/custom.cfg`

`fi`

We check to see if "/esp/intel-ucode.img" exists

`if [ ! -s /esp/intel-ucode.img ]; then`

If "/esp/intel-ucode.img" does Not exist, we download it to the "/tmp" directory

`    pacman -Syw --noconfirm --cachedir /tmp intel-ucode`

We extract the "intel-ucode.img" straight into "/esp/intel-ucode.img"

`    tar --zstd -xO -f /tmp/intel-ucode-*.pkg.tar.zst boot/intel-ucode.img > /esp/intel-ucode.img`

Even though it is the "/tmp" directory, I make it a good habit to delete my leftovers (from past not so great experince of things Not getting cleaned up by any operating system)

`    rm -f /tmp/intel-ucode-*.pkg.tar.zst`

`fi`

`EOF`

If you are asking "Why is this all shoved into one .service file?! This is nuts!" Well I hate leaving a Massive mess around of files everywhere, sure I could've called a shell script saved in the home partition but I think even that is not a wise idea, someone could easily tamper with it and then break their system "So you save it in a folder with a name that starts with a period" ... it is the home folder, it cannot ever be set to read only, I can go into Dolphin and type in the address bar "~/." and it WILL give me a list of "hidden" folders, root can be set to readonly


echo -e "\n\nReload systemd services"

`sudo systemctl daemon-reload`

echo -e "\n\nEnable the service"

`sudo systemctl enable --now steamos-intel-ucode.service`

echo -e "\n\nDoes the service file exist?"

`sudo ls /etc/systemd/system/steamos-intel-ucode.service`

echo -e "\n\nIs the service enabled?"

`sudo systemctl is-enabled steamos-intel-ucode.service`

echo -e "\n\nTouch grub.cfg"

`sudo touch /efi/EFI/steamos/grub.cfg`

echo -e "\n\nDoes custom.cfg exist?"

`sudo ls /efi/EFI/steamos/custom.cfg`

echo -e "\n\nDoes it say status=0 SUCCESS?"

`sudo systemctl status steamos-intel-ucode.service`

echo -e "\n\nDoes intel-ucode.img exist?"

`sudo ls /esp/intel-ucode.img`

echo -e "\n\nIf all of this checks out, reboot at your convience"
