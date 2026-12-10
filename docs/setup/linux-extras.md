# Linux extras

Optional steps after the first switch, for Linux and WSL2. macOS needs none:
it trusts the system keychain and nix-darwin registers zsh as a login shell.

## Corporate or self-signed CA certificate

`env.nix` points Nix-managed tools (curl, AWS CLI, Python `requests`, npm) at
the system CA bundle through `SSL_CERT_FILE`, `NODE_EXTRA_CA_CERTS` and
`REQUESTS_CA_BUNDLE`, because Nix-built binaries do not inherit the system
trust store the way distro-packaged ones do. If your network sits behind a
TLS-inspecting proxy, install the proxy's root CA into that bundle the normal
distro way; nothing in nix-atelier needs to know about it:

```sh
sudo cp <root-ca>.crt /usr/local/share/ca-certificates/
sudo update-ca-certificates
```

On a distro that keeps the bundle elsewhere (RHEL: `/etc/pki/tls/certs/ca-bundle.crt`), set
`atelier.env.caBundle` in the Config.

## Default shell

Home Manager installs zsh but does not change your login shell. Once:

```sh
_zsh="$(readlink -f ~/.nix-profile/bin/zsh)"
echo "$_zsh" | sudo tee -a /etc/shells
sudo chsh -s "$_zsh" "$USER"
```

The next login uses zsh.
