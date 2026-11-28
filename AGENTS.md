# YumePort agent instructions

1. Never create branches with the `codex/` prefix. Use `<type>/<kebab-case-topic>`, for example `feat/krkr-launcher`, `fix/save-path`, or `docs/repository-workflow`.
2. Use GitButler (`but`) for version-control operations. Use a dedicated branch for each task and commit only the changes that belong to it. Preserve other contributors’ work.
3. Open a GitHub pull request targeting `main` for every change. Push only the topic branch, address review feedback, and merge through GitHub after required checks pass. Use squash merge so the PR title becomes the commit subject on `main`.

## Pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) for titles. Write `type(scope): summary` or `type: summary`, with a lowercase type and a short, action-oriented summary. Examples include `feat(krkr): launch a KiriKiri game`, `fix(saves): preserve existing save directories`, and `docs: document the repository workflow`.
- Use `feat` for features and `fix` for bug fixes. For other work use `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `style`, or `revert`. Mark breaking changes as `type(scope)!: summary` and describe the impact in the PR body.
- Keep each PR focused on one outcome. Describe what changed, why, and how it was verified. Link the relevant issue when one exists. Mention any unverified behavior that affects review. See [GitHub’s guide to helping others review your changes](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/getting-started/helping-others-review-your-changes).

## Project structure

Read the [project structure guide](docs/project-structure.md) before adding or moving app code, runtime integration, resources, or tests. Create the planned directories as the corresponding code is added.

## Development skills

Project skills live in `Skills/`. Start with the [Skills index](Skills/README.md), then read the `SKILL.md` for the workflow that applies to the task. Add new skills to the index when you create them.

## First release

YumePort is a macOS launcher for visual novels. The first release targets KiriKiri (KRKR) games. When reporting compatibility, record the runtime version, macOS version, CPU architecture, and the behavior actually verified.
