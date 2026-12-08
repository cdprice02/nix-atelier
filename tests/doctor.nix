# Runs the real atelier-doctor against fixture checkouts. Not an nmt test:
# nmt scrubs packages, and this needs the script to actually execute.
{ pkgs }:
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
    esac
    printf '200'
  '';
  mkDoctor = pkgs.callPackage ../lib/mkDoctor.nix { curl = stubCurl; };
  doctorFor =
    {
      pinnedRev,
      links ? { },
      checks ? { },
    }:
    mkDoctor {
      checkoutPath = "/tmp/doctor-fixture/checkout";
      inherit pinnedRev links checks;
    };
  # Hash of the fixture's fixed-date empty commit, so the config can pin it.
  fixtureRev = "c3b7ee6e39b0495eb71690b88e38066f5825526b";
  noPin = doctorFor { pinnedRev = null; };
in
pkgs.runCommand "check-atelier-doctor"
  {
    nativeBuildInputs = [ pkgs.git ];
  }
  ''
    export HOME=$TMPDIR GIT_CONFIG_GLOBAL=/dev/null
    # Paths are baked into the script, so the fixture lives at a fixed
    # path; darwin's sandbox shares /tmp, hence the clean slate.
    rm -rf /tmp/doctor-fixture
    mkdir -p /tmp/doctor-fixture

    expect_fail() { # <doctor> <expected substring>
      if got=$("$1"/bin/atelier-doctor 2>&1); then
        echo "expected failure containing '$2', but doctor passed: $got"; exit 1
      fi
      case "$got" in *"$2"*) ;; *) echo "missing '$2' in: $got"; exit 1;; esac
    }

    # missing checkout
    expect_fail ${noPin} "no checkout at /tmp/doctor-fixture/checkout"

    git init -q /tmp/doctor-fixture/checkout
    export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
    export GIT_AUTHOR_DATE="2000-01-01T00:00:00Z" GIT_COMMITTER_DATE="2000-01-01T00:00:00Z"
    git -C /tmp/doctor-fixture/checkout commit -q --allow-empty -m one
    [ "$(git -C /tmp/doctor-fixture/checkout rev-parse HEAD)" = "${fixtureRev}" ] \
      || { echo "fixture commit hash moved; update fixtureRev"; exit 1; }

    # pinned rev matches, clean: passes
    ${doctorFor { pinnedRev = fixtureRev; }}/bin/atelier-doctor
    ${noPin}/bin/atelier-doctor 2>/dev/null

    # wrong rev, naming the tag it is on
    git -C /tmp/doctor-fixture/checkout tag v1
    expect_fail ${
      doctorFor { pinnedRev = "0000000000000000000000000000000000000000"; }
    } "is on v1, but this config pins 0000000"

    # dirty
    touch /tmp/doctor-fixture/checkout/stray
    expect_fail ${noPin} "has uncommitted changes"
    rm /tmp/doctor-fixture/checkout/stray

    # dangling link, missing path, and a good link
    ln -s /tmp/doctor-fixture/checkout/config/claude /tmp/doctor-fixture/dangling
    ln -s /tmp/doctor-fixture/checkout /tmp/doctor-fixture/good
    expect_fail ${
      doctorFor {
        pinnedRev = null;
        links = {
          claude = "/tmp/doctor-fixture/dangling";
          nvim = "/tmp/doctor-fixture/absent";
          ok = "/tmp/doctor-fixture/good";
        };
      }
    } "claude: /tmp/doctor-fixture/dangling is a dangling link to /tmp/doctor-fixture/checkout/config/claude"
    expect_fail ${
      doctorFor {
        pinnedRev = null;
        links.nvim = "/tmp/doctor-fixture/absent";
      }
    } "nvim: /tmp/doctor-fixture/absent does not exist"

    # an extra check slots in and fails the run
    expect_fail ${
      doctorFor {
        pinnedRev = null;
        checks.extra = "problem boom";
      }
    } "extra: boom"

    # Online checks. A default run, with tokens set, never calls curl.
    export STUB_CURL_LOG=$TMPDIR/curl.log
    : > "$STUB_CURL_LOG"
    export GITHUB_PERSONAL_ACCESS_TOKEN=gh-dead GITLAB_TOKEN=gl-dead
    ${noPin}/bin/atelier-doctor 2>/dev/null
    [ ! -s "$STUB_CURL_LOG" ] || { echo "default run called curl: $(cat "$STUB_CURL_LOG")"; exit 1; }

    online() { # <expected substring> <env assignments...>
      want=$1; shift
      if got=$(env -u GITHUB_PERSONAL_ACCESS_TOKEN -u GITLAB_TOKEN "$@" ${noPin}/bin/atelier-doctor --online 2>&1); then
        echo "expected failure containing '$want', but doctor passed: $got"; exit 1
      fi
      case "$got" in *"$want"*) ;; *) echo "missing '$want' in: $got"; exit 1;; esac
      for secret in "$@"; do
        case "$got" in *"''${secret#*=}"*) echo "token leaked in: $got"; exit 1;; esac
      done
    }
    online_ok() {
      env -u GITHUB_PERSONAL_ACCESS_TOKEN -u GITLAB_TOKEN "$@" ${noPin}/bin/atelier-doctor --online
    }

    online "github (GITHUB_PERSONAL_ACCESS_TOKEN): expires in 2 day(s)" GITHUB_PERSONAL_ACCESS_TOKEN=gh-soon
    online "github (GH_TOKEN): token rejected" GH_TOKEN=gh-dead
    online "gitlab (GITLAB_TOKEN): expires in 2 day(s)" GITLAB_TOKEN=gl-soon
    online "gitlab (GITLAB_TOKEN): expired on" GITLAB_TOKEN=gl-gone
    online "gitlab (GITLAB_TOKEN): token rejected" GITLAB_TOKEN=gl-dead
    online "gitlab (GITLAB_TOKEN): token is revoked" GITLAB_TOKEN=gl-revoked
    online "tokens: github: could not reach" GITHUB_PERSONAL_ACCESS_TOKEN=down
    # the warning window is adjustable
    online "gitlab (GITLAB_TOKEN): expires in" GITLAB_TOKEN=gl-far ATELIER_DOCTOR_EXPIRY_DAYS=120
    # healthy, never-expiring and unconfigured all pass
    online_ok GITHUB_PERSONAL_ACCESS_TOKEN=gh-far GITLAB_TOKEN=gl-far
    online_ok GITHUB_PERSONAL_ACCESS_TOKEN=gh-none GITLAB_TOKEN=gl-none
    online_ok

    rm -rf /tmp/doctor-fixture
    touch $out
  ''
