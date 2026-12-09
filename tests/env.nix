# atelier.env.caBundle: the default must keep the Debian path on Linux and
# export nothing on darwin, and setting it must reach every variable that
# points tools at the bundle.
{
  mkEvalCheck,
  mkConfigsLib,
  testIdentity,
  ...
}:
let
  vars = [
    "SSL_CERT_FILE"
    "NIX_SSL_CERT_FILE"
    "REQUESTS_CA_BUNDLE"
    "NODE_EXTRA_CA_CERTS"
  ];
  sessionVariables =
    system: extra:
    (mkConfigsLib.mkConfigs {
      identity = testIdentity;
      configs.home.ca-bundle-check = {
        inherit system;
        extraConfig = extra;
      };
    }).homeConfigurations.ca-bundle-check.config.home.sessionVariables;
  defaultLinux = sessionVariables "x86_64-linux" { };
  defaultDarwin = sessionVariables "aarch64-darwin" { };
  custom = "/etc/pki/tls/certs/ca-bundle.crt";
  setLinux = sessionVariables "x86_64-linux" { atelier.env.caBundle = custom; };
in
{
  ca-bundle = mkEvalCheck "ca-bundle" {
    linux-default-is-debian-path = builtins.all (
      v: defaultLinux.${v} == "/etc/ssl/certs/ca-certificates.crt"
    ) vars;
    darwin-default-exports-nothing = builtins.all (v: !(defaultDarwin ? ${v})) vars;
    override-reaches-every-variable = builtins.all (v: setLinux.${v} == custom) vars;
  };
}
