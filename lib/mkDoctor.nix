# Builds the atelier-doctor script from a config's own facts: the checkout
# path, the pinned rev, and the paths that must resolve into the checkout.
# Taking them as arguments (instead of reading config) lets a flake check
# run the real script against a fixture checkout.
#
# Each entry of `checks` is a shell body that calls `problem "<message>"`
# once per thing wrong. The runner prefixes the check's name, counts the
# problems, and exits non-zero if there were any, so a new check needs no
# plumbing beyond its body.
#
# `onlineChecks` are the same kind of body but run only under `--online`, so
# a default run never touches the network.
{
  lib,
  writeShellApplication,
  git,
  coreutils,
  curl,
  jq,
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

  # Tokens such as GitLab personal access tokens expire whether or not they
  # are used, and only the service knows when. Each token is read from the
  # environment the shell init already sources, sent to curl on stdin so it
  # never appears in a process listing, and never printed. An unset variable
  # means the service is not configured here, so it is skipped.
  onlineChecks.tokens = ''
    local warn_days=''${ATELIER_DOCTOR_EXPIRY_DAYS:-14}
    local tmp status
    tmp=$(mktemp -d)

    # <label> <env var> <url>: leaves the HTTP status in $status; returns 1
    # (after reporting) when the service could not be reached.
    probe() {
      local token=''${!2}
      if ! status=$(printf 'header = "Authorization: Bearer %s"\n' "$token" \
        | curl -sS --max-time 15 --config - -D "$tmp/headers" -o "$tmp/body" \
          -w '%{http_code}' "$3" 2>"$tmp/err"); then
        problem "$1: could not reach $3 ($(head -n 1 "$tmp/err"))"
        return 1
      fi
    }

    # <label> <env var> <expiry as date(1) reads it, or empty>
    judge() {
      [ -n "$3" ] || return 0
      local at now
      if ! at=$(date -d "$3" +%s 2>/dev/null); then
        problem "$1 ($2): unreadable expiry '$3'"
        return 0
      fi
      now=$(date +%s)
      if [ "$at" -le "$now" ]; then
        problem "$1 ($2): expired on $3"
      elif [ $(((at - now) / 86400)) -lt "$warn_days" ]; then
        problem "$1 ($2): expires in $(((at - now) / 86400)) day(s), on $3"
      fi
    }

    local var
    for var in GITHUB_PERSONAL_ACCESS_TOKEN GH_TOKEN GITHUB_TOKEN; do
      [ -n "''${!var:-}" ] || continue
      if probe github "$var" "''${ATELIER_DOCTOR_GITHUB_API:-https://api.github.com}/user"; then
        if [ "$status" = 401 ]; then
          problem "github ($var): token rejected (expired, revoked or invalid)"
        elif [ "$status" != 200 ]; then
          problem "github ($var): unexpected HTTP $status"
        else
          judge github "$var" "$(sed -n 's/^[Gg]ithub-[Aa]uthentication-[Tt]oken-[Ee]xpiration: *//p' "$tmp/headers" | tr -d '\r')"
        fi
      fi
      break
    done

    if [ -n "''${GITLAB_TOKEN:-}" ]; then
      if probe gitlab GITLAB_TOKEN "''${GITLAB_HOST:-https://gitlab.com}/api/v4/personal_access_tokens/self"; then
        if [ "$status" = 401 ]; then
          problem "gitlab (GITLAB_TOKEN): token rejected (expired, revoked or invalid)"
        elif [ "$status" != 200 ]; then
          problem "gitlab (GITLAB_TOKEN): unexpected HTTP $status"
        elif [ "$(jq -r '.revoked // false' "$tmp/body")" = true ]; then
          problem "gitlab (GITLAB_TOKEN): token is revoked"
        else
          judge gitlab GITLAB_TOKEN "$(jq -r '.expires_at // empty' "$tmp/body")"
        fi
      fi
    fi

    rm -rf "$tmp"
  '';

  allChecks = builtinChecks // checks;

  checkFunctions = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: body: ''
      check_${name}() {
      ${body}
      }
    '') (allChecks // onlineChecks)
  );

  runAll = lib.concatMapStringsSep "\n" (name: "run_check ${q name}") (builtins.attrNames allChecks);
  runOnline = lib.concatMapStringsSep "\n" (name: "run_check ${q name}") (
    builtins.attrNames onlineChecks
  );
in
writeShellApplication {
  name = "atelier-doctor";
  runtimeInputs = [
    git
    coreutils
    curl
    jq
  ];
  text = ''
    online=0
    for arg in "$@"; do
      case $arg in
        --online) online=1 ;;
        -h | --help)
          echo "usage: atelier-doctor [--online]"
          echo "  --online  also ask each service whether its token is valid and when it expires"
          exit 0
          ;;
        *)
          echo "atelier-doctor: unknown argument: $arg" >&2
          exit 2
          ;;
      esac
    done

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

    if [ "$online" = 1 ]; then
    ${runOnline}
    fi

    if [ "$problems" -gt 0 ]; then
      echo "atelier-doctor: $problems problem(s) found" >&2
      exit 1
    fi
    echo "atelier-doctor: ok"
  '';
}
