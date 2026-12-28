{ ... }:

{
  networking.hostName = "Kaushik-PC";
  networking.useNetworkd = true;
  networking.useDHCP = false;
  networking.networkmanager.enable = false;
  networking.nftables.enable = true;
  networking.firewall.enable = true;

  networking.wireless.iwd = {
    enable = true;
    settings = {
      General = {
        EnableNetworkConfiguration = false;
      };
      Scan = {
        InitialPeriodicScanInterval = 5;
      };
      DriverQuirks = {
        PowerSaveDisable = "mt7921e";
        DefaultInterface = "mt7921e";
      };
    };
  };

  systemd.network = {
    enable = true;
    networks = {
      "20-wired" = {
        matchConfig.Name = "eth* enp*";
        linkConfig.RequiredForOnline = "no";
        networkConfig = {
          DHCP = "yes";
          IPv6PrivacyExtensions = true;
        };
        dhcpV4Config = {
          UseDNS = true;
          RouteMetric = 100;
        };
        ipv6AcceptRAConfig.RouteMetric = 100;
      };

      "25-wireless" = {
        matchConfig.Name = "wlan* wlp*";
        linkConfig.RequiredForOnline = "no";
        networkConfig = {
          DHCP = "yes";
          IPv6PrivacyExtensions = true;
        };
        dhcpV4Config = {
          UseDNS = false;
          RouteMetric = 600;
        };
        ipv6AcceptRAConfig = {
          UseDNS = false;
          RouteMetric = 600;
        };
      };
    };
  };

  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNS = [
        "1.1.1.1#cloudflare-dns.com"
        "8.8.8.8#dns.google"
      ];
      FallbackDNS = [
        "1.0.0.1#cloudflare-dns.com"
        "8.4.4.8#dns.google"
      ];
      Domains = [ "~." ];
      DNSOverTLS = "opportunistic";
      LLMNR = "no";
    };
  };
}
