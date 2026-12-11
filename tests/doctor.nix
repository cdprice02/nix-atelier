# Runs the real atelier-doctor against fixtures. Not an nmt test:
# nmt scrubs packages, and this needs the script to actually execute.
{ pkgs, ... }:
let
  # Stands in for curl: the tokens below are fixtures that pick the response,
  # so the online checks run without a network or a real token. Every call
  # is logged, to prove a default run makes none.
  stubCurl = pkgs.writeShellScriptBin "curl" ''
    export PATH=${pkgs.coreutils}/bin:${pkgs.gnused}/bin
    echo "$*" >> "$STUB_CURL_LOG"
    headers= body= url=
    while [ $# -gt 0 ]; do
      case $1 in
        -D) headers=$2; shift ;;
        -o) body=$2; shift ;;
        --config|--max-time|-w) shift ;;
        -*) ;;
        *) url=$1 ;;
      esac
      shift
    done
    token=$(sed -n 's/^header = "Authorization: Bearer \(.*\)"$/\1/p')
    in_days() { date -d "+$1 days" +%Y-%m-%d; }
    : > "$headers"; : > "$body"
    case $token in
      down) echo "curl: (6) Could not resolve host" >&2; exit 6 ;;
      gh-dead|gl-dead) printf '401'; exit 0 ;;
      gh-soon) echo "github-authentication-token-expiration: $(in_days 3) 00:00:00 UTC" > "$headers" ;;
      gh-far) printf 'GitHub-Authentication-Token-Expiration: %s 00:00:00 UTC\r\n' "$(in_days 90)" > "$headers" ;;
      gh-none) ;;
      gl-soon) echo "{\"revoked\":false,\"expires_at\":\"$(in_days 3)\"}" > "$body" ;;
      gl-far) echo "{\"revoked\":false,\"expires_at\":\"$(in_days 90)\"}" > "$body" ;;
      gl-gone) echo "{\"revoked\":false,\"expires_at\":\"$(in_days -2)\"}" > "$body" ;;
      gl-none) echo '{"revoked":false,"expires_at":null}' > "$body" ;;
      gl-revoked) echo '{"revoked":true,"expires_at":null}' > "$body" ;;
      jira-dead) printf '401'; exit 0 ;;
      jira-*)
        case $url in
          */rest/api/2/myself) ;;
          */rest/pat/latest/tokens)
            case $token in
              jira-nolist) printf '404'; exit 0 ;;
              jira-soon) echo "[{\"expiringAt\":\"$(in_days 90)T00:00:00.000+0000\"},{\"expiringAt\":\"$(in_days 3)T00:00:00.000+0000\"}]" > "$body" ;;
              jira-far) echo "[{\"expiringAt\":\"$(in_days 90)T00:00:00.000+0000\"},{\"expiringAt\":null}]" > "$body" ;;
            esac ;;
        esac ;;
    esac
    printf '200'
  '';
  mkDoctor = pkgs.callPackage ../modules/lib/mk-doctor.nix { curl = stubCurl; };
  doctorChecks = import ../modules/lib/doctor-checks.nix { inherit (pkgs) lib; };
  withCheck =
    name: body:
    doctorFor {
      checks.${name} = body;
    };
  # Stands in for `defaultbrowser`: the current browser is marked with `* `.
  fakeDefaultBrowser = pkgs.writeShellScript "defaultbrowser" "printf '  chrome\n* browser\n  safari\n'";
  doctorFor =
    {
      checks ? { },
      online ? onlineOn,
    }:
    mkDoctor { inherit checks online; };
  onlineOn = {
    enable = true;
    services = {
      github = {
        url = "https://github.test";
        tokenVar = "GITHUB_PERSONAL_ACCESS_TOKEN";
        tokenFile = null;
      };
      gitlab = {
        url = "https://gitlab.test";
        tokenVar = "GITLAB_ACCESS_TOKEN";
        tokenFile = null;
      };
      jira = {
        url = "https://jira.test";
        tokenVar = "JIRA_PAT";
        tokenFile = null;
      };
    };
  };
  # A machine that has not named a GitLab or Jira host: those are skipped.
  onlyGithub = onlineOn // {
    services = onlineOn.services // {
      gitlab = onlineOn.services.gitlab // {
        url = null;
      };
      jira = onlineOn.services.jira // {
        url = null;
      };
    };
  };
  doctorWithFile =
    file:
    doctorFor {
      online = onlyGithub // {
        services = onlyGithub.services // {
          github = onlyGithub.services.github // {
            tokenFile = file;
          };
        };
      };
    };
  plain = doctorFor { };
in
{
  atelier-doctor = pkgs.runCommand "check-atelier-doctor" { } ''
    export HOME=$TMPDIR
    # Paths are baked into the script, so each doctor is built against a
    # placeholder and run as a copy pointed at this build's own temp dir;
    # a fixed path would outlive a failed build and collide across builds.
    fx=$(mktemp -d "$TMPDIR/doctor-fixture.XXXXXX")
    fixed() { # <doctor>: a copy of its script pointed at this build's fixture
      copy=$(mktemp "$fx/doctor.XXXXXX")
      sed "s|@fixture@|$fx|g" "$1/bin/atelier-doctor" > "$copy"
      chmod +x "$copy"
      echo "$copy"
    }

    expect_fail() { # <doctor> <expected substring>
      if got=$("$(fixed "$1")" 2>&1); then
        echo "expected failure containing '$2', but doctor passed: $got"; exit 1
      fi
      case "$got" in *"$2"*) ;; *) echo "missing '$2' in: $got"; exit 1;; esac
    }

    # an extra check slots in and fails the run
    expect_fail ${
      doctorFor {
        checks.extra = "problem boom";
      }
    } "extra: boom"

    # Online checks run by default. Offline (a flag, or the option) makes no
    # curl call even with every token set.
    export STUB_CURL_LOG=$TMPDIR/curl.log
    : > "$STUB_CURL_LOG"
    export GITHUB_PERSONAL_ACCESS_TOKEN=gh-dead GITLAB_ACCESS_TOKEN=gl-dead JIRA_PAT=jira-dead
    $(fixed ${plain}) --offline 2>/dev/null
    $(fixed ${
      doctorFor {
        online = onlineOn // {
          enable = false;
        };
      }
    }) 2>/dev/null
    [ ! -s "$STUB_CURL_LOG" ] || { echo "offline run called curl: $(cat "$STUB_CURL_LOG")"; exit 1; }
    unset GITHUB_PERSONAL_ACCESS_TOKEN GITLAB_ACCESS_TOKEN JIRA_PAT

    online() { # <expected substring> <env assignments...>
      want=$1; shift
      if got=$(env "$@" $(fixed ${plain}) 2>&1); then
        echo "expected failure containing '$want', but doctor passed: $got"; exit 1
      fi
      case "$got" in *"$want"*) ;; *) echo "missing '$want' in: $got"; exit 1;; esac
      for secret in "$@"; do
        case "$got" in *"''${secret#*=}"*) echo "token leaked in: $got"; exit 1;; esac
      done
    }
    online_ok() {
      env "$@" $(fixed ${plain})
    }

    online "github (GITHUB_PERSONAL_ACCESS_TOKEN): expires in 2 day(s)" GITHUB_PERSONAL_ACCESS_TOKEN=gh-soon
    online "github (GITHUB_PERSONAL_ACCESS_TOKEN): token rejected" GITHUB_PERSONAL_ACCESS_TOKEN=gh-dead
    online "gitlab (GITLAB_ACCESS_TOKEN): expires in 2 day(s)" GITLAB_ACCESS_TOKEN=gl-soon
    online "gitlab (GITLAB_ACCESS_TOKEN): expired on" GITLAB_ACCESS_TOKEN=gl-gone
    online "gitlab (GITLAB_ACCESS_TOKEN): token rejected" GITLAB_ACCESS_TOKEN=gl-dead
    online "gitlab (GITLAB_ACCESS_TOKEN): token is revoked" GITLAB_ACCESS_TOKEN=gl-revoked
    online "jira (JIRA_PAT): token rejected" JIRA_PAT=jira-dead
    online "jira (JIRA_PAT): expires in 2 day(s)" JIRA_PAT=jira-soon
    online "tokens: github: could not reach" GITHUB_PERSONAL_ACCESS_TOKEN=down
    # the warning window is adjustable
    online "gitlab (GITLAB_ACCESS_TOKEN): expires in" GITLAB_ACCESS_TOKEN=gl-far ATELIER_DOCTOR_EXPIRY_DAYS=120
    # healthy, never-expiring, expiry unreadable (validity only) and unconfigured all pass
    online_ok GITHUB_PERSONAL_ACCESS_TOKEN=gh-far GITLAB_ACCESS_TOKEN=gl-far JIRA_PAT=jira-far
    online_ok GITHUB_PERSONAL_ACCESS_TOKEN=gh-none GITLAB_ACCESS_TOKEN=gl-none
    online_ok JIRA_PAT=jira-nolist
    online_ok
    # tokenFile: read before the variable, and enough on its own
    echo gh-soon > $fx/gh-token
    : > $fx/empty-token
    : > "$STUB_CURL_LOG"
    expect_fail ${doctorWithFile "@fixture@/gh-token"} "github (GITHUB_PERSONAL_ACCESS_TOKEN): expires in 2 day(s)"
    # the file wins over a variable that would pass
    GITHUB_PERSONAL_ACCESS_TOKEN=gh-far expect_fail ${doctorWithFile "@fixture@/gh-token"} "expires in 2 day(s)"
    # an empty file falls back to the variable
    GITHUB_PERSONAL_ACCESS_TOKEN=gh-far $(fixed ${doctorWithFile "@fixture@/empty-token"}) 2>/dev/null
    # neither resolves: exits 0 but warns, and makes no call
    : > "$STUB_CURL_LOG"
    got=$($(fixed ${doctorWithFile "@fixture@/absent-token"}) 2>&1)
    case "$got" in *"github: no token to check"*"GITHUB_PERSONAL_ACCESS_TOKEN is unset"*) ;; *) echo "no warning for unresolved token: $got"; exit 1;; esac
    [ ! -s "$STUB_CURL_LOG" ] || { echo "unresolved token called curl: $(cat "$STUB_CURL_LOG")"; exit 1; }
    # no URL, no check: a service the machine did not name is skipped even with its token set
    : > "$STUB_CURL_LOG"
    GITLAB_ACCESS_TOKEN=gl-dead JIRA_PAT=jira-dead $(fixed ${
      doctorFor {
        online = onlyGithub;
      }
    }) 2>/dev/null
    [ ! -s "$STUB_CURL_LOG" ] || { echo "unconfigured service called curl: $(cat "$STUB_CURL_LOG")"; exit 1; }
    # native installer binaries: present passes, absent is named
    mkdir -p $fx/bin
    touch $fx/bin/claude && chmod +x $fx/bin/claude
    $(fixed ${
      withCheck "claude" (
        doctorChecks.binaries [
          {
            binary = "claude";
            path = "@fixture@/bin/claude";
          }
        ]
      )
    }) 2>/dev/null
    expect_fail ${
      withCheck "native-installers" (
        doctorChecks.binaries [
          {
            binary = "kiro-cli";
            path = "@fixture@/bin/kiro-cli";
          }
        ]
      )
    } "native-installers: kiro-cli is not installed at $fx/bin/kiro-cli"

    # secrets: presence only, so the value must never reach the output
    echo hunter2 > $fx/have
    : > $fx/empty
    expect_fail ${
      withCheck "secrets" (
        doctorChecks.secrets {
          have = "@fixture@/have";
          gone = "@fixture@/gone";
          empty = "@fixture@/empty";
        }
      )
    } "secrets: secret gone is not decrypted"
    case "$got" in *hunter2*) echo "secret value leaked: $got"; exit 1;; esac
    case "$got" in *"secret have"*) echo "healthy secret reported: $got"; exit 1;; esac
    case "$got" in *"secret empty"*) ;; *) echo "empty secret not reported: $got"; exit 1;; esac

    # default browser: compares the handler name, not the option value
    $(fixed ${
      withCheck "default-browser" (
        doctorChecks.defaultBrowser {
          tool = fakeDefaultBrowser;
          handler = "browser";
          browser = "duckduckgo";
        }
      )
    }) 2>/dev/null
    expect_fail ${
      withCheck "default-browser" (
        doctorChecks.defaultBrowser {
          tool = fakeDefaultBrowser;
          handler = "chrome";
          browser = "chrome";
        }
      )
    } "default-browser: default browser is 'browser', but this config sets chrome (chrome)"
    expect_fail ${
      withCheck "default-browser" (
        doctorChecks.defaultBrowser {
          tool = "@fixture@/no-such-tool";
          handler = "browser";
          browser = "duckduckgo";
        }
      )
    } "defaultbrowser is not installed"

    touch $out
  '';
}
