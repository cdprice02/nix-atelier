# Builds the atelier-doctor script from a config's own facts: the checkout
# path, the pinned rev, and the paths that must resolve into the checkout.
# Taking them as arguments (instead of reading config) lets a flake check
# run the real script against a fixture checkout.
#
# Each entry of `checks` is a shell body that calls `problem "<message>"`
# once per thing wrong. The runner prefixes the check's name, counts the
# problems, and exits non-zero if there were any, so a new check needs no
# plumbing beyond its body.
{
  lib,
  writeShellApplication,
  git,
  coreutils,
}:
{
  checkoutPath,
  pinnedRev,
  links,
  checks,
}:
let
  q = lib.escapeShellArg;

  builtinChecks = {
    checkout = ''
      local dir=${q checkoutPath}
      if [ ! -e "$dir/.git" ]; then
        problem "no checkout at $dir; clone it there or run bootstrap.sh"
        return
      fi

      ${
        if pinnedRev == null then
          ''
            echo "atelier-doctor: checkout: this config records no pinned rev (built from a dirty tree?); rev check skipped" >&2
          ''
        else
          ''
            local pinned=${q pinnedRev} head
            head=$(git -C "$dir" rev-parse HEAD)
            if [ "$head" != "$pinned" ]; then
              local at
              at=$(git -C "$dir" describe --tags --exact-match HEAD 2>/dev/null || echo "''${head:0:7}")
              problem "checkout $dir is on $at, but this config pins ''${pinned:0:7}"
            fi
          ''
      }

      # Submodules are ignored: submoduleOverrides moves them onto a private
      # branch on purpose, which would otherwise read as permanent dirt.
      if [ -n "$(git -C "$dir" status --porcelain --ignore-submodules=all)" ]; then
        problem "checkout $dir has uncommitted changes"
      fi
    '';

    links = ''
      local -a labels=(${lib.concatMapStringsSep " " q (builtins.attrNames links)})
      local -a paths=(${lib.concatMapStringsSep " " q (builtins.attrValues links)})
      local i
      for i in "''${!labels[@]}"; do
        if [ ! -e "''${paths[i]}" ]; then
          if [ -L "''${paths[i]}" ]; then
            problem "''${labels[i]}: ''${paths[i]} is a dangling link to $(readlink "''${paths[i]}")"
          else
            problem "''${labels[i]}: ''${paths[i]} does not exist"
          fi
        fi
      done
    '';
  };

  allChecks = builtinChecks // checks;

  checkFunctions = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: body: ''
      check_${name}() {
      ${body}
      }
    '') allChecks
  );

  runAll = lib.concatMapStringsSep "\n" (name: "run_check ${q name}") (builtins.attrNames allChecks);
in
writeShellApplication {
  name = "atelier-doctor";
  runtimeInputs = [
    git
    coreutils
  ];
  text = ''
    problems=0
    current=""

    problem() {
      printf 'atelier-doctor: %s: %s\n' "$current" "$*" >&2
      problems=$((problems + 1))
    }

    run_check() {
      current=$1
      "check_$1"
    }

    ${checkFunctions}

    ${runAll}

    if [ "$problems" -gt 0 ]; then
      echo "atelier-doctor: $problems problem(s) found" >&2
      exit 1
    fi
    echo "atelier-doctor: ok"
  '';
}
