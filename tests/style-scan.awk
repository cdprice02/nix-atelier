# Prose-style scanner: reads many files in one gawk run and prints
# "file:line: reason" for each violation.
#
# Rules:
#   - a spaced double hyphen used as a prose dash (shell option terminators
#     are recognised and left alone)
#   - an em-dash character anywhere except generated docs/tools.md, whose
#     package descriptions come from upstream
#   - change history in code comments: tense words (also when the phrase
#     wraps onto the next comment line), version references, issue references
#     (see the history function)
#
# Markdown fences and inline code are skipped (they hold commands) and only
# the dash rule applies there, since documentation legitimately names
# versions. In other files the dash rule covers every line and the history
# rule only comment lines, because a string literal can quote either.

function report(why) {
  print FILENAME ":" FNR ": " why ": " $0
  bad = 1
}

# True when the " -- " at position `at` of `text` ends a command's options
# rather than acting as a dash.
function terminator(text, at,    before, after, n, words) {
  before = substr(text, 1, at - 1)
  after = substr(text, at + 4)
  if (before ~ /^[ \t]*$/) return 1
  if (after ~ /^-/) return 1
  n = split(before, words, /[ \t]+/)
  return words[n] ~ /^("?nixpkgs#[a-z-]+"?|-s|-q|nh|nvd|nix-darwin|home-manager)$/
}

function dash(text,    rest, at, offset) {
  offset = 0
  rest = text
  if (kind == "md" ? text ~ / --$/ : (text ~ /[^-] --$/ && !terminator(text, length(text) - 2))) {
    report("prose dash")
    return
  }
  while ((at = index(rest, " -- ")) > 0) {
    if (kind == "md" || !terminator(text, offset + at)) {
      report("prose dash")
      return
    }
    offset += at + 3
    rest = substr(text, offset + 1)
  }
}

# A two-word phrase split across two comment lines is joined before matching;
# only a match that straddles the break is new, the rest was seen on its own
# line.
function wrapped(prev, text,    joined, from) {
  joined = tolower(prev " " text)
  from = 1
  while (match(substr(joined, from), /\y(no longer|used to|found by)\y/)) {
    if (from + RSTART - 1 <= length(prev) && from + RSTART + RLENGTH - 2 > length(prev)) return 1
    from += RSTART
  }
  return 0
}

function history(text,    lower) {
  lower = tolower(text)
  if (lower ~ /\y(previously|no longer|used to|found by)\y/) report("history word")
  else if (lower ~ /\yv[0-9]+(\.[0-9]+)*\y/) report("version reference")
  else if (text ~ /(^|[^&A-Za-z0-9])#[0-9]+\y/) report("issue reference")
}

FNR == 1 {
  kind = (FILENAME ~ /\.md$/) ? "md" : "other"
  fence = 0
  prev = ""
}

$0 ~ /—/ && FILENAME !~ /(^|\/)docs\/tools\.md$/ { report("em-dash") }

kind == "md" {
  if ($0 ~ /^[ \t]*```/) { fence = !fence; next }
  if (fence) next
  prose = $0
  gsub(/`[^`]*`/, "", prose)
  dash(prose)
  next
}

{
  dash($0)
  if ($0 ~ /^[ \t]*#/) {
    history($0)
    body = $0
    sub(/^[ \t]*#+[ \t]*/, "", body)
    if (prev != "" && wrapped(prev, body)) report("history word")
    prev = body
  } else {
    prev = ""
  }
}

END { exit bad }
