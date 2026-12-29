# Production smoke for curiositycorp.org

A Playwright smoke against the live site https://curiositycorp.org (hypervoid/admiral#123). It runs only in CI (Kubernetes runner pods), never against a local server.

After the site corrections in Curiosity-Corp/overview#43, ten former signup pages must return 200.
The seven retired signup URLs and the former confirmation page must return 404 and stay out of the sitemap.
The Mailchimp checks also run on those error responses. Five legacy briefs and five internal files must return 404.

- **What it checks:** the landing page and the key customer pages (programs, a program page, donate and registration or volunteer) return 200, render, show their images, and raise no console errors, uncaught exceptions or failed assets. The 17 pages that once carried the Tao Learning Mailchimp newsletter form must have no form posting to, and send no request to, a Mailchimp host (Curiosity-Corp/curiosity-corp#24). It covers desktop (1440 px) and mobile (390 px) widths. It is read-only: no form is filled or submitted, and reCAPTCHA requests are blocked.
- **When it runs:** job `e2e:production` on `gh-pages` runs 20 minutes after each push there (a publish), once the mirror and the Pages build are done, and at once in a hand-run pipeline on `gh-pages`. It takes the suite and its job definition (`production.gitlab-ci.yml`) from `main`. To try a change to the suite, use **Run pipeline** on its branch with `PRODUCTION_E2E=true`.
- **What it reports:** `production-e2e.mjs` first checks that the CI pod resolves the site to a public address, not the Ziti ingress (FocusApiary/ziti#215). It then runs the smoke and writes `production-e2e/note.md` with pass or fail, the failed tests, the pipeline link and the full-page landing screenshot. The hourly MASTER walk (hypervoid/admiral) reads the job, posts the result on Curiosity-Corp/overview#9 and files a red run as the unit's first job. Artifacts: `e2e/production-e2e/` (note, screenshots), `e2e/playwright-report/` and `e2e/test-results/`.
- **A red result is the unit's first job.**

The runner is the same file as `scripts/production-e2e.mjs` in Curiosity-Corp/developerdojo. Change all three copies (developerdojo, curiosity-corp, ignite-curiosity) together.
