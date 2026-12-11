# CI supply-chain rule: every third-party action is pinned by full commit SHA
# with its release in a trailing comment. A tag is a movable ref, so a
# compromised or retagged release would otherwise run in this repo's CI with
# its tokens; the comment keeps the pin readable and lets Dependabot bump it.
{ pkgs, self, ... }:
{
  actions-pinned = pkgs.runCommand "actions-pinned" { nativeBuildInputs = [ pkgs.gnugrep ]; } ''
    cd ${self}
    bad=$(grep -rnE '^\s*-?\s*uses:' .github/workflows .github/actions \
      | grep -vE 'uses:\s+\./' \
      | grep -vE 'uses:\s+[A-Za-z0-9._/-]+@[0-9a-f]{40}\s+# v[0-9][0-9A-Za-z._-]*\s*$' || true)
    if [ -n "$bad" ]; then
      echo "actions must be pinned as owner/repo@<40-hex sha> # vX.Y.Z:" >&2
      echo "$bad" >&2
      exit 1
    fi
    touch $out
  '';
}
