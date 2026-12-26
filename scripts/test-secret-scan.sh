#!/bin/sh
# Launch Sequence sets strict mode off on the inherited job. Global variables lose.
awk '
  /^[^[:space:]#]/ { sast = ($0 == "sast:"); vars = 0 }
  sast && /^  [^[:space:]#]/ { vars = ($0 == "  variables:") }
  vars && /^    GITLEAKS_STRICT: "true"$/ { found = 1 }
  END { if (!found) { print "Set GITLEAKS_STRICT on sast.variables"; exit 1 } }
' .gitlab-ci.yml
