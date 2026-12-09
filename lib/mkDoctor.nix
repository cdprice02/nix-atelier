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
# `onlineChecks` are the same kind of body but ask a service over the network.
# They run unless `online.enable` is false or the run is `--offline`.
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
  online,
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
  # are used, and only the service knows when. Each token is read from its
  # tokenFile (the decrypted secret) when that has content, else from the
  # environment variable the machine's secrets export; it is sent to curl on
  # stdin so it never appears in a process listing, and never printed. A
  # service with no URL configured is not in use on this machine and is
  # skipped quietly; one with a URL but no token anywhere is warned about,
  # because a silent skip would read as healthy.
  svc = online.services;
  onlineChecks.tokens = ''
    local warn_days=''${ATELIER_DOCTOR_EXPIRY_DAYS:-14}
    local tmp status
    tmp=$(mktemp -d)

    # <label> <env var> <file or empty>: leaves the token in $token; returns 1
    # (after warning, which does not fail the run) when neither source has one.
    resolve() {
      token=
      if [ -n "$3" ] && [ -s "$3" ]; then
        token=$(<"$3")
      elif [ -n "''${!2:-}" ]; then
        token=''${!2}
      else
        echo "atelier-doctor: $current: $1: no token to check (no content at ''${3:-no tokenFile}, and $2 is unset); skipped" >&2
        return 1
      fi
    }

    # <label> <url>: uses $token; leaves the HTTP status in $status; returns 1
    # (after reporting) when the service could not be reached.
    probe() {
      if ! status=$(printf 'header = "Authorization: Bearer %s"\n' "$token" \
        | curl -sS --max-time 15 --config - -D "$tmp/headers" -o "$tmp/body" \
          -w '%{http_code}' "$2" 2>"$tmp/err"); then
        problem "$1: could not reach $2 ($(head -n 1 "$tmp/err"))"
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

    # <label> <env var>: reports a status that means the token is unusable and
    # returns 1 so the caller goes on to read the expiry only when it is not.
    usable() {
      if [ "$status" = 401 ]; then
        problem "$1 ($2): token rejected (expired, revoked or invalid)"
      elif [ "$status" != 200 ]; then
        problem "$1 ($2): unexpected HTTP $status"
      else
        return 0
      fi
      return 1
    }

    ${lib.optionalString (svc.github.url != null) ''
      if resolve github ${q svc.github.tokenVar} ${q (toString svc.github.tokenFile)}; then
        if probe github ${q "${svc.github.url}/user"} \
          && usable github ${q svc.github.tokenVar}; then
          judge github ${q svc.github.tokenVar} "$(sed -n 's/^[Gg]ithub-[Aa]uthentication-[Tt]oken-[Ee]xpiration: *//p' "$tmp/headers" | tr -d '\r')"
        fi
      fi
    ''}
    ${lib.optionalString (svc.gitlab.url != null) ''
      if resolve gitlab ${q svc.gitlab.tokenVar} ${q (toString svc.gitlab.tokenFile)}; then
        if probe gitlab ${q "${svc.gitlab.url}/api/v4/personal_access_tokens/self"} \
          && usable gitlab ${q svc.gitlab.tokenVar}; then
          if [ "$(jq -r '.revoked // false' "$tmp/body")" = true ]; then
            problem "gitlab (${svc.gitlab.tokenVar}): token is revoked"
          else
            judge gitlab ${q svc.gitlab.tokenVar} "$(jq -r '.expires_at // empty' "$tmp/body")"
          fi
        fi
      fi
    ''}
    ${lib.optionalString (svc.jira.url != null) ''
      if resolve jira ${q svc.jira.tokenVar} ${q (toString svc.jira.tokenFile)}; then
        if probe jira ${q "${svc.jira.url}/rest/api/2/myself"} \
          && usable jira ${q svc.jira.tokenVar}; then
          # Validity is all /myself can say. The expiry comes from the PAT
          # listing, which does not say which entry is this token, so the
          # soonest one is used; if the listing is unavailable (a Jira that
          # lacks it, or a token not allowed to read it) validity is all
          # that is reported.
          if probe jira ${q "${svc.jira.url}/rest/pat/latest/tokens"} \
            && [ "$status" = 200 ]; then
            judge jira ${q svc.jira.tokenVar} "$(jq -r '[.[]?.expiringAt // empty] | min // empty' "$tmp/body" 2>/dev/null || true)"
          fi
        fi
      fi
    ''}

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
    online=${if online.enable then "1" else "0"}
    for arg in "$@"; do
      case $arg in
        --offline) online=0 ;;
        -h | --help)
          echo "usage: atelier-doctor [--offline]"
          echo "  --offline  skip the checks that ask a service whether a token is valid and when it expires"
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
