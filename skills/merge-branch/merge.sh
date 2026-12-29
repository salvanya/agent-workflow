#!/usr/bin/env bash
# merge.sh: whether a branch can go into the base branch, and the two ways in: publishing it for a
# pull request, or integrating it from here.
# Run it from inside the repo, on the branch to integrate.
#
#   merge.sh estado [--base <rama>] [--directo]        what is missing before integrating
#   merge.sh publicar [--base <rama>] <commit>         publish the branch, for a pull request
#   merge.sh integrar [--base <rama>] [--directo] [--squash <mensaje>] <commit>
#                                                      publish and advance the base
#
# Contract:
# - estado fetches the base branch from the remote and prints: the branch, the base and where it
#   came from, the remote, the commit that would be integrated, uncommitted changes, the review
#   verdict, how many commits of the base the branch lacks, whether the branch touched
#   docs/estado.md, the row of docs/estado.md that names the branch, the "(inferido)" marks the
#   branch added under docs/, the commits and files that would land on the base, and "listo".
#   It changes nothing but the remote-tracking ref of the base.
# - A branch is ready when: tracked files have no uncommitted changes; the last verdict that
#   review-branch recorded for the branch is "aprobada" and still applies; and the branch
#   contains the tip of the base, local and remote. So the tree that was checked on the branch
#   is exactly the tree the base ends up with.
# - A verdict still applies when HEAD is the reviewed commit, or when the branch's own change
#   (the diff from the base, leaving out docs/estado.md) is the same, character by character, as
#   when it was reviewed. Bringing the base in without conflicts, updating docs/estado.md and
#   rewording a commit message keep it; anything else does not, a change of spaces included. The
#   verdicts are read from agent-workflow/revisiones inside the git folder shared by every
#   worktree, one line "<commit> <veredicto> <rama> <fecha>".
# - The base comes from --base, else MAIN= in .claude/hooks/guard-git.sh, else the only local
#   branch called main or master, else the main branch of origin. It never guesses. origin/main is
#   the base main at that remote, and a clone with no local main gets it when integrating. The
#   remote is the one named that way, else the one the base tracks, else origin, else none.
# - "camino" says which way in applies: "pull request" when the address of the remote is on
#   github.com, "directo" otherwise. --directo is for a team that wrote down that it merges
#   without pull requests. Each way refuses the other one's command with 15.
# - publicar checks all of the above again, refuses when HEAD is not <commit>, and pushes the
#   branch to the remote under its own name, without force. It moves no other ref and prints the
#   address where the pull request is opened. Opening it and merging it are not done here.
# - integrar checks all of the above again and refuses when HEAD is not <commit>, the commit the
#   person approved. Then, in this order: it pushes to the remote base (nothing local has changed
#   if the remote refuses), advances the local base with a fast-forward, and deletes the branch
#   with `git branch -d`. When -d refuses only because the branch's own remote copy is behind,
#   it drops that link and tries again: the commits are in the base. It never forces a push,
#   never uses `-D`, never deletes a remote branch or a worktree: it says what is left.
# - --squash makes one commit with the tree of the branch on top of the base, with a normal
#   `git commit` on a detached HEAD so the project's git hooks run, and integrates that commit.
# - Exit: 0 done (for estado: ready); 1 not a git repo; 2 nothing to integrate; 3 the base
#   branch could not be resolved; 4 tracked files have uncommitted changes; 5 wrong usage; 6 no
#   approved review for this change; 7 the review rejected this change; 8 HEAD is not the
#   approved commit; 9 the branch lacks commits of the base; 10 the remote could not be reached;
#   11 --squash with commits on the local base that the remote does not have; 12 the squash
#   commit failed; 13 the push was refused; 14 the local base could not be advanced; 15 this
#   branch goes in the other way.

usage() {
  echo "Uso: merge.sh estado [--base <rama>] [--directo] | publicar [--base <rama>] <commit> | integrar [--base <rama>] [--directo] [--squash <mensaje>] <commit aprobado>"
  exit 5
}

cmd=${1:-}
case $cmd in estado|publicar|integrar) shift ;; *) usage ;; esac
base=""; from=""; squash=""; target=""; direct=""
while [ $# -gt 0 ]; do
  case $1 in
    --base) [ $# -ge 2 ] || usage; base=$2; from="--base"; shift 2 ;;
    --squash) [ "$cmd" = integrar ] && [ $# -ge 2 ] && [ -n "$2" ] || usage; squash=$2; shift 2 ;;
    --directo) [ "$cmd" != publicar ] || usage; direct=1; shift ;;
    -*) usage ;;
    *) [ "$cmd" != estado ] && [ -z "$target" ] || usage; target=$1; shift ;;
  esac
done
[ "$cmd" != estado ] && [ -z "$target" ] && usage

git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "No es un repositorio git."; exit 1; }
cd "$(git rev-parse --show-toplevel)" || exit 1
top=$(git rev-parse --show-toplevel)
if [ "$cmd" != estado ]; then
  target=$(git rev-parse --verify -q "$target^{commit}") || usage
fi

# A credential prompt would hang the agent's shell: fail instead.
export GIT_TERMINAL_PROMPT=0

branch=$(git branch --show-current)
head=$(git rev-parse HEAD 2>/dev/null)
log="$(git rev-parse --git-common-dir)/agent-workflow/revisiones"

rep=""; code=0; reason=""
say() { rep="$rep$*
"; }
fail() { code=$1; reason=$2; }
indent() { sed 's/^/  /'; }

# fingerprint <commit>: an id of what the commit changes from the base, without docs/estado.md.
# It is the diff itself minus the lines that move when the base moves (blob ids, line numbers).
# Not `git patch-id`: it ignores whitespace, and a change of indentation is a change.
fingerprint() {
  local since
  since=$(git merge-base "$tref" "$1") || return 1
  git diff --binary --no-color --no-ext-diff --no-textconv "$since" "$1" -- . ':(exclude)docs/estado.md' |
    grep -v -e '^index ' -e '^@@ ' | git hash-object --stdin
}
# same_change <commit>: HEAD changes the same as the commit did.
same_change() {
  local then now
  git cat-file -e "$1^{commit}" 2>/dev/null || return 1
  then=$(fingerprint "$1") || return 1
  now=$(fingerprint HEAD) || return 1
  [ "$then" = "$now" ]
}

# github_repo <address>: "owner/name" when the address is on github.com; nothing otherwise.
github_repo() {
  printf '%s\n' "$1" | sed -nE '
    s#^[a-z+]+://([^/@]*@)?(ssh\.|www\.)?github\.com(:[0-9]+)?/+#=#
    s#^([^/@]*@)?github\.com(-[^/:]*)?:/*#=#
    /^=/ { s#^=##; s#/+$##; s#\.git$##; p; }'
}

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

# inspect: fills rep (the report), code and reason. Sets base, lref, remote, rref, tref, mref.
inspect() {
  resolve_base
  case $? in
    1) fail 3 "No se pudo resolver la rama base. Pasala con --base <rama>."; return ;;
    2) fail 3 "La rama base '$base' ($from) no existe en este clon. Pasala con --base <rama>."; return ;;
  esac
  # origin/main is the base called main, at that remote. lref: the base as this clone has it.
  local named=""
  if ! git show-ref --verify -q "refs/heads/$base" && git show-ref --verify -q "refs/remotes/$base"; then
    named=${base%%/*}; base=${base#*/}
  fi
  lref="refs/heads/$base"
  git show-ref --verify -q "$lref" || lref="refs/remotes/${named:-origin}/$base"
  if ! git show-ref --verify -q "$lref"; then
    fail 3 "La base '$base' ($from) no es una rama de este clon. Pasala con --base <rama>."; return
  fi
  if [ -z "$branch" ]; then fail 2 "HEAD no está en una rama: no hay rama que integrar."; return; fi
  if [ "$branch" = "$base" ]; then fail 2 "Estás en la rama base ($base): no hay rama que integrar."; return; fi
  if [ "$(git rev-list --count "$lref..HEAD")" -eq 0 ]; then
    fail 2 "'$branch' no tiene commits que no estén en la rama base ($base): no hay nada que integrar."; return
  fi
  say "rama: $branch"
  say "base: $base ($from)"

  remote=${named:-$(git config "branch.$base.remote")}
  [ "$remote" = "." ] && remote=""
  if [ -z "$remote" ] && git remote | grep -qx origin; then remote=origin; fi
  rref=""
  if [ -z "$remote" ]; then
    say "remoto: no hay remoto: el merge queda solo en este clon"
  else
    local err
    if err=$(git fetch -q "$remote" "+refs/heads/$base:refs/remotes/$remote/$base" 2>&1); then
      rref="$remote/$base"
      say "remoto: $rref"
    else
      git ls-remote --exit-code --heads "$remote" "$base" >/dev/null 2>&1
      if [ $? -eq 2 ]; then
        say "remoto: $remote todavía no tiene $base: integrar la crea"
      else
        say "remoto: no se pudo consultar $remote: $(printf '%s\n' "$err" | head -1)"
        fail 10 "no se pudo consultar $remote, así que no se sabe si $base avanzó"
        say "listo: no: $reason"
        return
      fi
    fi
  fi
  # The address as written in the config: get-url would apply insteadOf.
  way=directo; repo=""
  [ -n "$remote" ] && repo=$(github_repo "$(git config --get "remote.$remote.url")")
  if [ -n "$direct" ]; then say "camino: directo (--directo)"
  elif [ -n "$repo" ]; then way=pr; say "camino: pull request en $repo"
  else say "camino: directo"; fi
  # tref: where the branch's change is measured from, and what a squash commit goes on top of.
  if [ -n "$rref" ]; then tref="refs/remotes/$rref"; else tref=$lref; fi
  local since
  if ! since=$(git merge-base "$tref" HEAD); then
    fail 3 "'$branch' y '$base' no tienen un commit en común."; return
  fi

  say "hasta: $head"
  local loose dirty=0
  loose=$(git status --short)
  say "sin commitear: $(printf '%s\n' "$loose" | grep -c .)"
  [ -n "$loose" ] && say "$(printf '%s\n' "$loose" | indent)"
  git diff --quiet HEAD -- || dirty=1

  local last="" review="" rc rv short n
  [ -f "$log" ] && last=$(awk -v b="$branch" '$3 == b { v = $1 " " $2 } END { print v }' "$log")
  if [ -z "$last" ]; then
    say "revisión: sin revisión"
  else
    rc=${last%% *}; rv=${last##* }
    short=$(printf '%s' "$rc" | cut -c1-7)
    if [ "$rc" = "$head" ]; then
      review=$rv; say "revisión: $rv ($short)"
      say "cambió desde la revisión: nada"
    elif same_change "$rc"; then
      review=$rv; say "revisión: $rv en $short; el cambio de la rama es el mismo: después solo entró la base o cambió docs/estado.md"
      # Tells whether checks run on the reviewed commit still speak for this one.
      n=$(git diff --name-only "$rc" HEAD -- . ':(exclude)docs/estado.md' | grep -c .)
      if [ "$n" -eq 0 ]; then say "cambió desde la revisión: solo docs/estado.md"
      else say "cambió desde la revisión: entró la base (archivos: $n)"; fi
    else
      say "revisión: la rama cambió después de la revisión ($rv en $short)"
    fi
  fi

  local missing=0 t
  mref=""
  for t in ${rref:+"$rref"} "${lref#refs/*/}"; do
    n=$(git rev-list --count "HEAD..$t")
    if [ "$n" -gt 0 ] && [ -z "$mref" ]; then missing=$n; mref=$t; fi
  done
  if [ "$missing" -eq 0 ]; then say "falta de la base: 0"
  else say "falta de la base: $missing commits de $mref"; fi

  if [ ! -f docs/estado.md ]; then
    say "estado.md: no existe"
    say "paso: no hay docs/estado.md"
  else
    if git diff --quiet "$since" HEAD -- docs/estado.md; then say "estado.md: sin cambios en esta rama"
    else say "estado.md: cambió en esta rama"; fi
    local row
    row=$(tr -d '\r' < docs/estado.md | awk -v b="$branch" '
      /^## / { on = ($0 == "## Pasos") }
      on && /^\|/ {
        n = split($0, cell, "|")
        for (i = 2; i < n; i++) {
          c = cell[i]; gsub(/^[ `]+|[ `]+$/, "", c)
          if (c == b) { print; exit }
        }
      }')
    if [ -n "$row" ]; then say "paso: $row"
    else say "paso: ninguna fila de docs/estado.md nombra esta rama"; fi
  fi

  local marks
  marks=$(git diff -U0 "$since" HEAD -- docs | tr -d '\r' | awk '
    /^\+\+\+ / { f = substr($0, 7); next }
    /^\+/ && /\(inferido\)/ { print "  " f ": " substr($0, 2) }')
  say "inferido: $(printf '%s\n' "$marks" | grep -c .)"
  [ -n "$marks" ] && say "$marks"

  say "commits: $(git rev-list --count "$tref..HEAD")"
  say "$(git log --format='%h %s' "$tref..HEAD" | indent)"
  local files
  files=$(git diff --name-status "$since" HEAD)
  say "archivos: $(printf '%s\n' "$files" | grep -c .)"
  [ -n "$files" ] && say "$(printf '%s\n' "$files" | indent)"

  if [ "$dirty" -eq 1 ]; then
    fail 4 "hay cambios sin commitear en archivos que git sigue"
  elif [ "$review" = rechazada ]; then
    fail 7 "la revisión rechazó este cambio"
  elif [ "$missing" -gt 0 ]; then
    fail 9 "a la rama le faltan $missing commits de $mref: se traen con git merge $mref"
  elif [ "$review" != aprobada ]; then
    fail 6 "este cambio no tiene una revisión aprobada"
  fi
  if [ "$code" -eq 0 ]; then say "listo: sí"; else say "listo: no: $reason"; fi
}

inspect

if [ "$cmd" = estado ]; then
  if [ -n "$rep" ]; then printf '%s' "$rep"; else echo "$reason"; fi
  exit "$code"
fi

if [ "$cmd" = publicar ]; then no="No se publica"; else no="No se integra"; fi
if [ "$code" -ne 0 ]; then
  echo "$no: $reason"
  exit "$code"
fi
if [ "$cmd" = publicar ] && [ "$way" != pr ]; then
  echo "No se publica: el remoto no está en GitHub, así que no hay pull request. El camino es: merge.sh integrar $target"
  exit 15
fi
if [ "$cmd" = integrar ] && [ "$way" = pr ]; then
  echo "No se integra: $base entra por pull request en $repo. El camino es: merge.sh publicar $target"
  exit 15
fi
if [ "$target" != "$head" ]; then
  echo "La rama se movió: se comprobó $(git rev-parse --short "$target") y HEAD está en $(git rev-parse --short HEAD). $no otro commit que ese."
  exit 8
fi

# --- publicar ---
if [ "$cmd" = publicar ]; then
  if ! out=$(git push -q -u "$remote" "refs/heads/$branch:refs/heads/$branch" 2>&1); then
    echo "El push a $remote/$branch falló y no se cambió nada:"
    echo "$out"
    exit 13
  fi
  echo "publicada: $remote/$branch ($(git rev-parse --short HEAD))"
  echo "abrir el pull request: https://github.com/$repo/compare/$base...$branch?expand=1"
  exit 0
fi

# --- integrar ---

new=$head
if [ -n "$squash" ]; then
  if [ -n "$rref" ] && ! git merge-base --is-ancestor "$lref" "$tref"; then
    echo "No se integra: $base tiene commits locales que $rref no tiene. Con --squash quedarían adentro del commit único: publicalos o sacalos primero."
    exit 11
  fi
  back() { git reset -q --hard; git checkout -q "$branch"; }
  if ! out=$(git checkout -q --detach "$tref" 2>&1); then
    echo "No se pudo preparar el commit del squash: $out"
    exit 12
  fi
  if ! out=$( { git merge -q --squash "$branch" && git commit -q -m "$squash"; } 2>&1); then
    back
    echo "El commit del squash falló y no se cambió nada:"
    echo "$out"
    exit 12
  fi
  new=$(git rev-parse HEAD)
  if [ "$(git rev-parse "$new^{tree}")" != "$(git rev-parse "$head^{tree}")" ]; then
    back
    echo "El commit del squash no tiene el mismo contenido que la rama y no se cambió nada."
    exit 12
  fi
fi

if [ -n "$remote" ]; then
  if ! out=$(git push -q "$remote" "$new:refs/heads/$base" 2>&1); then
    [ -n "$squash" ] && git checkout -q "$branch"
    echo "El push a $remote/$base falló y no se cambió nada en este clon:"
    echo "$out"
    exit 13
  fi
fi

# The base may be checked out in another worktree: it is advanced there.
where=$(git worktree list --porcelain | awk -v b="refs/heads/$base" '
  /^worktree / { w = substr($0, 10) }
  $1 == "branch" && $2 == b { print w }')
if [ -z "$where" ] || [ "$where" = "$top" ]; then
  here=1
  # A clone that only had the base of the remote gets its local one here.
  git show-ref --verify -q "refs/heads/$base" || git branch -q --track "$base" "$remote/$base" 2>/dev/null
  out=$( { git checkout -q "$base" && git merge -q --ff-only "$new"; } 2>&1)
  rc=$?
else
  here=0
  out=$(git -C "$where" merge -q --ff-only "$new" 2>&1)
  rc=$?
fi
if [ "$rc" -ne 0 ]; then
  [ "$(git branch --show-current)" = "$branch" ] || git checkout -q "$branch"
  if [ -n "$remote" ]; then echo "Se publicó en $remote/$base, pero no se pudo avanzar $base en este clon:"
  else echo "No se pudo avanzar $base:"; fi
  echo "$out"
  exit 14
fi

echo "integrada: $branch en $base ($(git rev-parse --short "$new"))"
if [ -n "$remote" ]; then echo "publicada: $remote/$base"; else echo "publicada: no, no hay remoto"; fi
if [ "$here" -eq 0 ]; then
  [ "$(git branch --show-current)" = "$branch" ] || git checkout -q "$branch"
  echo "rama local: sigue: la usa el worktree $top. $base avanzó en $where."
elif out=$(git branch -d "$branch" 2>&1) ||
     { [ -z "$squash" ] && git branch --unset-upstream "$branch" 2>/dev/null && out=$(git branch -d "$branch" 2>&1); }; then
  echo "rama local: borrada"
elif [ -n "$squash" ]; then
  echo "rama local: sigue: con squash, git no la da por mergeada y git branch -d se niega."
else
  echo "rama local: sigue: $(printf '%s\n' "$out" | head -1)"
fi
if [ -n "$remote" ] && git show-ref --verify -q "refs/remotes/$remote/$branch"; then
  echo "rama remota: $remote/$branch sigue; se borra con: git push $remote --delete $branch"
else
  echo "rama remota: no hay"
fi
