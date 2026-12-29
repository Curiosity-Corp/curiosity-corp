# CLAUDE.md

_Last verified: 2026-12-06._

Source of the Curiosity Research Corporation website, https://curiositycorp.org. Owner: Curiosity Corp (cmd-curiosity).

`main` holds no site. It has only README.md, LICENSE, renovate.json, `.gitlab-ci.yml` and `e2e/` (production smoke test).
The site is on `gh-pages`: plain HTML, CSS and JS, no build step. Read its own rules first: `git show origin/gh-pages:CLAUDE.md`.

## Serving path (README, checked 2026-11-19)

gh-pages (GitLab MR) → git-mirror-sync → GitHub `Curiosity-Corp/curiosity-corp` → GitHub Pages workflow
`.github/workflows/pages.yml` on gh-pages → Cloudflare → curiositycorp.org. Never push to GitHub by hand.

## Build, test, ship

- Site change: Draft MR into `gh-pages`. Pipeline: launch-sequence `static-site.yml`; fails on new dead local links
  (`scripts/check_links.py`, on gh-pages).
- MR into `main`: launch-sequence `pipelines/validate-only.yml`; preflight requires README to still name gh-pages.
- `e2e:list` (MR check): `npx playwright test --list` in `e2e/`. No browser.
- `e2e:production`: on gh-pages 20 minutes after each push; on `main` only by hand with `PRODUCTION_E2E=true`. Defined once, in `e2e/production.gitlab-ci.yml`.
  Runs `node production-e2e.mjs -- npx playwright test` against the live site. Read-only.
- Merging to `main` publishes nothing.

## Traps

- Changes on `main` do not reach the site. Only gh-pages does.
- Never edit or delete `CNAME` on gh-pages.
- A hand push to GitHub is overwritten by the mirror and leaves GitLab behind (FocusApiary/infrastructure#521).
- The hourly MASTER walk (hypervoid/admiral) reads `e2e:production` and posts the result on Curiosity-Corp/overview#9. Keep the job's name.

## Binding decisions

- No ADRs in this repo. Repo rules are the README "Rules" section and the comments in `.gitlab-ci.yml`.
- Related: FocusApiary/infrastructure `docs/git-mirror-sync-coverage.md`; hypervoid/admiral#123 (production e2e).

## Fleet

Fleet standards: `~/.claude/CLAUDE.md`. Ownership: hypervoid/hyperharness `src/hyperharness/prompts/ownership.md`.
