{ mkFeature, ... }:
mkFeature {
  description = "Kubernetes tooling (kubectl, helm, helmfile)";
  home =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        # The kubeconfig at ~/.kube/config holds client certs, so it is never
        # committed or Nix-managed.
        kubectl
        kubernetes-helm
        helmfile
      ];

      # helm-diff plugin for `helmfile diff`, pinned to the same nixpkgs revision
      # as kubernetes-helm above. Helm's plugin directory differs by platform:
      # `helm env` reports ~/Library/helm/plugins on Darwin, XDG_DATA_HOME/helm/plugins on Linux.
      home.file = {
        "${
          if pkgs.stdenv.hostPlatform.isDarwin then
            "Library/helm/plugins/helm-diff"
          else
            ".local/share/helm/plugins/helm-diff"
        }".source =
          "${pkgs.kubernetes-helmPlugins.helm-diff}/helm-diff";
      };
    };
}
