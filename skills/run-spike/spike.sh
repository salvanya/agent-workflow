#!/usr/bin/env bash
# spike.sh: opens, closes and lists spikes. A spike lives in its own folder (a git worktree in
# .worktrees/exp-<name> of the main clone) on its own branch (exp/<name>), so the work branch
# and whatever is uncommitted in it are never touched.
# Run it from inside the project.
#
#   spike.sh empezar <name>            creates the branch from the current commit and the folder
#   spike.sh guardar <name> <message>  commits everything that is in the folder to its branch
#   spike.sh cerrar <name>             checks that everything is committed and removes the folder
#   spike.sh lista                     the exp/ branches, whether each is open and has a result
#
# Contract:
# - <name>: lowercase letters, digits and hyphens, starting with a letter or digit, 40 at most.
# - empezar prints: carpeta, rama, desde (branch and commit it starts from), fecha, ignorado,
#   "no viaja" (what is uncommitted here and therefore is not in the spike) and otras (the exp/
#   branches that already exist). If no ignore rule covers .worktrees/, it adds `/.worktrees/` to
#   info/exclude inside the git folder. It never switches the branch of the folder it runs in.
# - guardar runs `git add -A` and `git commit` inside the spike folder, with the project's git
#   hooks. The commit is made here because a hook that looks at the branch of the project folder
#   (guard-git.sh, when the project is on main) cannot tell that this commit goes to exp/.
#   It refuses if the folder is no longer on the spike's branch. It prints commit and archivos.
# - cerrar prints: rama, commit, puntero (what to write down next to the result), "criterio antes
#   del código" (whether the first commit of the spike holds only SPIKE.md), publicada, carpeta
#   and fecha. It keeps the branch. It refuses while the folder has uncommitted files or the
#   branch has no SPIKE.md, and when it is run from inside the folder it would remove.
# - Exit: 0 done; 1 not a git repo, or one without commits; 2 the spike already exists (empezar)
#   or does not exist (cerrar); 3 the branch has no SPIKE.md; 4 uncommitted files in the spike
#   folder; 5 wrong usage; 6 run from inside the spike folder; 7 the folder could not be created
#   or removed; 8 the folder is on another branch; 9 the commit failed (its output is shown).

usage() {
  echo "Uso: spike.sh empezar <nombre> | guardar <nombre> \"<mensaje>\" | cerrar <nombre> | lista"
  echo "  <nombre>: minúsculas, números y guiones, hasta 40 caracteres (por ejemplo: indice-por-dia)"
  exit 5
}

cmd=${1:-}
case "$cmd" in
  empezar|cerrar|guardar)
    if [ "$cmd" = guardar ]; then [ $# -eq 3 ] && [ -n "$3" ] || usage
    else [ $# -eq 2 ] || usage; fi
    name=$2
    LC_ALL=C  # so that a-z means only those 26 letters, whatever the locale
    case "$name" in ''|-*|*[!a-z0-9-]*) usage ;; esac
    [ "${#name}" -le 40 ] || usage
    ;;
  lista) [ $# -eq 1 ] || usage ;;
  *) usage ;;
esac

if ! here=$(git rev-parse --show-toplevel 2>/dev/null); then
  echo "Esto no es un repo git: un spike necesita una rama propia."
  exit 1
fi
if ! git rev-parse -q --verify HEAD >/dev/null 2>&1; then
  echo "El repo todavía no tiene ningún commit: el spike sale de un commit."
  exit 1
fi
# The first entry of the list is the main clone: every spike folder goes there.
root=$(git worktree list --porcelain | sed -n '1s/^worktree //p')
[ -n "$root" ] || root=$here
today=$(date '+%Y-%m-%d')

if [ "$cmd" = lista ]; then
  refs=$(git for-each-ref --format='%(refname:short) %(committerdate:short)' 'refs/heads/exp/*')
  if [ -z "$refs" ]; then echo "no hay"; exit 0; fi
  recorded=""
  [ -f "$here/docs/estado.md" ] && recorded=$(grep -oE 'exp/[A-Za-z0-9._/-]+' "$here/docs/estado.md")
  printf '%s\n' "$refs" | while read -r ref day; do
    if [ -d "$root/.worktrees/exp-${ref#exp/}" ]; then state="abierto en $root/.worktrees/exp-${ref#exp/}"
    else state="cerrado"; fi
    if printf '%s\n' "$recorded" | grep -qxF "$ref"; then result="registrado"; else result="sin registrar"; fi
    echo "$ref  $day  $state  resultado: $result"
  done
  exit 0
fi

branch="exp/$name"
dir="$root/.worktrees/exp-$name"

if [ "$cmd" = empezar ]; then
  if git show-ref --verify -q "refs/heads/$branch"; then
    echo "Ya existe la rama $branch. Elegí otro nombre, o seguí ese spike en su carpeta."
    exit 2
  fi
  if [ -e "$dir" ]; then
    echo "Ya existe la carpeta $dir. Elegí otro nombre."
    exit 2
  fi
  others=$(git for-each-ref --format='%(refname:short)' 'refs/heads/exp/*' | tr '\n' ' ' | sed 's/ $//')
  from=$(git symbolic-ref --short -q HEAD)
  [ -n "$from" ] || from="HEAD suelto"
  sha=$(git rev-parse HEAD)

  if git -C "$root" check-ignore -q ".worktrees/exp-$name"; then
    ignored="sí"
  else
    exclude=$(git -C "$root" rev-parse --git-path info/exclude)
    case "$exclude" in /*|[A-Za-z]:*) ;; *) exclude="$root/$exclude" ;; esac
    mkdir -p "$(dirname "$exclude")"
    # A file that does not end in a newline would glue the new rule to its last line.
    [ -s "$exclude" ] && [ -n "$(tail -c 1 "$exclude")" ] && echo >> "$exclude"
    echo "/.worktrees/" >> "$exclude"
    ignored="sí (agregado a .git/info/exclude)"
  fi
  loose=$(git status --porcelain)

  if ! git worktree add -q -b "$branch" "$dir" "$sha" >/dev/null 2>&1; then
    echo "No se pudo crear la carpeta $dir con la rama $branch."
    exit 7
  fi
  git config "branch.$branch.spikedesde" "$sha"

  echo "carpeta: $dir"
  echo "rama: $branch"
  echo "desde: $from $(git rev-parse --short "$sha")"
  echo "fecha: $today"
  echo "ignorado: $ignored"
  if [ -z "$loose" ]; then
    echo "no viaja: no hay"
  else
    n=$(printf '%s\n' "$loose" | grep -c .)
    if [ "$n" -eq 1 ]; then echo "no viaja: 1 archivo sin commitear"
    else echo "no viaja: $n archivos sin commitear"; fi
    printf '%s\n' "$loose" | head -20 | sed 's/^/  /'
    [ "$n" -gt 20 ] && echo "  ... y $((n - 20)) más"
  fi
  echo "otras: ${others:-no hay}"
  exit 0
fi

if [ "$cmd" = guardar ]; then
  if ! git show-ref --verify -q "refs/heads/$branch"; then
    echo "No existe la rama $branch. Se abre con: spike.sh empezar $name"
    exit 2
  fi
  if [ ! -d "$dir" ]; then
    echo "El spike $branch está cerrado: ya no tiene carpeta. Su rama sigue ahí."
    exit 2
  fi
  now=$(git -C "$dir" symbolic-ref --short -q HEAD)
  if [ "$now" != "$branch" ]; then
    echo "La carpeta $dir está en '${now:-HEAD suelto}' y no en $branch: no se commitea ahí."
    exit 8
  fi
  git -C "$dir" add -A
  if git -C "$dir" diff --cached --quiet; then
    echo "commit: nada para guardar"
    exit 0
  fi
  n=$(git -C "$dir" diff --cached --name-only | grep -c .)
  if ! result=$(git -C "$dir" commit -q -m "$3" 2>&1); then
    git -C "$dir" reset -q
    echo "El commit en $branch falló:"
    printf '%s\n' "$result"
    exit 9
  fi
  echo "commit: $(git -C "$dir" log -1 --format='%h %s')"
  echo "archivos: $n"
  exit 0
fi

# cerrar
if ! git show-ref --verify -q "refs/heads/$branch"; then
  echo "No existe la rama $branch. 'spike.sh lista' muestra las que hay."
  exit 2
fi
if [ "$here" = "$dir" ]; then
  echo "Esto se corre desde afuera de la carpeta del spike, porque la borra. Primero: cd \"$root\""
  exit 6
fi
if [ -d "$dir" ]; then
  loose=$(git -C "$dir" status --porcelain)
  if [ -n "$loose" ]; then
    echo "El spike tiene archivos sin commitear en $dir. Se commitean en $branch antes de cerrar:"
    printf '%s\n' "$loose" | sed 's/^/  /'
    exit 4
  fi
fi
if ! git cat-file -e "$branch:SPIKE.md" 2>/dev/null; then
  echo "La rama $branch no tiene SPIKE.md en su raíz: sin la pregunta y el resultado escritos, el spike no se cierra."
  exit 3
fi

if [ -d "$dir" ]; then
  # Without --force: git refuses if a tracked or untracked file is left, and drops ignored
  # files such as installed dependencies.
  if git worktree remove "$dir" >/dev/null 2>&1; then
    folder="borrada"
  else
    echo "No se pudo borrar $dir: puede haber un programa o una terminal usando esa carpeta."
    exit 7
  fi
else
  git worktree prune >/dev/null 2>&1
  folder="no había"
fi

short=$(git rev-parse --short "$branch")
from=$(git config --get "branch.$branch.spikedesde")
if [ -z "$from" ] || ! git cat-file -e "$from^{commit}" 2>/dev/null; then
  first="no se sabe"
else
  c=$(git rev-list --reverse "$from..$branch" | head -1)
  if [ -n "$c" ] && [ "$(git diff-tree --no-commit-id --name-only -r "$c")" = "SPIKE.md" ]; then first="sí"
  else first="no"; fi
fi
published="no"
for r in $(git remote); do
  if remote=$(git rev-parse -q --verify "refs/remotes/$r/$branch" 2>/dev/null); then
    if [ "$remote" = "$(git rev-parse "$branch")" ]; then published="sí ($r/$branch)"
    else published="desactualizada ($r/$branch)"; fi
    break
  fi
done

echo "rama: $branch"
echo "commit: $short"
echo "puntero: $branch @ $short"
echo "criterio antes del código: $first"
echo "publicada: $published"
echo "carpeta: $folder"
echo "fecha: $today"
exit 0
