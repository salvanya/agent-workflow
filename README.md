# agent-workflow

> 🇪🇸 **¿Preferís leerlo en español?** La versión en español está más abajo: [ir a la versión en español](#versión-en-español).

A Claude Code plugin with our way of building software with AI agents: how to set up a repository, how to work in it, how to review the work, how to merge it, how to hand unfinished work over to the next session, how to answer a design question with a throwaway experiment, how to weigh a decision that is hard to reverse, how to write the specification before building, how to write down a process the team repeats, how to build with the test first, how to keep the logic apart from the database, the network and the framework with ports and adapters, how to agree on the data two programs exchange before building either side, how to put the business's facts, words and rules in order before writing the specification, and how to look back at a finished piece of work and change what made it cost more than it should.

## Installation

```text
/plugin marketplace add salvanya/agent-workflow
/plugin install agent-workflow@agent-workflow
```

To try it from a local copy without installing it:

```bash
claude --plugin-dir "<path to this folder>"
```

## Skills

| Skill | What it does | When to use it | It is working if |
|---|---|---|---|
| `/agent-workflow:setup-repo` | Installs the methodology in a repository: it looks first, asks everything in one round, then copies what is missing and merges what is already there. In a repository that already has it, it updates it: it shows what comes in, what your team changed and stays, and what clashes, and waits for your yes | Once per repository, new or existing, and again after updating the plugin | Nothing is written before you answer its questions, no file you already had loses a line, and its verification ends with `0 FAIL` |
| `agent-workflow:review-branch` | Reviews the commits of the current branch before merging. One subagent checks the code (bugs, security, the rules in `CLAUDE.md`), another checks it against the step's acceptance criteria and its scope, and a third tries to refute each finding. Records the verdict, approved or rejected, for that exact commit | When the work on a branch is done, before merging it. Not for a GitHub pull request by number, a single file or a security audit of the whole repository | Each finding comes with its file, line and evidence; a branch with failing checks is not reviewed; after a new commit the previous verdict no longer counts |
| `agent-workflow:merge-branch` | Takes a reviewed branch into the main branch without a pull request. It brings the main branch into it if it moved, updates `docs/estado.md`, runs the checks on that result and asks you one yes-or-no question. With your yes it pushes, moves the main branch to that same commit and deletes the local branch | When a branch is finished and reviewed. Not to open or merge a GitHub pull request, or to merge one work branch into another | Nothing is pushed and the main branch does not move before your yes; a branch without an approved review, or changed after it, is not merged; what lands on the main branch is the commit you were shown |
| `agent-workflow:write-handoff` | Writes `HANDOFF.md` at the root of the project so a new session can pick up unfinished work: the goal, what works and what is broken (checked at that moment, not remembered), what was tried and why it failed, the next steps and what you asked not to do. Decisions, shortcuts and discarded approaches go to `docs/` first; the handoff only names them. Git ignores the file | When you stop in the middle of something and will continue later or in a fresh session, or when a long session keeps retrying the same failed fix. Not for the final report of finished work | `git status` does not list the file; a new session that reads only that file does not retry what already failed, and tells you what it understood before changing anything |
| `agent-workflow:run-spike` | Answers a design question with a spike: throwaway code in its own folder and its own `exp/` branch, so your work branch and what is uncommitted in it are not touched. The question and what result would answer it are committed before the code. The measured result is written down in `docs/estado.md`, with a pointer to the branch | When a question cannot be settled by talking or reading (is this fast enough, does this approach work, which of two options is better). Not for building the feature or fixing a bug | Your work branch shows no change except the new rows in `docs/`; the `exp/` branch has `SPIKE.md` with the question, the criterion, the command and its output; the answer you get comes with a measured number |
| `agent-workflow:weigh-decision` | Before a decision that is hard to reverse, it lists what the project already decided, discarded and measured, and quotes with file and line what contradicts or repeats each option. Then three subagents that do not see the conversation give their view from one angle each (skeptic, pragmatist, critic). The summary shows the strongest disagreement instead of averaging it, and you decide. Your answer is recorded as a `DEC-xx` row | When you are choosing a database, a framework, an architecture (event sourcing, CQRS, splitting into services) or a data model, replacing an earlier decision, or you want the case against a plan. Not for a choice that is cheap to undo, a factual question or a code review | The summary quotes the rows of `docs/` that go against the proposal, each voice names one option and what would change its mind, the strongest objection is there even if the recommendation goes the other way, and nothing is recorded or built before you answer |
| `agent-workflow:write-spec` | Turns a request into steps of `docs/especificacion.md` that can be built and checked. It reads what the project already says, asks in rounds only what is yours to decide (each question with its recommended answer first), splits the request into vertical slices that can each be shown working, and writes each acceptance criterion (`CA-xx`) with what you would see if it were not met. What nobody answered is written down as an open question instead of guessed | Before building a new project, a feature or a change of behaviour that the specification does not describe yet, or when a step has no acceptance criteria. Not for a bug against behaviour that is already specified, a refactor, or deciding how to build it | Nothing is written before you answer; each new step says what can be shown when it is done; each criterion says what would show it false; what you answered "I don't know" to is listed under "Preguntas abiertas"; its check ends with "0 problemas" |
| `agent-workflow:write-runbook` | Writes down a process the team repeats (a release, a deploy, onboarding a client) in `docs/runbooks/<name>.md`, so that a person or an agent who was not there can do it from the document alone. It starts from the last time the process was really done (commits, tags, the commands of this conversation), asks you what leaves no trace, marks each step as fixed or as a decision with its default, puts a human check before anything that publishes, deletes or cannot be undone, and has a subagent that reads only the document report where it would have to guess | When the same multi-step job was done by hand for the second time and nothing describes it, or when you ask for a runbook, a checklist or "write down how we do X". Not for doing the process, a one-off task, automating it with a script, or explaining how the code works | Nothing is written before you answer; each step says how to see that it worked and what to do if it did not; the slips of past runs are listed under "Dónde se traba"; what nobody knew is listed under "Preguntas abiertas"; the runbook stays `borrador` until someone does the whole process from the document alone; its check ends with "0 problemas" |
| `agent-workflow:test-first` | Builds a behaviour, or fixes a bug, one test at a time. Each test is written and seen failing for the reason that was predicted before running it; then comes the smallest change that makes it pass, and then the whole suite. At the end one line is broken on purpose to check that the tests really look (a "canary"). A script runs each step and keeps the evidence: it stops a red that did not fail, a green whose test was changed, and code written before its test, and it records apart a test that passed without any change, which then needs its own canary. For a bug it adds the invariant in one sentence, the other places with the same problem, the legitimate callers that must keep working, and five gates before calling it fixed | When code is about to be written or changed and its behaviour can be tested: a step or a criterion of the specification, a feature, a bug. Not for configuration or wiring with no behaviour of its own, throwaway code, a rename or documentation | The report brings a table with one row per cycle (criterion, command, the failure seen in red, what changed in green); each test names its `CA-xx`; no test changed between its red and its green; a line broken on purpose made a test fail |
| `agent-workflow:design-ports` | Decides whether a piece of work needs ports and adapters (hexagonal architecture) and, if it does, shows the design and waits for your yes before touching code. It sorts each thing the work uses from outside the process by what the tests can run it with: a remote or third-party service gets an in-memory adapter; what has a local substitute (a file in a temporary folder) is tested with the real adapter. With your yes it writes the rule in `docs/arquitectura.md` (the layers and what each one may not import, and each port with what it runs with in production and in the tests), records the decision and installs a script that checks the imports against that rule. Then it builds one slice with `test-first`: the use case first, without HTTP or network, and the same tests run against the in-memory adapter and the real one. It ends by breaking the rule on purpose to see the check fail | When the logic of a feature depends on a remote service, a database, a queue or files, when business rules are mixed with HTTP or storage code, when the tests need the real database or network to run, or when you ask for hexagonal architecture or ports and adapters. Not for simple CRUD, a script, a prototype or a spike | Claude says whether it applies and why before proposing anything; no file changes before your yes; every port in `docs/arquitectura.md` says what it runs with in production and in the tests; `capas.sh comprobar` ends with "sin problemas", and the report shows it failing on an import planted on purpose |
| `agent-workflow:contract-first` | Decides whether a piece of work needs a contract between a provider and its consumers (a frontend and a backend, two services) and, if it does, shows the contract or its change and waits for your yes before touching code. The contract is one file per boundary, in a format a machine can check (OpenAPI, JSON Schema, Protocol Buffers), written from what each consumer needs. With your yes it commits the contract alone, before the code, records the boundary in `docs/contratos.md` and installs a script that checks it. Then it builds each side with `test-first`: one test validates the provider's real response against the contract file, and another validates the consumer's test data against the same file. When the boundary already works without a contract, the first contract describes what the provider sends today. A change that would break a consumer is split in two: the new goes in next to the old now, and the old is removed later. It ends by breaking each side on purpose to see its test fail | When a change adds or alters what crosses between two programs that are deployed or written separately: a field, a type, whether something is required or can be null, an enum value, an error. Also when mocks no longer match what the provider really sends. Not for calls inside one deployable, a third-party API you cannot change, or a spike | Claude says whether it applies and why before proposing anything; no file changes before your yes; the contract is committed alone, before the code of either side; each side has a test that validates against the same file; `contrato.sh comprobar` ends with "sin problemas", and the report says of every line of the contract that was removed or changed whether it is compatible |
| `agent-workflow:model-domain` | Before the specification, puts in order what the business said and leaves it in `docs/modelo.md`: the facts that happen, the words that mean different things depending on who says them, the parts of the business where each word has one meaning (contexts), and the rules that always hold, each with the data it spans and who confirmed it. It first checks, with quotes from the request, whether there is anything to model, and says so in two lines when there is not. It shows a draft with the origin of every row, asks what only someone in the business can answer (what a word means to each person, whether a rule is true or just how it got programmed, what happens when something is rejected, expires or nobody acts), and writes after the answers. What nobody answered stays as an open question, and a rule nobody confirmed stays marked `(inferido)`. A script checks the form of the document. It writes no acceptance criteria and no code, and it names no aggregates, events or services | When a request brings rules that must hold across more than one piece of data ("never", "always", "only once"), words that two people in the business use differently, or a new area of the business told in the words of the people who do the work. Also when you ask to model the domain or for Domain-Driven Design, bounded contexts, a ubiquitous language or an event storming. Not for create, update and delete work with no rules of its own, a purely technical problem, a single rule that fits in one acceptance criterion, or choosing CQRS, event sourcing or a split into services | Claude says which rule and which word justify modelling before anything else; nothing is written before you answer; every row says where it comes from; a rule carries a name only if that person said or accepted it as written; a word with two meanings has one row per context; `modelo.sh comprobar` ends with "0 problemas", and the report lists what is still unconfirmed and who to ask |
| `agent-workflow:run-retro` | Looks at a piece of work that is finished, in the conversation and in what the repo recorded (commits that fixed or reverted earlier ones, rejected reviews, shortcuts), and proposes changes to what surrounds the agent so that what cost time does not cost it again: a check that fails on its own, a line in `CLAUDE.md`, a document. Each proposal carries the evidence behind it (the person's words, a commit, a `file:line`), where it goes and the exact text. What a command can check goes to a check and not to a line; a rule that was already written and was not followed does not get a second line. It also reviews the dated lines of `CLAUDE.md` that are more than 90 days old and the written commands that no longer exist. It writes only what you approve, in its own commit; a proposal you reject with a reason is written down so it is not proposed again. Bugs and pending work it notices are listed apart and not touched | When a piece of work is done, or went wrong, and you want to know what to change so it does not happen again; when you have corrected the same thing more than once; or when you want to review the correction lines of `CLAUDE.md`. Not to review the code of a branch, hand over unfinished work or fix the bug itself | Nothing is written before your answer; each proposal quotes its evidence and shows the exact text; product bugs are in their own list; a new check was seen failing on a planted case before it was committed; the report says how many words `CLAUDE.md` had before and after |

`setup-repo` runs only when you type it: Claude does not start it on its own. Claude starts `review-branch` when a branch is ready to merge and `merge-branch` once it is approved, and you can also ask for them ("review this branch", "merge this branch"). `merge-branch` never publishes without your yes. Claude starts `write-handoff` when you say you are stopping or want a fresh session, or when you ask for a handoff. Claude starts `run-spike` when a design question needs an experiment to be answered, or when you ask it to try something and see. Claude starts `weigh-decision` before a decision that is hard to reverse and has real alternatives, or when you ask for a second opinion; it launches three subagents, so it costs more than a normal answer. Claude starts `write-spec` when you ask for something the specification does not describe yet, or when you ask it to write or complete the spec or its acceptance criteria; it ends with the specification committed and does not start building. Claude starts `write-runbook` when a process the team repeats has to be written down, or when you ask for a runbook or a checklist; it launches up to three subagents to test the document, and it ends with the runbook committed, without running the process. Claude starts `test-first` when it is about to write or change code whose behaviour can be tested, or when you ask for TDD; it ends with the evidence table and does not review or merge the branch. Claude starts `design-ports` when the logic of a feature depends on something outside the process, or when you ask for hexagonal architecture or ports and adapters; it says whether it applies, and if it does it stops with the proposal and builds only after your yes. Claude starts `contract-first` when a change touches the data that two separately deployed programs exchange, or when you ask for a contract or an API schema; it works the same way: it says whether it applies, shows the contract and builds only after your yes. Claude starts `model-domain` when a request brings business rules that span more than one piece of data or words that people in the business use differently, or when you ask to model the domain or for DDD; it asks before it writes, and it ends with the model, not with the specification. Claude starts `run-retro` when you ask for a retrospective of a piece of work, or what to change so that something does not happen again; it stops with its proposals and writes only the ones you approve.

## What `setup-repo` installs

The template lives in [skills/setup-repo/template/](skills/setup-repo/template/). Its content is written in Spanish.

- **`CLAUDE.md`** (stored as `CLAUDE.md.template`): the project rules. It covers the source of truth, project status, decisions, session start, how to write in `docs/`, how to work (announcing the size of the task, checking the real code before acting, questions, when to stop, root causes, checking what subagents report, turning repeated corrections into rules), git, working alongside `superpowers` and verification with evidence (PASS, FAIL or NOT RUN; anything opened during the work ends confirmed, ruled out with a reason, or pending). Its list of commands includes `check-docs.sh`.
- **`docs/`**: the documentation map (`README.md`); a specification skeleton (`especificacion.md`) with a domain glossary, steps cut as vertical slices with acceptance criteria `CA-xx`, assumptions and open questions; the project status (`estado.md`, with what was discarded and shortcuts `A-xx`); and the technical decisions (`decisiones.md`, `DEC-xx`), only for those that are hard to reverse, surprising without context and the result of a real trade-off.
- **`.claude/hooks/session-start.sh`**: when a session starts, resumes or is cleared, it runs `git fetch origin` and puts into the context the branch, how far behind `origin/main` it is, uncommitted changes, worktrees, signs of another session and an index of the work: the steps in progress from `estado.md` and the last five decisions still in force. If a `HANDOFF.md` is waiting at the root, it says so. After compaction it prints only that index, with no fetch. It never pulls, and it keeps its output under Claude Code's 10,000-character limit for hooks.
- **`.claude/hooks/guard-git.sh`**: blocks `git commit` on `main`, except to finish a merge with conflicts. On any branch, it blocks skipping the project's git hooks: `--no-verify` (and `-n` on commit) and setting `core.hooksPath`. It runs only for git commands and fails closed: if the script is missing or hangs, git commands are blocked instead of let through (needs Claude Code 2.1.295 or later).
- **`.claude/hooks/test-reminder.sh`**: when Claude is about to edit a code file on a branch where no test file has changed yet, it reminds Claude that the test goes first. It never blocks the edit, and it speaks once per session and branch. It stays silent for test files, documentation, configuration, files that git ignores and `exp/` branches. It looks only at file names, so it cannot tell a refactor from new behaviour. To turn it off, remove its entry from `hooks.PreToolUse` in `.claude/settings.json`.
- **`.claude/settings.json`**: denies `git push --force`, `git branch -D` and reading `.env` files (including `.env.example`) and `~/.ssh`; makes Claude Code ask the person before `git reset --hard`, `git clean`, `git checkout -- <path>` and `git restore`, which discard uncommitted work; registers the hooks and enables the `superpowers` plugin.
- **`.claude/agent-workflow/check-docs.sh`**: a command that `CLAUDE.md` lists among the checks to run before calling a task done. It fails when the index in `docs/README.md` no longer matches the files of `docs/`, the sections of the specification or the top-level folders of the code, and when a row of `estado.md` or `decisiones.md` lacks its code or its date. Each message says where the problem is and what to write.
- **`.claude/agent-workflow/CLAUDE.md.base`** and **`version`**: an untouched copy of the `CLAUDE.md` template as it was installed, and its version. They are there so a later version of the template can be merged without losing what the team wrote: running `/agent-workflow:setup-repo` again does it.
- **`.gitattributes`**: normalizes line endings. `.sh` files always use LF so bash can run them on Windows.

The skill does the mechanical part with two scripts: `copiar.sh` lists what the repository lacks and copies it without overwriting anything, and `verificar.sh` checks the result (nothing left to fill in, hooks, settings, `docs/`, and that no line that was already committed was lost).

## Repository layout

```text
.claude-plugin/
  plugin.json         plugin manifest
  marketplace.json    lets you install it from this repository
skills/
  setup-repo/
    SKILL.md            the steps
    datos.md            what to find out in the repository and how to write it
    existentes.md       what to do when the repository already has files
    actualizar.md       what to do when the repository already has the template
    recomendaciones.md  optional plugins and hooks it suggests
    copiar.sh           lists what is missing and copies without overwriting
    verificar.sh        checks an installation
    template/           files copied into the target repository
  review-branch/
    SKILL.md            the steps
    revision.sh         what a review covers and the verdict of each commit
    hallazgos.md        severity and format of a finding, read by the subagents
    revisor-codigo.md   instructions for the code reviewer
    revisor-pedido.md   instructions for the criteria and scope reviewer
    validador.md        instructions for the subagent that checks each finding
  merge-branch/
    SKILL.md            the steps
    merge.sh            checks that a branch can go into the main branch and takes it there
  write-handoff/
    SKILL.md            the steps
    traspaso.sh         where HANDOFF.md goes, makes git ignore it, and the facts of the moment
  run-spike/
    SKILL.md            the steps
    spike.sh            opens a spike in its own folder and branch, commits it, closes it and lists them
  weigh-decision/
    SKILL.md            the steps
    historia.sh         what the project already decided, discarded and measured, with file and line
    voz.md              instructions for the three subagents (skeptic, pragmatist, critic)
  write-spec/
    SKILL.md            the steps
    especificacion.sh   what the specification already has, the next CA-xx code, and a check of its form
    esqueleto.md        the specification skeleton, the same one the template installs
  write-runbook/
    SKILL.md            the steps
    runbook.sh          lists the runbooks, creates one from the skeleton and checks its form
    esqueleto.md        the runbook skeleton
    prueba.md           instructions for the subagent that reads only the runbook
  test-first/
    SKILL.md            the steps
    ciclo.sh            runs each red, green, full-suite run and canary, and prints the evidence table
    bug.md              what changes when the request is a bug
    mutantes.md         what to do when the project has a mutation testing tool
  design-ports/
    SKILL.md            the steps
    capas.sh            what docs/arquitectura.md declares, and a check of the imports against it
    migrar.md           how to move existing code, one slice at a time
    herramientas.md     the same rule in the language's own tool, when the project has one
  contract-first/
    SKILL.md            the steps
    contrato.sh         what docs/contratos.md declares, a check of it, and whether a branch changed the contract before the code
    existente.md        what changes when the boundary already works and has no contract
    compatibilidad.md   which changes break a consumer, and how to make one without breaking it
  model-domain/
    SKILL.md            the steps
    modelo.sh           what docs/modelo.md holds, creates it from the skeleton and checks its form
    esqueleto.md        the skeleton of docs/modelo.md
  run-retro/
    SKILL.md            the steps
    retro.sh            what the repo recorded of a piece of work, what is written for the agent and what runs by itself
tests/                  behavior tests for the hooks and scripts
```

The tests are bash scripts: `bash tests/<name>.test.sh` (on Windows, from Git Bash).

## Adding a skill

1. Create `skills/<name>/SKILL.md`. The name is lowercase with hyphens and starts with a verb when possible (like `setup-repo`).
2. In the frontmatter, the `description` of a skill that Claude can start on its own says only when to use it ("Use when..."), not the steps it follows. A skill that only the user runs (`disable-model-invocation: true`) says what it does instead.
3. Add it to the skills table in this README and bump the version in `plugin.json`, `marketplace.json` and `skills/setup-repo/template/.claude/agent-workflow/version` (`bash tests/plantilla.test.sh` fails if they differ).

## License

[MIT](LICENSE)

---

# Versión en español

Plugin de Claude Code con nuestra forma de desarrollar software con agentes: cómo se prepara un repo, cómo se trabaja en él, cómo se revisa el trabajo, cómo se mergea, cómo se le pasa un trabajo a medias a la sesión siguiente, cómo se responde una pregunta de diseño con un experimento descartable, cómo se sopesa una decisión difícil de revertir, cómo se escribe la especificación antes de construir, cómo se deja escrito un proceso que el equipo repite, cómo se construye con el test primero, cómo se separa la lógica de la base, la red y el framework con puertos y adaptadores, cómo se acuerdan los datos que se pasan dos programas antes de construir cualquiera de los dos, cómo se ordenan los hechos, las palabras y las reglas del negocio antes de escribir la especificación, y cómo se mira un trabajo terminado para cambiar lo que lo hizo costar de más.

## Instalación

```text
/plugin marketplace add salvanya/agent-workflow
/plugin install agent-workflow@agent-workflow
```

Para probarlo sin instalarlo, desde una copia local:

```bash
claude --plugin-dir "<ruta a esta carpeta>"
```

## Skills

| Skill | Qué hace | Cuándo se usa | Está funcionando si |
|---|---|---|---|
| `/agent-workflow:setup-repo` | Instala la metodología en un repo: primero mira, pregunta todo en una sola ronda y después copia lo que falta y combina lo que ya existe. En un repo que ya la tiene, la actualiza: muestra qué entra, qué cambió tu equipo y se conserva, y qué choca, y espera tu sí | Una vez por repo, nuevo o existente, y de nuevo después de actualizar el plugin | No se escribe nada antes de que respondas sus preguntas, ningún archivo que ya tenías pierde una línea y su verificación termina con `0 FAIL` |
| `agent-workflow:review-branch` | Revisa los commits de la rama actual antes de mergear. Un subagente revisa el código (errores, seguridad, las reglas de `CLAUDE.md`), otro lo compara con los criterios de aceptación del paso y su alcance, y un tercero intenta refutar cada hallazgo. Registra el veredicto, aprobada o rechazada, para ese commit exacto | Cuando el trabajo de una rama está terminado, antes de mergearla. No para un pull request de GitHub por número, un solo archivo o una auditoría de seguridad de todo el repo | Cada hallazgo trae su archivo, su línea y su evidencia; una rama con chequeos en rojo no se revisa; después de un commit nuevo, el veredicto anterior deja de valer |
| `agent-workflow:merge-branch` | Lleva una rama revisada a la rama principal, sin pull request. Le trae la rama principal si avanzó, actualiza `docs/estado.md`, corre los chequeos sobre ese resultado y te hace una sola pregunta de sí o no. Con tu sí hace push, mueve la rama principal a ese mismo commit y borra la rama local | Cuando una rama está terminada y revisada. No para abrir o mergear un pull request de GitHub, ni para mergear una rama de trabajo en otra | No se publica nada ni se mueve la rama principal antes de tu sí; una rama sin revisión aprobada, o que cambió después, no se mergea; lo que llega a la rama principal es el commit que se te mostró |
| `agent-workflow:write-handoff` | Escribe `HANDOFF.md` en la raíz del proyecto para que una sesión nueva retome un trabajo a medias: el objetivo, qué anda y qué está roto (comprobado en ese momento, no recordado), qué se intentó y por qué falló, los próximos pasos y lo que pediste que no se haga. Las decisiones, los atajos y lo descartado van antes a `docs/`; el traspaso solo los nombra. Git ignora el archivo | Cuando cortás un trabajo por la mitad y vas a seguir después o en una sesión nueva, o cuando una sesión larga insiste con el mismo arreglo que ya falló. No para el reporte final de un trabajo terminado | `git status` no lista el archivo; una sesión nueva que lee solo ese archivo no repite lo que ya falló y te cuenta qué entendió antes de cambiar nada |
| `agent-workflow:run-spike` | Responde una pregunta de diseño con un spike: código descartable en una carpeta aparte y en su propia rama `exp/`, para no tocar tu rama de trabajo ni lo que tiene sin commitear. La pregunta y qué resultado la respondería se commitean antes que el código. El resultado medido queda anotado en `docs/estado.md`, con un puntero a la rama | Cuando una pregunta no se resuelve charlando ni leyendo (si algo es lo bastante rápido, si un enfoque funciona, cuál de dos opciones conviene). No para construir la funcionalidad ni para arreglar un bug | Tu rama de trabajo no muestra cambios, salvo las filas nuevas en `docs/`; la rama `exp/` tiene `SPIKE.md` con la pregunta, el criterio, el comando y su salida; la respuesta te llega con un número medido |
| `agent-workflow:weigh-decision` | Antes de una decisión difícil de revertir, lista lo que el proyecto ya decidió, descartó y midió, y cita con archivo y línea lo que contradice o repite cada opción. Después tres subagentes que no ven la conversación opinan cada uno desde un ángulo (escéptico, pragmático, crítico). La síntesis muestra el desacuerdo más fuerte en vez de promediarlo, y decidís vos. Tu respuesta queda como una fila `DEC-xx` | Cuando elegís una base de datos, un framework, una arquitectura (event sourcing, CQRS, partir en servicios) o un modelo de datos, cuando reemplazás una decisión anterior, o cuando querés los argumentos en contra de un plan. No para una elección barata de deshacer, una pregunta de hecho ni una revisión de código | La síntesis cita las filas de `docs/` que van contra la propuesta, cada voz nombra una opción y qué la haría cambiar, la objeción más fuerte aparece aunque la recomendación vaya para otro lado, y nada se registra ni se construye antes de tu respuesta |
| `agent-workflow:write-spec` | Convierte un pedido en pasos de `docs/especificacion.md` que se pueden construir y comprobar. Lee lo que el proyecto ya dice, pregunta en rondas solo lo que te toca decidir a vos (cada pregunta con su respuesta recomendada primero), parte el pedido en rebanadas verticales que se pueden mostrar andando solas, y escribe cada criterio de aceptación (`CA-xx`) con lo que se vería si no se cumple. Lo que nadie respondió queda escrito como pregunta abierta, no se adivina | Antes de construir un proyecto nuevo, una funcionalidad o un cambio de comportamiento que la especificación todavía no describe, o cuando un paso no tiene criterios de aceptación. No para un bug contra algo que ya está especificado, un refactor, ni para decidir cómo se construye | No se escribe nada antes de que respondas; cada paso nuevo dice qué se puede mostrar cuando esté hecho; cada criterio dice qué lo mostraría falso; lo que contestaste con "no sé" figura en "Preguntas abiertas"; su comprobación termina con "0 problemas" |
| `agent-workflow:write-runbook` | Deja escrito en `docs/runbooks/<nombre>.md` un proceso que el equipo repite (sacar una versión, desplegar, dar de alta un cliente), para que lo pueda hacer una persona o un agente que no estuvo, solo con el documento. Parte de la última vez que el proceso se hizo de verdad (commits, etiquetas, los comandos de esta conversación), te pregunta lo que no deja rastro, marca cada paso como fijo o como decisión con su opción por defecto, pone un control humano antes de lo que publica, borra o no se puede deshacer, y hace que un subagente que solo lee el documento diga dónde tendría que adivinar | Cuando el mismo trabajo de varios pasos se hizo a mano por segunda vez y nada lo describe, o cuando pedís un runbook, un checklist o "dejá escrito cómo hacemos X". No para hacer el proceso, un trabajo de una sola vez, automatizarlo con un script ni explicar cómo funciona el código | No se escribe nada antes de que respondas; cada paso dice cómo se ve que salió bien y qué hacer si no; los descuidos de las corridas anteriores figuran en "Dónde se traba"; lo que nadie sabía figura en "Preguntas abiertas"; el runbook queda en `borrador` hasta que alguien haga el proceso entero solo con el documento; su comprobación termina con "0 problemas" |
| `agent-workflow:test-first` | Construye un comportamiento, o arregla un bug, de a un test por vez. Cada test se escribe y se ve fallar por el motivo que se previó antes de correrlo; después va el cambio más chico que lo hace pasar, y después la suite entera. Al final se rompe una línea a propósito para comprobar que los tests miran de verdad (un "canario"). Un script corre cada paso y guarda la evidencia: frena un rojo que no falló, un verde con el test cambiado y el código escrito antes de su test, y registra aparte un test que pasó sin cambiar nada, que después necesita su propio canario. Para un bug suma el invariante en una oración, los otros lugares con el mismo problema, los llamadores legítimos que tienen que seguir andando y cinco compuertas antes de darlo por arreglado | Cuando se va a escribir o cambiar código cuyo comportamiento se puede probar: un paso o un criterio de la especificación, una funcionalidad, un bug. No para configuración o cableado sin comportamiento propio, código descartable, un cambio de nombre ni documentación | El informe trae una tabla con una fila por ciclo (criterio, comando, la falla vista en rojo, qué cambió en verde); cada test nombra su `CA-xx`; ningún test cambió entre su rojo y su verde; una línea rota a propósito puso un test en rojo |
| `agent-workflow:design-ports` | Decide si un trabajo necesita puertos y adaptadores (arquitectura hexagonal) y, si los necesita, muestra el diseño y espera tu sí antes de tocar código. Clasifica cada cosa que el trabajo usa de afuera del proceso según con qué la pueden correr los tests: un servicio remoto o de terceros lleva un adaptador en memoria; lo que tiene un sustituto local (un archivo en una carpeta temporal) se prueba con el adaptador real. Con tu sí escribe la regla en `docs/arquitectura.md` (las capas y lo que cada una no puede importar, y cada puerto con lo que usa en producción y en los tests), registra la decisión e instala un script que compara los imports con esa regla. Después construye una sola rebanada con `test-first`: primero el caso de uso, sin HTTP ni red, y los mismos tests corren contra el adaptador en memoria y contra el real. Termina rompiendo la regla a propósito para ver fallar el chequeo | Cuando la lógica de una funcionalidad depende de un servicio remoto, una base, una cola o archivos, cuando las reglas de negocio están mezcladas con código de HTTP o de almacenamiento, cuando los tests necesitan la base o la red reales para correr, o cuando pedís arquitectura hexagonal o puertos y adaptadores. No para un ABM simple, un script, un prototipo ni un spike | Claude dice si aplica y por qué antes de proponer nada; ningún archivo cambia antes de tu sí; cada puerto de `docs/arquitectura.md` dice con qué corre en producción y en los tests; `capas.sh comprobar` termina con "sin problemas", y el informe lo muestra fallando con un import plantado a propósito |
| `agent-workflow:contract-first` | Decide si un trabajo necesita un contrato entre un proveedor y sus consumidores (un frontend y un backend, dos servicios) y, si lo necesita, muestra el contrato o su cambio y espera tu sí antes de tocar código. El contrato es un archivo por frontera, en un formato que una máquina puede comprobar (OpenAPI, JSON Schema, Protocol Buffers), escrito desde lo que necesita cada consumidor. Con tu sí commitea el contrato solo, antes que el código, anota la frontera en `docs/contratos.md` e instala un script que la comprueba. Después construye cada lado con `test-first`: un test valida la respuesta real del proveedor contra el archivo del contrato, y otro valida los datos de prueba del consumidor contra el mismo archivo. Cuando la frontera ya funciona sin contrato, el primer contrato describe lo que el proveedor manda hoy. Un cambio que rompería a un consumidor se parte en dos: ahora se agrega lo nuevo al lado de lo viejo, y lo viejo se quita más adelante. Termina rompiendo cada lado a propósito para ver fallar su test | Cuando un cambio agrega o altera lo que pasa entre dos programas que se despliegan o se escriben por separado: un campo, un tipo, si algo es obligatorio o puede venir en `null`, un valor de un enumerado, un error. También cuando los mocks ya no coinciden con lo que el proveedor manda de verdad. No para llamadas adentro de un mismo programa, una API de terceros que no podés cambiar, ni un spike | Claude dice si aplica y por qué antes de proponer nada; ningún archivo cambia antes de tu sí; el contrato se commitea solo, antes que el código de cualquiera de los dos lados; cada lado tiene un test que valida contra el mismo archivo; `contrato.sh comprobar` termina con "sin problemas", y el informe dice de cada línea del contrato quitada o cambiada si es compatible |
| `agent-workflow:model-domain` | Antes de la especificación, ordena lo que el negocio dijo y lo deja en `docs/modelo.md`: los hechos que pasan, las palabras que significan cosas distintas según quién las dice, las partes del negocio donde cada palabra significa una sola cosa (contextos) y las reglas que valen siempre, cada una con los datos que abarca y quién la confirmó. Primero comprueba, con citas del pedido, si hay algo que modelar, y si no lo hay lo dice en dos líneas. Muestra un borrador con el origen de cada fila, pregunta lo que solo puede contestar alguien del negocio (qué significa una palabra para cada persona, si una regla es verdadera o es como quedó programada, qué pasa cuando algo se rechaza, vence o nadie hace nada) y escribe después de las respuestas. Lo que nadie contestó queda como pregunta abierta, y la regla que nadie confirmó queda marcada `(inferido)`. Un script comprueba la forma del documento. No escribe criterios de aceptación ni código, y no nombra agregados, eventos ni servicios | Cuando un pedido trae reglas que tienen que cumplirse a través de más de un dato ("nunca", "siempre", "una sola vez"), palabras que dos personas del negocio usan distinto, o una parte nueva del negocio contada con las palabras de quienes hacen el trabajo. También cuando pedís modelar el dominio, Domain-Driven Design, contextos delimitados, un lenguaje ubicuo o un event storming. No para un alta, baja y modificación sin reglas propias, un problema puramente técnico, una sola regla que entra en un criterio de aceptación, ni para elegir CQRS, event sourcing o partir en servicios | Claude dice antes que nada qué regla y qué palabra justifican modelar; no se escribe nada antes de tus respuestas; cada fila dice de dónde sale; una regla lleva un nombre solo si esa persona la dijo o la aceptó como quedó escrita; una palabra con dos significados tiene una fila por contexto; `modelo.sh comprobar` termina con "0 problemas", y el informe lista lo que sigue sin confirmar y a quién preguntarle |
| `agent-workflow:run-retro` | Mira un trabajo que terminó, en la conversación y en lo que el repo registró (commits que arreglaron o deshicieron otros, revisiones rechazadas, atajos), y propone cambios a lo que rodea al agente para que lo que costó no vuelva a costar: un chequeo que falla solo, una línea de `CLAUDE.md`, un documento. Cada propuesta lleva la evidencia que la justifica (las palabras de la persona, un commit, un `archivo:línea`), a dónde va y el texto exacto. Lo que un comando puede comprobar va a un chequeo y no a una línea; una regla que ya estaba escrita y no se cumplió no recibe una segunda línea. Revisa también las líneas con fecha de `CLAUDE.md` que tienen más de 90 días y los comandos escritos que ya no existen. Escribe solo lo que aprobás, en un commit propio; una propuesta que rechazás con un motivo queda anotada para no volver a proponerla. Los bugs y pendientes que ve de paso van en una lista aparte y no los toca | Cuando un trabajo terminó, o salió mal, y querés saber qué cambiar para que no se repita; cuando corregiste lo mismo más de una vez; o cuando querés revisar las líneas de correcciones de `CLAUDE.md`. No para revisar el código de una rama, traspasar un trabajo a medias ni arreglar el bug | No se escribe nada antes de tu respuesta; cada propuesta cita su evidencia y muestra el texto exacto; los bugs del producto van en su propia lista; un chequeo nuevo se vio fallar con un caso plantado antes de commitearlo; el informe dice cuántas palabras tenía `CLAUDE.md` antes y después |

`setup-repo` corre solo cuando la escribís: Claude no la dispara por su cuenta. `review-branch` la dispara Claude cuando una rama está lista para mergear, y `merge-branch` cuando ya está aprobada; también se las podés pedir ("revisá esta rama", "mergeá esta rama"). `merge-branch` nunca publica sin tu sí. `write-handoff` la dispara Claude cuando decís que cortás o que querés una sesión nueva, o cuando pedís un traspaso. `run-spike` la dispara Claude cuando una pregunta de diseño necesita un experimento para responderse, o cuando le pedís que pruebe algo. `weigh-decision` la dispara Claude antes de una decisión difícil de revertir con alternativas reales, o cuando pedís una segunda opinión; lanza tres subagentes, así que cuesta más que una respuesta normal. `write-spec` la dispara Claude cuando pedís algo que la especificación todavía no describe, o cuando le pedís que escriba o complete la especificación o sus criterios de aceptación; termina con la especificación commiteada y no empieza a construir. `write-runbook` la dispara Claude cuando hay que dejar escrito un proceso que el equipo repite, o cuando pedís un runbook o un checklist; lanza hasta tres subagentes para probar el documento, y termina con el runbook commiteado, sin hacer el proceso. `test-first` la dispara Claude cuando va a escribir o cambiar código cuyo comportamiento se puede probar, o cuando pedís TDD; termina con la tabla de evidencia y no revisa ni mergea la rama. `design-ports` la dispara Claude cuando la lógica de una funcionalidad depende de algo de afuera del proceso, o cuando pedís arquitectura hexagonal o puertos y adaptadores; dice si aplica, y si aplica frena con la propuesta y construye recién con tu sí. `contract-first` la dispara Claude cuando un cambio toca los datos que se pasan dos programas que se despliegan por separado, o cuando pedís un contrato o el esquema de una API; funciona igual: dice si aplica, muestra el contrato y construye recién con tu sí. `model-domain` la dispara Claude cuando un pedido trae reglas del negocio que abarcan más de un dato o palabras que la gente del negocio usa distinto, o cuando pedís modelar el dominio o DDD; pregunta antes de escribir, y termina con el modelo, no con la especificación. `run-retro` la dispara Claude cuando pedís la retrospectiva de un trabajo, o qué cambiar para que algo no vuelva a pasar; frena con sus propuestas y escribe solo las que aprobás.

## Qué instala `setup-repo`

La plantilla está en [skills/setup-repo/template/](skills/setup-repo/template/):

- **`CLAUDE.md`** (guardado como `CLAUDE.md.template`): las reglas del proyecto. Cubre la fuente de verdad, el estado, las decisiones, el inicio de sesión, cómo se escribe en `docs/`, cómo trabajar (anunciar el tamaño del trabajo, mirar el código real antes de actuar, preguntar, cuándo frenar, causa raíz, verificar lo que reporta un subagente, convertir en regla lo que se corrige dos veces), git, la convivencia con `superpowers` y la verificación con evidencia (PASS, FAIL o NO CORRIDO; lo que se abre durante el trabajo termina confirmado, descartado con su razón o pendiente). Su lista de comandos incluye `check-docs.sh`.
- **`docs/`**: el mapa de la documentación (`README.md`); un esqueleto de especificación (`especificacion.md`) con glosario del dominio, pasos cortados en rebanadas verticales con criterios de aceptación `CA-xx`, supuestos y preguntas abiertas; el estado del proyecto (`estado.md`, con lo descartado y los atajos `A-xx`); y las decisiones técnicas (`decisiones.md`, `DEC-xx`), solo las difíciles de revertir, sorprendentes sin contexto y con alternativas reales.
- **`.claude/hooks/session-start.sh`**: al abrir, retomar o limpiar la sesión hace `git fetch origin` y deja en el contexto la rama, el atraso respecto de `origin/main`, los cambios sin commitear, los worktrees, las señales de otra sesión y un índice del trabajo: los pasos en curso de `estado.md` y las últimas cinco decisiones vigentes. Si hay un `HANDOFF.md` esperando en la raíz, lo avisa. Después de una compactación imprime solo ese índice, sin fetch. Nunca hace pull, y mantiene su salida dentro del límite de 10.000 caracteres que Claude Code les pone a los hooks.
- **`.claude/hooks/guard-git.sh`**: bloquea `git commit` en `main`, salvo para terminar un merge con conflictos. En cualquier rama, bloquea saltearse los hooks de git del proyecto: `--no-verify` (y `-n` en commit) y cambiar `core.hooksPath`. Corre solo con comandos de git y falla cerrado: si el script falta o se cuelga, los comandos de git se bloquean en vez de pasar (requiere Claude Code 2.1.295 o posterior).
- **`.claude/hooks/test-reminder.sh`**: cuando Claude está por editar un archivo de código en una rama que todavía no tiene ningún archivo de test cambiado, le recuerda que el test va primero. Nunca bloquea la edición, y avisa una vez por sesión y rama. No dice nada con archivos de test, documentación, configuración, archivos que git ignora ni en ramas `exp/`. Mira solo los nombres de los archivos, así que no distingue un refactor de un comportamiento nuevo. Para apagarlo, se quita su entrada de `hooks.PreToolUse` en `.claude/settings.json`.
- **`.claude/settings.json`**: deniega `git push --force`, `git branch -D` y leer los `.env` (también `.env.example`) y `~/.ssh`; hace que Claude Code le pida confirmación a la persona antes de `git reset --hard`, `git clean`, `git checkout -- <ruta>` y `git restore`, que descartan trabajo sin commitear; registra los hooks y activa el plugin `superpowers`.
- **`.claude/agent-workflow/check-docs.sh`**: un comando que `CLAUDE.md` lista entre los chequeos que se corren antes de dar un trabajo por terminado. Falla cuando el índice de `docs/README.md` ya no coincide con los archivos de `docs/`, las secciones de la especificación o las carpetas de primer nivel del código, y cuando una fila de `estado.md` o de `decisiones.md` no tiene su código o su fecha. Cada mensaje dice dónde está el problema y qué escribir.
- **`.claude/agent-workflow/CLAUDE.md.base`** y **`version`**: una copia sin tocar de la plantilla de `CLAUDE.md` tal como se instaló, y su versión. Sirven para que una versión nueva de la plantilla se pueda combinar sin perder lo que escribió el equipo: lo hace volver a correr `/agent-workflow:setup-repo`.
- **`.gitattributes`**: normaliza los finales de línea. Los `.sh` siempre van con LF para que bash los corra en Windows.

La skill hace la parte mecánica con dos scripts: `copiar.sh` lista lo que le falta al repo y lo copia sin pisar nada, y `verificar.sh` comprueba el resultado (que no queden datos por completar, los hooks, la configuración, `docs/`, y que no se haya perdido ninguna línea que ya estaba commiteada).

## Estructura del repo

```text
.claude-plugin/
  plugin.json         manifiesto del plugin
  marketplace.json    permite instalarlo desde este repo
skills/
  setup-repo/
    SKILL.md            los pasos
    datos.md            qué averiguar en el repo y cómo escribirlo
    existentes.md       qué hacer cuando el repo ya tiene archivos
    actualizar.md       qué hacer cuando el repo ya tiene la plantilla
    recomendaciones.md  plugins y hooks opcionales que sugiere
    copiar.sh           lista lo que falta y copia sin pisar
    verificar.sh        comprueba una instalación
    template/           archivos que se copian al repo destino
  review-branch/
    SKILL.md            los pasos
    revision.sh         qué cubre una revisión y el veredicto de cada commit
    hallazgos.md        gravedad y formato de un hallazgo, lo leen los subagentes
    revisor-codigo.md   instrucciones del revisor del código
    revisor-pedido.md   instrucciones del revisor de criterios y alcance
    validador.md        instrucciones del subagente que comprueba cada hallazgo
  merge-branch/
    SKILL.md            los pasos
    merge.sh            comprueba que una rama pueda entrar a la rama principal y la lleva
  write-handoff/
    SKILL.md            los pasos
    traspaso.sh         dónde va HANDOFF.md, hace que git lo ignore y junta los datos del momento
  run-spike/
    SKILL.md            los pasos
    spike.sh            abre un spike en su carpeta y su rama, lo commitea, lo cierra y los lista
  weigh-decision/
    SKILL.md            los pasos
    historia.sh         lo que el proyecto ya decidió, descartó y midió, con archivo y línea
    voz.md              instrucciones de los tres subagentes (escéptico, pragmático, crítico)
  write-spec/
    SKILL.md            los pasos
    especificacion.sh   qué tiene escrito la especificación, qué código CA-xx sigue y si tiene la forma
    esqueleto.md        el esqueleto de la especificación, el mismo que instala la plantilla
  write-runbook/
    SKILL.md            los pasos
    runbook.sh          lista los runbooks, crea uno con el esqueleto y comprueba su forma
    esqueleto.md        el esqueleto de un runbook
    prueba.md           instrucciones del subagente que solo lee el runbook
  test-first/
    SKILL.md            los pasos
    ciclo.sh            corre cada rojo, verde, suite entera y canario, e imprime la tabla de evidencia
    bug.md              qué cambia cuando el pedido es un bug
    mutantes.md         qué hacer cuando el proyecto tiene una herramienta de mutation testing
  design-ports/
    SKILL.md            los pasos
    capas.sh            qué declara docs/arquitectura.md, y la comparación de los imports con eso
    migrar.md           cómo llevar código que ya existe, de a una rebanada
    herramientas.md     la misma regla en la herramienta del lenguaje, si el proyecto tiene una
  contract-first/
    SKILL.md            los pasos
    contrato.sh         qué declara docs/contratos.md, su chequeo, y si una rama cambió el contrato antes que el código
    existente.md        qué cambia cuando la frontera ya funciona y no tiene contrato
    compatibilidad.md   qué cambios rompen a un consumidor, y cómo hacer uno sin romperlo
  model-domain/
    SKILL.md            los pasos
    modelo.sh           qué tiene docs/modelo.md, lo crea con el esqueleto y comprueba su forma
    esqueleto.md        el esqueleto de docs/modelo.md
  run-retro/
    SKILL.md            los pasos
    retro.sh            qué registró el repo de un trabajo, qué hay escrito para el agente y qué corre solo
tests/                  pruebas de comportamiento de los hooks y los scripts
```

Las pruebas son scripts de bash: `bash tests/<nombre>.test.sh` (en Windows, desde Git Bash).

## Agregar una skill

1. Crear `skills/<nombre>/SKILL.md`. El nombre va en minúsculas con guiones y empieza con un verbo cuando se puede (como `setup-repo`).
2. En el frontmatter, la `description` de una skill que Claude puede disparar por su cuenta dice solo cuándo usarla ("Use when..."), no qué pasos sigue. La de una skill que solo corre el usuario (`disable-model-invocation: true`) dice qué hace.
3. Sumarla a la tabla de skills de este README y subir la versión en `plugin.json`, `marketplace.json` y `skills/setup-repo/template/.claude/agent-workflow/version` (`bash tests/plantilla.test.sh` falla si no coinciden).

## Licencia

[MIT](LICENSE)
