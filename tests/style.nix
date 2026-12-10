# Prose style: no spaced double-hyphen dashes or em-dashes, and no change
# history in comments or documentation. The scanner is tests/style-scan.awk; CHANGELOG.md
# and the ADRs record history by design and are skipped, as are the lock file,
# the licence text and binary files. The scanner and this file are skipped too:
# they spell out the banned patterns.
{ pkgs, self, ... }:
let
  scanner = ./style-scan.awk;
  tools = [
    pkgs.coreutils
    pkgs.findutils
    pkgs.gawk
    pkgs.gnugrep
  ];
  scanFn = ''
    scan() {
    find . -type f \
      ! -path './.git/*' ! -path './CHANGELOG.md' ! -path './docs/adr/*' \
      ! -path './flake.lock' ! -path './LICENSE' ! -path './tests/style*' \
      -print0 | sort -z | { xargs -0 -r grep -lI . || true; } | xargs -r -d '\n' gawk -f ${scanner}
    }
  '';
  # One planted violation per banned pattern, in the file kinds that carry
  # them, plus allowlisted files that hold the same text and must pass.
  plant = name: body: ''
    rm -rf tree && mkdir -p tree/docs/adr
    ( cd tree && printf '%s\n' ${pkgs.lib.escapeShellArg body} > ${name} )
  '';
  rejects = name: file: body: ''
    ${plant file body}
    if ( cd tree && scan ) > out.txt; then
      echo "style check accepted ${name}" >&2; exit 1
    fi
    grep -q "${name}" out.txt || { echo "wrong reason for ${name}" >&2; cat out.txt >&2; exit 1; }
  '';
  accepts = name: file: body: ''
    ${plant file body}
    ( cd tree && scan ) || { echo "style check rejected ${name}" >&2; exit 1; }
  '';
in
{
  style = pkgs.runCommand "check-style" { nativeBuildInputs = tools; } ''
    ${scanFn}
    cd ${self}
    if ! scan > $TMPDIR/out.txt; then
      echo "style check failed:" >&2
      cat $TMPDIR/out.txt >&2
      exit 1
    fi
    touch $out
  '';

  style-scanner = pkgs.runCommand "check-style-scanner" { nativeBuildInputs = tools; } ''
    ${scanFn}
    cd $TMPDIR
    ${rejects "prose dash" "a.md" "one thing -- another"}
    ${rejects "prose dash" "a.nix" "x = \"a -- b\";"}
    ${rejects "prose dash" "a.sh" "# a -- b"}
    ${rejects "history word" "a.nix" "# previously this was different"}
    ${rejects "history word" "a.nix" "# it no longer matters"}
    ${rejects "history word" "a.sh" "# helper used to be here"}
    ${rejects "history word" "a.sh" "# Found by the audit"}
    ${rejects "history word" "a.nix" "# it can no\n# longer disagree"}
    ${rejects "history word" "a.sh" "# the helper used\n#   to live here"}
    ${accepts "wrapped phrase across code" "a.nix" "# it can no\nx = 1;\n# longer lived"}
    ${rejects "em-dash" "a.md" "one thing — another"}
    ${rejects "em-dash" "a.nix" "x = \"a — b\";"}
    ${accepts "em-dash in generated tool list" "docs/tools.md" "a package — upstream text"}
    ${accepts "documentation history" "a.md" "It previously worked, since v2, see #45."}
    ${rejects "version reference" "a.nix" "# since v2.3"}
    ${rejects "version reference" "a.nix" "# new in v6"}
    ${rejects "issue reference" "a.nix" "# see #123"}
    ${accepts "shell terminators" "a.sh" "nix run nixpkgs#nh -- home switch"}
    ${accepts "option terminators" "a.sh" "tool -- --flag"}
    ${accepts "code spans" "a.md" "run `nix run x -- y` and `used to`"}
    ${accepts "hex colours" "a.nix" "# colour #1a1921"}
    ${accepts "history in strings" "a.nix" "x = \"no longer\";"}
    ${accepts "changelog" "CHANGELOG.md" "previously -- fixed in #1 (v1.0)"}
    ${accepts "adr" "docs/adr/0001.md" "previously -- fixed in #1 (v1.0)"}
    touch $out
  '';
}
