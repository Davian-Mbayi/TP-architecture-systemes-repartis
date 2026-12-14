# Cree oreade-adm, oreade-n1 et oreade-n2 (Debian 12, installation automatique).
# Le mot de passe est demande au lancement : il sert pour "oreade" et pour "root".
param(
    [string]$Iso = "$env:USERPROFILE\Downloads\debian-12.0.0-amd64-netinst.iso",
    [switch]$TemplatesOnly   # genere seulement les modeles, sans creer de VM
)

$vbox = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
$tpl = "$env:ProgramFiles\Oracle\VirtualBox\UnattendedTemplates"
$work = Join-Path $env:TEMP "oreade-vms"
$adapter = "VirtualBox Host-Only Ethernet Adapter"
$nodes = [ordered]@{ adm = "192.168.56.10"; n1 = "192.168.56.11"; n2 = "192.168.56.12" }

function Invoke-Vbox {
    & $vbox @args
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage a echoue : $($args[0]) $($args[1])" }
}

function Write-Unix($path, $text) {
    [IO.File]::WriteAllText($path, $text.Replace("`r`n", "`n"))
}

New-Item -ItemType Directory -Force $work | Out-Null

# Clavier francais (le modele VirtualBox impose "us").
$preseed = (Get-Content "$tpl\debian_preseed.cfg" -Raw) `
    -replace 'layoutcode string us', 'layoutcode string fr' `
    -replace 'xkb-keymap select us', 'xkb-keymap select fr'
Write-Unix "$work\preseed.cfg" $preseed

$post = (Get-Content "$tpl\debian_postinstall.sh" -Raw).Replace("`r`n", "`n")
$anchor = "#`n# Run user command."
if (-not $post.Contains($anchor)) { throw "Modele de post-installation inattendu." }
$watch = (Get-Content "$PSScriptRoot\watch-vip.sh" -Raw).Replace("`r`n", "`n")

foreach ($name in $nodes.Keys) {
    $block = @"
# --- Oreade : reseau prive et outils ---
# L'installateur reecrit interfaces et hosts apres ce script : on passe par
# interfaces.d et par un service lance au premier demarrage.
mkdir -p "`${MY_TARGET}/etc/network/interfaces.d"
cat > "`${MY_TARGET}/etc/network/interfaces.d/oreade" <<'EOF'
auto enp0s8
iface enp0s8 inet static
    address $($nodes[$name])/24
EOF
cat > "`${MY_TARGET}/usr/local/sbin/oreade-hosts.sh" <<'EOF'
#!/bin/sh
grep -q www.oreade.lab /etc/hosts && exit 0
sed -i '/^127\.0\.1\.1/d' /etc/hosts
cat >> /etc/hosts <<'HOSTS'
192.168.56.10 adm
192.168.56.11 n1
192.168.56.12 n2
192.168.56.100 www.oreade.lab
HOSTS
EOF
chmod 755 "`${MY_TARGET}/usr/local/sbin/oreade-hosts.sh"
cat > "`${MY_TARGET}/etc/systemd/system/oreade-hosts.service" <<'EOF'
[Unit]
Description=Noms des VM Oreade
[Service]
Type=oneshot
ExecStart=/usr/local/sbin/oreade-hosts.sh
[Install]
WantedBy=multi-user.target
EOF
log_command_in_target systemctl enable oreade-hosts.service
log_command_in_target apt-get -y install curl nftables

"@
    if ($name -eq "adm") {
        $block += @"
cat > "`${MY_TARGET}/home/oreade/watch-vip.sh" <<'EOF'
$watch
EOF
log_command_in_target chmod 755 /home/oreade/watch-vip.sh
log_command_in_target chown oreade:oreade /home/oreade/watch-vip.sh

"@
    }
    Write-Unix "$work\postinstall-$name.sh" $post.Replace($anchor, $block.Replace("`r`n", "`n") + $anchor)
}

if ($TemplatesOnly) { Write-Host "Modeles generes dans $work"; return }

if (-not (Test-Path $Iso)) { throw "ISO introuvable : $Iso" }
$p1 = Read-Host "Mot de passe pour les VM" -AsSecureString
$p2 = Read-Host "Confirmez" -AsSecureString
$plain = [Net.NetworkCredential]::new("", $p1).Password
if (-not $plain -or $plain -cne [Net.NetworkCredential]::new("", $p2).Password) {
    throw "Mots de passe vides ou differents."
}

$folder = ((& $vbox list systemproperties | Select-String "Default machine folder") -split ":", 2)[1].Trim()
$pwFile = "$work\pw.txt"
try {
    [IO.File]::WriteAllText($pwFile, $plain)
    foreach ($name in $nodes.Keys) {
        $vm = "oreade-$name"
        if ((& $vbox list vms) -match "`"$vm`"") { Write-Host "$vm existe deja, ignoree."; continue }

        Write-Host "=== Installation de $vm (10 a 30 min, ne fermez pas la fenetre de la VM) ==="
        Invoke-Vbox createvm --name $vm --ostype Debian12_64 --register
        Invoke-Vbox modifyvm $vm --memory 1024 --cpus 1 --graphicscontroller vmsvga --vram 16 --nic1 nat --nic2 hostonly --hostonlyadapter2 $adapter
        $disk = "$folder\$vm\$vm.vdi"
        Invoke-Vbox createmedium disk --filename $disk --size 10240
        Invoke-Vbox storagectl $vm --name SATA --add sata --portcount 2
        Invoke-Vbox storageattach $vm --storagectl SATA --port 0 --device 0 --type hdd --medium $disk
        Invoke-Vbox unattended install $vm --iso=$Iso --user=oreade --user-password-file=$pwFile --admin-password-file=$pwFile --hostname="$name.oreade.lab" --locale=fr_FR --country=FR --package-selection-adjustment=minimal --script-template="$work\preseed.cfg" --post-install-template="$work\postinstall-$name.sh" --start-vm=gui

        # SSH ne repond sur le reseau prive qu'une fois le systeme installe et redemarre.
        $limit = (Get-Date).AddMinutes(45)
        do {
            if ((Get-Date) -gt $limit) { throw "$vm : pas de SSH apres 45 min, regardez la fenetre de la VM." }
            Start-Sleep 15
            $client = New-Object Net.Sockets.TcpClient
            $up = $client.ConnectAsync($nodes[$name], 22).Wait(2000) -and $client.Connected
            $client.Close()
        } until ($up)
        Write-Host "$vm est prete ($($nodes[$name]))."
    }
}
finally {
    Remove-Item $pwFile -Force -ErrorAction SilentlyContinue
}
Write-Host "Termine. Test : ssh oreade@192.168.56.10"
