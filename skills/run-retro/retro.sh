#!/usr/bin/env bash
# retro.sh: what a retrospective reads before it proposes anything. It writes nothing.
# Run it from inside the project.
#
#   retro.sh rastro [--base <rama>] [--desde <commit>]   what git and docs/ recorded of the work
#   retro.sh instrucciones [--dias <n>]                  what the project has written for the agent
#   retro.sh chequeos                                    what runs by itself, and what is written but broken
#
# Contract:
# - rastro covers the commits of the current branch that are not in the base branch, without
#   merges. The base comes from --base, else MAIN= in .claude/hooks/guard-git.sh, else the only
#   local branch called main or master, else the main branch of origin. With --desde it covers
#   <commit>..HEAD. On the base branch, on a branch with no commits of its own, or when the base
#   cannot be resolved, it covers the last 20 commits and a `nota:` line says why.
#   It prints `trabajo:`, one `commit: <hash> <date> <subject>` per commit (oldest first), then
#   `rehecho:` for a commit that fixes or reverts (subject starts with fix or revert, or holds the
#   word corrige, arregla, deshace or revierte) and touches a file an earlier commit of the same
#   work changed; `retocado:` for a file changed by three or more commits; `revisión rechazada:`
#   for each rejected verdict of this branch or of one of these commits in
#   agent-workflow/revisiones inside the git folder; `atajo:` and `descartado:` for each row of
#   "Atajos provisorios" and "Descartado" of docs/estado.md that the work added or changed;
#   `sin commitear:` per file of git status; `traspaso:` when HANDOFF.md exists; and a last line
#   `rastro: N commits, N rehechos, N archivos retocados, N revisiones rechazadas, N atajos,
#   N descartes, N archivos sin commitear`.
# - instrucciones reads CLAUDE.md, AGENTS.md and .claude/CLAUDE.md, outside code fences. It
#   prints `archivo: <file>, N palabras`, and for each line that holds a date (yyyy-mm-dd or
#   dd/mm/yyyy; the latest one of the line counts) `con fecha: file:line: date (N días): text`,
#   or `vieja:` instead when it is more than --dias days old (90 by default). For each path
#   between backticks in a dated line (it has a `/` and ends in `/` or in an extension) that is
#   not in the project: `no existe: file:line: path`. Then one `descartado: file:line: what
#   (why)` per row of "Descartado" of docs/estado.md, and a last line `instrucciones: N archivos,
#   N palabras, N líneas con fecha (N de más de D días), N rutas que no existen, N descartes`.
#   Today comes from RETRO_HOY (yyyy-mm-dd) when it is set.
# - chequeos prints `ci:` per CI file, `hook de git:` per git hook that travels with the repo
#   (.husky, pre-commit, lefthook, core.hooksPath; a hook in .git/hooks is listed as local and
#   does not count), `hook del agente:` per "command" of .claude/settings.json, `comando:
#   file:line: text` per line of a shell code fence (Unix or Windows) of the instruction files, `no existe:` for
#   a written command whose npm script is not in package.json or whose script file is not in
#   the project, `suelto:` for a script of package.json named test*, lint*, type*, check*,
#   format* or fmt* that no instruction file, hook, CI file or other script runs, `sin
#   guardrail:` when there is no CI, no shared git hook and no agent hook, and a last line
#   `chequeos: N de CI, N hooks de git, N hooks del agente, N comandos escritos (N que no
#   existen), N scripts sueltos`.
# - It reads text: it does not run any command it lists, and it does not parse JSON beyond the
#   keys of "scripts" in package.json and the "command" values of settings.json.
# - Exit: 0 done; 1 rastro outside a git repo; 2 the repo has no commits; 3 --base or --desde
#   names something that does not exist; 5 wrong usage.

usage() {
  echo "Uso: retro.sh rastro [--base <rama>] [--desde <commit>] | instrucciones [--dias <n>] | chequeos (desde adentro del proyecto)"
  exit 5
}

cmd=${1:-}
[ -n "$cmd" ] || usage
shift
base=""; desde=""; dias=90
case "$cmd" in
  rastro)
    while [ $# -gt 0 ]; do
      case "$1" in
        --base) [ $# -ge 2 ] || usage; base=$2; shift 2 ;;
        --desde) [ $# -ge 2 ] || usage; desde=$2; shift 2 ;;
        *) usage ;;
      esac
    done ;;
  instrucciones)
    while [ $# -gt 0 ]; do
      case "$1" in
        --dias) [ $# -ge 2 ] || usage; dias=$2; shift 2 ;;
        *) usage ;;
      esac
    done
    case "$dias" in '' | *[!0-9]*) usage ;; esac ;;
  chequeos) [ $# -eq 0 ] || usage ;;
  *) usage ;;
esac

git=1
root=$(git rev-parse --show-toplevel 2>/dev/null) || { root=$(pwd); git=0; }
if [ "$cmd" = rastro ] && [ "$git" -eq 0 ]; then echo "No es un repositorio git."; exit 1; fi
cd "$root" || exit 1

# pl <n> <singular> <plural>: the number with its word.
pl() { if [ "$1" -eq 1 ]; then echo "$1 $2"; else echo "$1 $3"; fi; }
instr=""
for f in CLAUDE.md AGENTS.md .claude/CLAUDE.md; do [ -f "$f" ] && instr="$instr $f"; done

# resolve_base: sets base (and from, where it came from) unless --base already did. It never guesses:
# 1 when nothing says which one it is, 2 when it is not in this clone. A clone with no local copy of
# the base uses the one of origin. The same function is in revision.sh, merge.sh, contrato.sh and
# retro.sh, because each skill works on its own; tests/plantilla.test.sh fails if one differs.
resolve_base() {
  local b found=""
  if [ -z "$base" ] && [ -f .claude/hooks/guard-git.sh ]; then
    base=$(sed -n 's/^MAIN=//p' .claude/hooks/guard-git.sh | head -1 | tr -d '\r"'"'")
    [ -n "$base" ] && from="MAIN= de .claude/hooks/guard-git.sh"
  fi
  if [ -z "$base" ]; then
    for b in main master; do
      git show-ref --verify -q "refs/heads/$b" && found="$found $b"
    done
    set -- $found
    if [ $# -eq 1 ]; then
      base=$1; from="la única rama main o master de este clon"
    elif [ $# -eq 0 ]; then
      base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD)
      from="la rama principal de origin"
    fi
  fi
  [ -n "$base" ] || return 1
  git rev-parse --verify -q "$base^{commit}" >/dev/null && return 0
  git rev-parse --verify -q "origin/$base^{commit}" >/dev/null || return 2
  base="origin/$base"
}
# branch_start: sets since, the commit where this branch leaves the base, and ahead, the remote branch
# it was measured from when the local base is behind it (no fetch is done here): what was brought in
# from the base is not of this branch. The same function is in revision.sh, contrato.sh and retro.sh:
# a test fails if they differ.
branch_start() {
  local up later
  ahead=""
  since=$(git merge-base "$base" HEAD 2>/dev/null) || { since=""; return 1; }
  up=$(git rev-parse --abbrev-ref "$base@{upstream}" 2>/dev/null) || up=""
  if [ -z "$up" ] && git show-ref --verify -q "refs/remotes/origin/$base"; then up="origin/$base"; fi
  [ -n "$up" ] && [ "$(git rev-parse "$up")" != "$(git rev-parse "$base")" ] || return 0
  git merge-base --is-ancestor "$base" "$up" || return 0
  later=$(git merge-base "$up" HEAD)
  if [ -n "$later" ] && [ "$later" != "$since" ]; then since=$later; ahead=$up; fi
  return 0
}

# ------------------------------------------------------------------ rastro
if [ "$cmd" = rastro ]; then
  git rev-parse -q --verify HEAD >/dev/null || { echo "El repositorio no tiene commits."; exit 2; }
  branch=$(git branch --show-current)
  label="rama $branch"
  [ -n "$branch" ] || label="HEAD suelto en $(git rev-parse --short HEAD)"
  since=""; note=""; how=""
  if [ -n "$desde" ]; then
    git rev-parse -q --verify "$desde^{commit}" >/dev/null || { echo "No existe el commit '$desde'."; exit 3; }
    since=$(git rev-parse "$desde^{commit}")
    how="desde $(git rev-parse --short "$since")"
  else
    given=$base; from=""
    if ! resolve_base; then
      [ -z "$given" ] || { echo "La rama base '$base' no existe en este clon."; exit 3; }
      base=""
    fi
    if [ -z "$base" ]; then
      note="no se pudo resolver la rama base (con --base <rama> se elige)"
    elif [ "$branch" != "$base" ]; then
      if ! branch_start; then
        note="$label y $base no tienen un commit en común"
      elif [ "$(git rev-list --count --no-merges "$since..HEAD")" -eq 0 ]; then
        note="$label no tiene commits fuera de $base"; since=""
      else
        how="contra $base"
        [ -z "$ahead" ] || note="se mide desde $ahead, que está más adelante que $base"
      fi
    fi
  fi
  if [ -n "$since" ]; then
    range=("$since..HEAD")
    from=$since
  else
    range=(-n 20 HEAD)
    oldest=$(git rev-list --no-merges -n 20 HEAD | tail -1)
    from=$(git rev-parse -q --verify "$oldest^" 2>/dev/null) || from=$(git hash-object -t tree /dev/null)
  fi
  total=$(git rev-list --count --no-merges "${range[@]}")
  if [ -n "$since" ]; then
    echo "trabajo: $label $how, $(pl "$total" commit commits)"
  else
    echo "trabajo: $label, $(if [ "$total" -eq 1 ]; then echo "su último commit"; else echo "sus últimos $total commits"; fi) (con --desde <commit> se elige otro tramo)"
  fi
  [ -n "$note" ] && echo "nota: $note"

  hashes=" $(git rev-list --no-merges "${range[@]}" | tr '\n' ' ')"
  out=$(git -c core.quotePath=false log --no-merges --reverse --date=short --format='%x01%h %ad %s' --name-only "${range[@]}" |
    awk '
      /^\001/ {
        line = substr($0, 2); h = line; sub(/ .*/, "", h)
        subj = line; sub(/^[^ ]+ [^ ]+ /, "", subj)
        print "commit: " line
        low = tolower(subj)
        fix = (low ~ /^(fix|revert)([^a-z]|$)/ || low ~ /(^|[^a-z])(corrige|arregla|deshace|revierte)([^a-z]|$)/)
        told = 0; next
      }
      /^$/ { next }
      {
        if (fix && !told && ($0 in last)) {
          redo[++nr] = "rehecho: " h " " subj " (toca " $0 ", que ya había cambiado " last[$0] ")"; told = 1
        }
        if (!($0 in cnt)) order[++nf] = $0
        cnt[$0]++; last[$0] = h
      }
      END {
        for (i = 1; i <= nr; i++) print redo[i]
        for (i = 1; i <= nf; i++) if (cnt[order[i]] >= 3) { print "retocado: " order[i] ": " cnt[order[i]] " commits"; nt++ }
        print "\002" nr + 0 " " nt + 0
      }')
  printf '%s\n' "$out" | grep -v '^'$'\002'
  set -- $(printf '%s\n' "$out" | sed -n 's/^'$'\002''//p')
  redone=${1:-0}; touched=${2:-0}

  rejected=0
  log="$(git rev-parse --git-common-dir)/agent-workflow/revisiones"
  if [ -f "$log" ]; then
    while read -r c verdict b when _; do
      [ "$verdict" = rechazada ] || continue
      case "$hashes" in *" $c "*) ;; *) [ -n "$branch" ] && [ "$b" = "$branch" ] || continue ;; esac
      short=$(git rev-parse -q --short "$c" 2>/dev/null) || short=$(printf '%s' "$c" | cut -c1-7)
      echo "revisión rechazada: $short $when"
      rejected=$((rejected + 1))
    done < <(tr -d '\r' < "$log")
  fi

  shortcuts=0; dropped=0
  if [ -f docs/estado.md ]; then
    rows=$(git diff "$from" -- docs/estado.md 2>/dev/null | awk '
      FILENAME == "-" { if ($0 ~ /^\+/ && $0 !~ /^\+\+\+/) { l = substr($0, 2); sub(/\r$/, "", l); added[l] = 1 } next }
      { sub(/\r$/, "") }
      /^## / { sec = ""; body = 0 }
      /^## +Atajos/ { sec = "atajo" }
      /^## +Descartado/ { sec = "descartado" }
      sec != "" && /^\|/ {
        if ($0 ~ /^\|[ :|-]+$/) { body = 1; next }
        if (!body || $0 ~ /<[^ <>][^<>]*>/ || !($0 in added)) next
        n = split($0, cell, "|")
        for (i = 2; i <= 3; i++) { gsub(/^[ \t]+|[ \t]+$/, "", cell[i]) }
        if (sec == "atajo") print "atajo: docs/estado.md:" FNR ": " cell[2] ": " cell[3]
        else print "descartado: docs/estado.md:" FNR ": " cell[2]
      }' - docs/estado.md)
    if [ -n "$rows" ]; then
      printf '%s\n' "$rows"
      shortcuts=$(printf '%s\n' "$rows" | grep -c '^atajo: ')
      dropped=$(printf '%s\n' "$rows" | grep -c '^descartado: ')
    fi
  fi

  loose=0
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    path=${line:3}
    case "$path" in *" -> "*) path=${path##* -> } ;; esac
    echo "sin commitear: $path"
    loose=$((loose + 1))
  done < <(git -c core.quotePath=false status --porcelain)
  [ -f HANDOFF.md ] && echo "traspaso: HANDOFF.md (un trabajo que se cortó para retomarlo en otra sesión)"

  echo "rastro: $(pl "$total" commit commits), $(pl "$redone" rehecho rehechos), $(pl "$touched" "archivo retocado" "archivos retocados"), $(pl "$rejected" "revisión rechazada" "revisiones rechazadas"), $(pl "$shortcuts" atajo atajos), $(pl "$dropped" descarte descartes), $(pl "$loose" "archivo sin commitear" "archivos sin commitear")"
  exit 0
fi

# ------------------------------------------------------------------ instrucciones
if [ "$cmd" = instrucciones ]; then
  today=${RETRO_HOY:-$(date +%F)}
  files=0; words=0; dated=0; old=0; missing=0
  for f in $instr; do
    w=$(wc -w < "$f" | tr -d ' ')
    files=$((files + 1)); words=$((words + w))
    echo "archivo: $f, $w palabras"
    while IFS=$'\t' read -r tag a b; do
      case "$tag" in
        D) dated=$((dated + 1)); echo "con fecha: $f:$a: $b" ;;
        V) dated=$((dated + 1)); old=$((old + 1)); echo "vieja: $f:$a: $b" ;;
        P) if [ ! -e "$b" ]; then missing=$((missing + 1)); echo "no existe: $f:$a: $b"; fi ;;
      esac
    done < <(awk -v today="$today" -v max="$dias" '
      function jdn(y, m, d,   a, y2, m2) {
        a = int((14 - m) / 12); y2 = y + 4800 - a; m2 = m + 12 * a - 3
        return d + int((153 * m2 + 2) / 5) + 365 * y2 + int(y2 / 4) - int(y2 / 100) + int(y2 / 400) - 32045
      }
      function take(y, m, d,   j) {
        if (y < 1900 || m < 1 || m > 12 || d < 1 || d > 31) return
        j = jdn(y, m, d)
        if (j > best) { best = j; when = sprintf("%04d-%02d-%02d", y, m, d) }
      }
      BEGIN { now = jdn(substr(today, 1, 4) + 0, substr(today, 6, 2) + 0, substr(today, 9, 2) + 0) }
      { sub(/\r$/, "") }
      /^[ \t]*(```|~~~)/ { fence = !fence; next }
      fence { next }
      {
        best = -1; s = $0
        while (match(s, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) {
          t = substr(s, RSTART, 10); take(substr(t, 1, 4) + 0, substr(t, 6, 2) + 0, substr(t, 9, 2) + 0)
          s = substr(s, RSTART + 10)
        }
        s = $0
        while (match(s, /[0-9][0-9]?\/[0-9][0-9]?\/[0-9][0-9][0-9][0-9]/)) {
          t = substr(s, RSTART, RLENGTH); split(t, p, "/"); take(p[3] + 0, p[2] + 0, p[1] + 0)
          s = substr(s, RSTART + RLENGTH)
        }
        if (best < 0) next
        age = now - best
        n = split($0, word, /[ \t]+/); text = ""; k = 0
        for (i = 1; i <= n && k < 10; i++) if (word[i] != "") { text = text (k ? " " : "") word[i]; k++ }
        for (; i <= n; i++) if (word[i] != "") { text = text "..."; break }
        if (age < 0) span = "fecha futura"; else span = age (age == 1 ? " día" : " días")
        print (age > max ? "V" : "D") "\t" FNR "\t" when " (" span "): " text
        n = split($0, part, "`")
        for (i = 2; i <= n; i += 2) {
          t = part[i]
          if (t == "" || t ~ /[ <>*$~(]/ || t ~ /\.\.\./ || t ~ /:\/\// || t ~ /^-/ || t !~ /\//) continue
          sub(/:[0-9]+(-[0-9]+)?$/, "", t)
          if (t ~ /\/$/ || t ~ /\.[A-Za-z][A-Za-z0-9]*$/) print "P\t" FNR "\t" t
        }
      }' "$f")
  done
  drops=0
  if [ -f docs/estado.md ]; then
    rows=$(awk '
      { sub(/\r$/, "") }
      /^## / { on = ($0 ~ /^## +Descartado/); body = 0; next }
      on && /^\|/ {
        if ($0 ~ /^\|[ :|-]+$/) { body = 1; next }
        if (!body || $0 ~ /<[^ <>][^<>]*>/) next
        split($0, cell, "|")
        for (i = 2; i <= 3; i++) gsub(/^[ \t]+|[ \t]+$/, "", cell[i])
        if (cell[2] == "") next
        print "descartado: docs/estado.md:" FNR ": " cell[2] (cell[3] != "" ? " (" cell[3] ")" : "")
      }' docs/estado.md)
    if [ -n "$rows" ]; then printf '%s\n' "$rows"; drops=$(printf '%s\n' "$rows" | grep -c '^descartado: '); fi
  fi
  if [ "$files" -eq 0 ]; then
    echo "instrucciones: no hay CLAUDE.md ni AGENTS.md, $(pl "$drops" descarte descartes)"
  else
    echo "instrucciones: $(pl "$files" archivo archivos), $(pl "$words" palabra palabras), $(pl "$dated" "línea con fecha" "líneas con fecha") ($old de más de $dias días), $(pl "$missing" "ruta que no existe" "rutas que no existen"), $(pl "$drops" descarte descartes)"
  fi
  exit 0
fi

# ------------------------------------------------------------------ chequeos
ci=0; ghooks=0; ahooks=0; written=0; broken=0; idle=0
ran=""   # text of everything that runs something: instruction files, CI, shared hooks, agent hooks, package.json
for f in .github/workflows/*.yml .github/workflows/*.yaml .gitlab-ci.yml .circleci/config.yml azure-pipelines.yml bitbucket-pipelines.yml Jenkinsfile; do
  [ -f "$f" ] || continue
  echo "ci: $f"; ci=$((ci + 1)); ran="$ran $f"
done
seen=" "
ghook() {  # ghook <file>: a git hook that travels with the repo.
  case "$seen" in *" $1 "*) return ;; esac
  seen="$seen$1 "
  echo "hook de git: $1"; ghooks=$((ghooks + 1)); ran="$ran $1"
}
for f in .husky/*; do
  [ -f "$f" ] || continue
  case "${f##*/}" in _*) continue ;; esac
  ghook "$f"
done
for f in .pre-commit-config.yaml lefthook.yml lefthook.yaml .lefthook.yml; do [ -f "$f" ] && ghook "$f"; done
if [ "$git" -eq 1 ]; then
  hp=$(git config --get core.hooksPath)
  if [ -n "$hp" ]; then
    hp=${hp%/}
    for f in "$hp"/*; do [ -f "$f" ] && ghook "$f"; done
  else
    hd=$(git rev-parse --git-path hooks)
    for f in "$hd"/*; do
      [ -f "$f" ] || continue
      case "$f" in *.sample) continue ;; esac
      echo "hook de git: $f (local: no viaja con el repo)"
    done
  fi
fi
agent=""
if [ -f .claude/settings.json ]; then
  agent=$(awk '
    { sub(/\r$/, ""); s = $0
      while (match(s, /"command"[ \t]*:[ \t]*"/)) {
        s = substr(s, RSTART + RLENGTH); v = ""
        while (length(s) > 0) {
          c = substr(s, 1, 1)
          if (c == "\\") { v = v substr(s, 2, 1); s = substr(s, 3); continue }
          if (c == "\"") { s = substr(s, 2); break }
          v = v c; s = substr(s, 2)
        }
        print v
      }
    }' .claude/settings.json)
  if [ -n "$agent" ]; then
    while IFS= read -r line; do echo "hook del agente: $line"; ahooks=$((ahooks + 1)); done <<< "$agent"
  fi
fi

scripts=""
if [ -f package.json ]; then
  # The keys of the "scripts" object: a scan that skips strings, so a brace inside a value does not close it.
  scripts=$(awk '
    { sub(/\r$/, ""); text = text $0 "\n" }
    END {
      if (!match(text, /"scripts"[ \t\n]*:[ \t\n]*\{/)) exit
      s = substr(text, RSTART + RLENGTH); depth = 1; key = 1
      while (length(s) > 0 && depth > 0) {
        c = substr(s, 1, 1)
        if (c == "\"") {
          v = ""; s = substr(s, 2)
          while (length(s) > 0) {
            c = substr(s, 1, 1)
            if (c == "\\") { v = v substr(s, 1, 2); s = substr(s, 3); continue }
            if (c == "\"") { s = substr(s, 2); break }
            v = v c; s = substr(s, 2)
          }
          if (depth == 1 && key) { print v; key = 0 }
          continue
        }
        if (c == "{") depth++
        else if (c == "}") depth--
        else if (c == "," && depth == 1) key = 1
        s = substr(s, 2)
      }
    }' package.json)
fi
has_script() { printf '%s\n' "$scripts" | grep -qxF -- "$1"; }

for f in $instr; do
  ran="$ran $f"
  while IFS=$'\t' read -r num text; do
    [ -n "$text" ] || continue
    echo "comando: $f:$num: $text"; written=$((written + 1))
    set -f; set -- $text; set +f
    why=""
    case "${1:-}" in
      npm | pnpm | yarn)
        script=""
        case "${2:-}" in
          test | start) script=$2 ;;
          run | run-script) script=${3:-} ;;
        esac
        if [ -n "$script" ] && [ -f package.json ] && ! has_script "$script"; then
          why="package.json no tiene el script \"$script\""
        fi ;;
      bash | sh | node | python | python3)
        shift; target=""
        for a in "$@"; do
          case "$a" in -*) continue ;; esac
          target=$a; break
        done
        case "$target" in
          '' | *'<'* | *'$'* | *'*'* | *'"'* | *"'"*) ;;
          *.*) [ -e "$target" ] || why="no está $target" ;;
        esac ;;
    esac
    if [ -n "$why" ]; then echo "no existe: $f:$num: $text ($why)"; broken=$((broken + 1)); fi
  done < <(awk '
    { sub(/\r$/, "") }
    /^[ \t]*(```|~~~)/ {
      if (fence) { fence = 0; shell = 0; next }
      fence = 1; tag = $0; sub(/^[ \t]*(```|~~~)[ \t]*/, "", tag); sub(/[ \t].*$/, "", tag)
      shell = (tolower(tag) ~ /^(bash|sh|shell|zsh|console|powershell|pwsh|ps1|cmd|bat)?$/)
      next
    }
    fence && shell {
      t = $0; sub(/^[ \t]+/, "", t); sub(/^\$ /, "", t); sub(/[ \t]+$/, "", t)
      if (t == "" || t ~ /^#/) next
      print FNR "\t" t
    }' "$f")
done

if [ -n "$scripts" ]; then
  hay=$( { for f in $ran; do cat "$f" 2>/dev/null; done; printf '%s\n' "$agent"; cat package.json; } | tr -d '\r')
  while IFS= read -r name; do
    case "$name" in test* | lint* | type* | check* | format* | fmt*) ;; *) continue ;; esac
    esc=$(printf '%s' "$name" | sed 's/[.[\*^$()+?{|]/\\&/g')
    if ! printf '%s\n' "$hay" | grep -Eq "(npm|pnpm|yarn)( run| run-script)? ${esc}([^A-Za-z0-9:_-]|\$)"; then
      echo "suelto: package.json: $name (no lo corre ningún archivo de instrucciones, hook, CI ni otro script)"
      idle=$((idle + 1))
    fi
  done <<< "$scripts"
fi

if [ "$ci" -eq 0 ] && [ "$ghooks" -eq 0 ] && [ "$ahooks" -eq 0 ]; then
  echo "sin guardrail: nada corre solo en este repo (ni CI, ni hooks de git que viajen con él, ni hooks del agente)"
fi
echo "chequeos: $ci de CI, $(pl "$ghooks" "hook de git" "hooks de git"), $(pl "$ahooks" "hook del agente" "hooks del agente"), $(pl "$written" "comando escrito" "comandos escritos") ($broken que no $(if [ "$broken" -eq 1 ]; then echo existe; else echo existen; fi)), $(pl "$idle" "script suelto" "scripts sueltos")"
exit 0
