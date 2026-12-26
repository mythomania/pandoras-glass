# A computer for the tests of what no test may do to the one it runs on: it has disks, a Wi-Fi with an access point, a battery and Bluetooth, all made
# up by the kernel or by QEMU, and the real programs that look after them. tests/in_vm starts it.
{ pkgs, lib, modulesPath, ... }:
let
  bluez = pkgs.bluez.overrideAttrs (old: {
    configureFlags = old.configureFlags ++ [ "--enable-testing" ];
    doCheck = false;
    postInstall = (old.postInstall or "") + "install -m 755 emulator/btvirt $out/bin/btvirt";
  });
in
{
  imports = [ "${modulesPath}/virtualisation/qemu-vm.nix" ];
  system.stateVersion = lib.trivial.release;
  networking.hostName = "made-up";
  documentation.enable = false;
  boot.kernelModules = [ "test_power" "mac80211_hwsim" "hci_vhci" "snd-dummy" "snd-aloop" ];
  # Cards that only one program at a time can have.
  boot.extraModprobeConfig = ''
    options mac80211_hwsim radios=5
    options snd-dummy pcm_substreams=1
    options snd-aloop pcm_substreams=1
  '';
  boot.kernelParams = [ "console=ttyS0" "quiet" ];

  virtualisation = {
    graphics = false;
    memorySize = 2048;
    cores = 2;
    diskSize = 2048;
    # Nothing in it can reach anything outside.
    restrictNetwork = true;
    sharedDirectories.everything = { source = "$EVERYTHING"; target = "/everything"; };
    sharedDirectories.outcome = { source = "$OUTCOME"; target = "/outcome"; writable = true; };
    qemu.options = [
      "-device qemu-xhci,id=xhci"
      "-drive if=none,id=stick,file=$OUTCOME/stick.img,format=raw"
      "-device usb-storage,bus=xhci.0,drive=stick,id=stickdevice,removable=on,serial=MADEUP1"
      "-drive if=none,id=second,file=$OUTCOME/second.img,format=raw"
      "-device virtio-blk-pci,drive=second,serial=MADEUP2"
      "-qmp unix:$OUTCOME/qmp,server=on,wait=off"
    ];
  };

  networking.networkmanager.enable = true;
  networking.networkmanager.unmanaged = [ "interface-name:wlan1" "interface-name:wlan2" "interface-name:wlan3" "interface-name:wlan4" "interface-name:eth*" ];
  # The module for virtual computers turns it off.
  systemd.services.wpa_supplicant = {
    wantedBy = [ "multi-user.target" ];
    before = [ "NetworkManager.service" ];
    serviceConfig = { Type = "dbus"; BusName = "fi.w1.wpa_supplicant1"; ExecStart = "${pkgs.wpa_supplicant}/bin/wpa_supplicant -u"; };
  };
  # On its own radio, beside the wpa_supplicant of NetworkManager.
  services.dbus.packages = [ pkgs.iwd pkgs.wpa_supplicant ];
  systemd.services.iwd = {
    after = [ "systemd-modules-load.service" ];
    serviceConfig = { Type = "dbus"; BusName = "net.connman.iwd"; ExecStart = "${pkgs.iwd}/libexec/iwd --phys phy1"; StateDirectory = "iwd"; };
  };
  # Three of them: with a password, without one, and one for accounts, behind which nobody knows any.
  systemd.services.access-points = {
    after = [ "systemd-modules-load.service" ];
    serviceConfig.ExecStart = "${pkgs.hostapd}/bin/hostapd ${pkgs.writeText "access-points.conf" ''
      interface=wlan2
      driver=nl80211
      hw_mode=g
      channel=1
      ssid=Made up
      wpa=2
      wpa_key_mgmt=WPA-PSK
      rsn_pairwise=CCMP
      wpa_passphrase=made up password
    ''} ${pkgs.writeText "open-point.conf" ''
      interface=wlan3
      driver=nl80211
      hw_mode=g
      channel=6
      ssid=Open to all
    ''} ${pkgs.writeText "account-point.conf" ''
      interface=wlan4
      driver=nl80211
      hw_mode=g
      channel=11
      ssid=With accounts
      wpa=2
      wpa_key_mgmt=WPA-EAP
      rsn_pairwise=CCMP
      ieee8021x=1
      auth_server_addr=127.0.0.1
      auth_server_shared_secret=made up
    ''}";
  };
  services.dnsmasq = {
    enable = true;
    resolveLocalQueries = false;
    settings = { port = 0; interface = [ "wlan2" "wlan3" ]; dhcp-range = [ "10.9.0.10,10.9.0.99,1h" "10.8.0.10,10.8.0.99,1h" ]; bind-dynamic = true; };
  };
  # The access points give addresses.
  networking.firewall.allowedUDPPorts = [ 67 ];
  networking.interfaces.wlan2.ipv4.addresses = [ { address = "10.9.0.1"; prefixLength = 24; } ];
  networking.interfaces.wlan3.ipv4.addresses = [ { address = "10.8.0.1"; prefixLength = 24; } ];

  hardware.bluetooth.enable = true;
  hardware.bluetooth.settings.General.ControllerMode = "dual";
  hardware.bluetooth.package = bluez;
  # Two radios that hear each other, both in this computer.
  systemd.services.made-up-radios = {
    before = [ "bluetooth.service" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig.ExecStart = "${bluez}/bin/btvirt -l2";
  };
  services.upower.enable = true;
  services.udisks2.enable = true;
  security.polkit.enable = true;
  virtualisation.podman.enable = true;
  environment.systemPackages = with pkgs; [ iw jq alsa-utils ];

  systemd.services.made-up = {
    description = "A service that is made up";
    serviceConfig.ExecStart = "${pkgs.coreutils}/bin/sleep infinity";
  };
  systemd.services.breaks = {
    description = "A service that always breaks";
    serviceConfig = { ExecStart = "${pkgs.coreutils}/bin/false"; Restart = "always"; RestartSec = "200ms"; };
    startLimitBurst = 1000;
  };
  systemd.services.fails = { serviceConfig = { Type = "oneshot"; ExecStart = "${pkgs.coreutils}/bin/false"; }; };
  systemd.services.nightly = { serviceConfig = { Type = "oneshot"; ExecStart = "${pkgs.coreutils}/bin/true"; }; };
  systemd.timers.nightly = { description = "Something each night"; wantedBy = [ "timers.target" ]; timerConfig = { OnCalendar = "*-*-* 03:00:00"; Persistent = false; }; };
  systemd.timers.fails = { description = "Something that fails"; wantedBy = [ "timers.target" ]; timerConfig = { OnCalendar = "hourly"; Persistent = true; }; };

  # Another system, for NixOS to be switched to and back.
  systemd.services.made-up-changes = { wantedBy = [ "multi-user.target" ]; environment.WHICH = lib.mkDefault "first"; serviceConfig.ExecStart = "${pkgs.coreutils}/bin/sleep infinity"; };
  # All of the other one belongs to the first, so only what is missing there can differ.
  environment.etc.only-in-the-first.source = lib.mkDefault pkgs.hello;
  specialisation.other.configuration = {
    environment.etc.which-system.text = "other";
    environment.etc.only-in-the-first.source = pkgs.emptyFile;
    systemd.services.made-up-changes.environment.WHICH = "other";
    systemd.services.made-up-other = { wantedBy = [ "multi-user.target" ]; serviceConfig.ExecStart = "${pkgs.coreutils}/bin/sleep infinity"; };
  };
  # It's started without one.
  boot.loader.grub.enable = false;

  # Everything is ready, or as ready as it gets, before the tests begin.
  systemd.services.tests = {
    wantedBy = [ "multi-user.target" ];
    wants = [ "NetworkManager.service" "iwd.service" "made-up-radios.service" "access-points.service" "bluetooth.service" "udisks2.service" "upower.service" ];
    after = [ "NetworkManager.service" "iwd.service" "made-up-radios.service" "access-points.service" "bluetooth.service" "udisks2.service" "upower.service" "multi-user.target" ];
    # A shell that needs nothing else, for a container.
    environment.SHELL_ALONE = "${pkgs.busybox-sandbox-shell}/bin/busybox";
    environment.ALSA_LIBRARY = "${pkgs.alsa-lib}/lib/libasound.so.2";
    environment.ALSA_PLUGINS = "${pkgs.alsa-plugins}/lib/alsa-lib";
    environment.JACKD = "${pkgs.jack2}/bin/jackd";
    path = with pkgs; [ bash upower iproute2 networkmanager e2fsprogs dbus kdePackages.kdeconnect-kde util-linux systemd coreutils findutils gnugrep gnused gawk procps podman cronie iw bluez alsa-utils ];
    unitConfig.DefaultDependencies = true;
    serviceConfig = { Type = "oneshot"; StandardOutput = "journal+console"; StandardError = "journal+console"; TimeoutStartSec = "infinity"; };
    script = ''
      # Whatever happens, it ends.
      trap "systemctl poweroff --no-block" EXIT
      result=0
      TESTS_IN_VM=1 /everything/bin/luajit /everything/tests/run.lua $(cat /outcome/wanted) > /outcome/printed 2>&1 || result=$?
      echo "$result" > /outcome/result
      journalctl -b --no-pager > /outcome/journal
      sync
    '';
  };
}
