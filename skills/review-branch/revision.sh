#!/usr/bin/env bash
# revision.sh: what a review covers, and the verdict each commit got.
# Run it from inside the repo, on the branch under review.
#
#   revision.sh alcance [--base <rama>]   what would be reviewed
#   revision.sh registrar aprobada|rechazada <commit revisado>
#   revision.sh estado                    the verdict of the current commit
#
# Contract:
# - alcance prints the branch, the base branch and where it came from, the commit range
#   (desde = merge base, hasta = HEAD), the files changed in that range, the changes that are
#   not committed (a review does not cover them) and the row of docs/estado.md that names the
#   branch. The base comes from --base, else MAIN= in .claude/hooks/guard-git.sh, else the only
#   local branch called main or master, else the main branch of origin. It never guesses. In a clone
#   with no local copy of the base, the one of origin is used.
#   When the local base is behind its remote branch (no fetch is done here), the range starts
#   at the remote one: what is already published there is not this branch's work.
# - alcance also prints the last verdict the branch got, when that commit is still in it, and the
#   files whose content on the branch changed since: a second review reads those. What only the
#   base brought in is left out.
# - registrar refuses when HEAD is no longer the reviewed commit: a verdict is about the code the
#   reviewers read. It appends "<commit> <veredicto> <rama> <fecha>" to agent-workflow/revisiones inside
#   the git folder shared by every worktree. It writes nothing in the working tree.
# - estado answers for the commit HEAD is on: a verdict on an earlier commit does not count. Two
#   rejections in a row do count, also when a new commit came after them: a person decides then.
# - Exit: 0 done (for estado: this commit is approved); 1 not a git repo; 2 nothing to review;
#   3 the base branch could not be resolved; 4 tracked files have uncommitted changes, so there
#   is no commit to give a verdict on; 5 wrong usage; 6 this commit has no verdict; 7 this
#   commit was rejected; 8 HEAD moved away from the reviewed commit; 9 the branch
#   has two or more rejections in a row and this commit is not approved.

usage() {
  echo "Uso: revision.sh alcance [--base <rama>] | registrar aprobada|rechazada <commit revisado> | estado"
  exit 5
}

cmd=${1:-}
[ -n "$cmd" ] || usage
shift
git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "No es un repositorio git."; exit 1; }
cd "$(git rev-parse --show-toplevel)" || exit 1

branch=$(git branch --show-current)
head=$(git rev-parse HEAD 2>/dev/null)
log="$(git rev-parse --git-common-dir)/agent-workflow/revisiones"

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

handover="Dos rechazos seguidos o más: no se sigue arreglando, revisando ni mergeando. Se le pasa a la persona."

# rejections <rama>: how many rejections in a row the branch has at the end of the log.
rejections() {
  [ -f "$log" ] || { echo 0; return; }
  awk -v b="$1" '$3 == b { n = ($2 == "rechazada") ? n + 1 : 0 } END { print n + 0 }' "$log"
}

case $cmd in
  alcance)
    base=""; from=""
    while [ $# -gt 0 ]; do
      case $1 in
        --base) [ $# -ge 2 ] || usage; base=$2; from="--base"; shift 2 ;;
        *) usage ;;
      esac
    done
    resolve_base
    case $? in
      1) echo "No se pudo resolver la rama base. Pasala con: revision.sh alcance --base <rama>"; exit 3 ;;
      2) echo "La rama base '$base' ($from) no existe en este clon. Pasala con: revision.sh alcance --base <rama>"; exit 3 ;;
    esac
    if [ -z "$branch" ]; then echo "HEAD no está en una rama: no hay rama que revisar."; exit 2; fi
    if [ "$branch" = "$base" ]; then
      echo "Estás en la rama base ($base): no hay rama que revisar."
      exit 2
    fi
    branch_start || { echo "'$branch' y '$base' no tienen un commit en común."; exit 3; }
    [ -z "$ahead" ] || from="$from; se mide desde $ahead, que está más adelante"
    commits=$(git rev-list --count "$since..HEAD")
    if [ "$commits" -eq 0 ]; then
      echo "'$branch' no tiene commits que no estén en la rama base ($base): no hay nada que revisar."
      exit 2
    fi
    files=$(git diff --name-status "$since" HEAD)
    loose=$(git status --short)
    prev=""
    [ -f "$log" ] && prev=$(awk -v b="$branch" '$3 == b { v = $2 " " $1 } END { print v }' "$log")
    echo "rama: $branch"
    echo "base: $base ($from)"
    echo "desde: $since"
    echo "hasta: $head"
    echo "commits: $commits"
    echo "archivos: $(printf '%s\n' "$files" | grep -c .)"
    printf '%s\n' "$files" | sed 's/^/  /'
    if [ -z "$prev" ]; then
      echo "revisión anterior: ninguna"
    elif ! git merge-base --is-ancestor "${prev#* }" HEAD 2>/dev/null; then
      echo "revisión anterior: ninguna que sirva: el commit revisado ($prev) ya no está en la rama"
    else
      old=${prev#* }
      # The files of the branch, now or at that commit: a change undone since then counts too.
      own=$( { git diff --name-only "$since" HEAD; git diff --name-only "$(git merge-base "$since" "$old")" "$old"; } | sort -u)
      moved=$(git diff --name-only "$old" HEAD | grep -Fx -e "$own")
      echo "revisión anterior: $prev"
      echo "cambió desde entonces: $(printf '%s\n' "$moved" | grep -c .)"
      [ -n "$moved" ] && printf '%s\n' "$moved" | sed 's/^/  /'
    fi
    echo "sin commitear: $(printf '%s\n' "$loose" | grep -c .)"
    [ -n "$loose" ] && printf '%s\n' "$loose" | sed 's/^/  /'
    if [ ! -f docs/estado.md ]; then
      echo "paso: no hay docs/estado.md"
    else
      row=$(tr -d '\r' < docs/estado.md | awk -v b="$branch" '
        /^## / { on = ($0 == "## Pasos") }
        on && /^\|/ {
          n = split($0, cell, "|")
          for (i = 2; i < n; i++) {
            c = cell[i]; gsub(/^[ `]+|[ `]+$/, "", c)
            if (c == b) { print; exit }
          }
        }')
      if [ -n "$row" ]; then echo "paso: $row"
      else echo "paso: ninguna fila de docs/estado.md nombra esta rama"; fi
    fi
    ;;

  registrar)
    verdict=${1:-}
    case $verdict in aprobada|rechazada) ;; *) usage ;; esac
    reviewed=$(git rev-parse --verify -q "${2:-}^{commit}") || usage
    if [ -z "$branch" ]; then echo "HEAD no está en una rama: no hay rama a la que anotarle el veredicto."; exit 2; fi
    if ! git diff --quiet HEAD --; then
      echo "Hay cambios sin commitear en archivos que git sigue. El veredicto es sobre un commit: commitealos o descartalos y revisá de nuevo."
      exit 4
    fi
    if [ "$reviewed" != "$head" ]; then
      echo "La rama se movió: se revisó $(git rev-parse --short "$reviewed") y HEAD está en $(git rev-parse --short HEAD). El veredicto no vale para otro commit: revisá de nuevo."
      exit 8
    fi
    mkdir -p "$(dirname "$log")"
    echo "$head $verdict $branch $(date +%Y-%m-%d)" >> "$log"
    n=$(rejections "$branch")
    echo "registrada: $verdict $(git rev-parse --short HEAD) ($branch), rechazos seguidos: $n"
    if [ "$n" -ge 2 ]; then
      echo "$handover"
    fi
    ;;

  estado)
    last=""
    [ -f "$log" ] && last=$(awk -v h="$head" -v b="$branch" '$1 == h && $3 == b { v = $2 } END { print v }' "$log")
    n=$(rejections "$branch")
    short=$(git rev-parse --short HEAD)
    case $last in
      aprobada) echo "aprobada: $short ($branch) es el commit que se revisó."; exit 0 ;;
      rechazada)
        echo "rechazada: $short ($branch). Rechazos seguidos: $n."
        [ "$n" -lt 2 ] || { echo "$handover"; exit 9; }
        exit 7 ;;
    esac
    prev=""
    [ -f "$log" ] && prev=$(awk -v b="$branch" '$3 == b { v = $2 " " substr($1, 1, 7) } END { print v }' "$log")
    if [ -n "$prev" ]; then
      echo "sin revisión: $short ($branch) no tiene veredicto. La rama cambió después de la última revisión ($prev). Rechazos seguidos: $n."
    else
      echo "sin revisión: $short ($branch) no tiene veredicto."
    fi
    [ "$n" -lt 2 ] || { echo "$handover"; exit 9; }
    exit 6
    ;;

  *) usage ;;
esac
