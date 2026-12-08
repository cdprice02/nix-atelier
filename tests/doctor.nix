# Runs the real atelier-doctor against fixture checkouts. Not an nmt test:
# nmt scrubs packages, and this needs the script to actually execute.
{ pkgs }:
let
  mkDoctor = pkgs.callPackage ../lib/mkDoctor.nix { };
  doctorChecks = import ../lib/doctorChecks.nix { inherit (pkgs) lib; };
  withCheck =
    name: body:
    doctorFor {
      pinnedRev = null;
      checks.${name} = body;
    };
  # Stands in for `defaultbrowser`: the current browser is marked with `* `.
  fakeDefaultBrowser = pkgs.writeShellScript "defaultbrowser" "printf '  chrome\n* browser\n  safari\n'";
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

    # native installer binaries: present passes, absent is named
    mkdir -p /tmp/doctor-fixture/bin
    touch /tmp/doctor-fixture/bin/claude && chmod +x /tmp/doctor-fixture/bin/claude
    ${
      withCheck "claude" (
        doctorChecks.binaries [
          {
            binary = "claude";
            path = "/tmp/doctor-fixture/bin/claude";
          }
        ]
      )
    }/bin/atelier-doctor 2>/dev/null
    expect_fail ${
      withCheck "native-installers" (
        doctorChecks.binaries [
          {
            binary = "kiro-cli";
            path = "/tmp/doctor-fixture/bin/kiro-cli";
          }
        ]
      )
    } "native-installers: kiro-cli is not installed at /tmp/doctor-fixture/bin/kiro-cli"

    # secrets: presence only, so the value must never reach the output
    echo hunter2 > /tmp/doctor-fixture/have
    : > /tmp/doctor-fixture/empty
    expect_fail ${
      withCheck "secrets" (
        doctorChecks.secrets {
          have = "/tmp/doctor-fixture/have";
          gone = "/tmp/doctor-fixture/gone";
          empty = "/tmp/doctor-fixture/empty";
        }
      )
    } "secrets: secret gone is not decrypted"
    case "$got" in *hunter2*) echo "secret value leaked: $got"; exit 1;; esac
    case "$got" in *"secret have"*) echo "healthy secret reported: $got"; exit 1;; esac
    case "$got" in *"secret empty"*) ;; *) echo "empty secret not reported: $got"; exit 1;; esac

    # default browser: compares the handler name, not the option value
    ${
      withCheck "default-browser" (
        doctorChecks.defaultBrowser {
          tool = fakeDefaultBrowser;
          handler = "browser";
          browser = "duckduckgo";
        }
      )
    }/bin/atelier-doctor 2>/dev/null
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
          tool = "/tmp/doctor-fixture/no-such-tool";
          handler = "browser";
          browser = "duckduckgo";
        }
      )
    } "defaultbrowser is not installed"

    rm -rf /tmp/doctor-fixture
    touch $out
  ''
