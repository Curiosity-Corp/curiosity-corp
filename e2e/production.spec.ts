import { expect, test, type Page } from '@playwright/test';

// Production smoke for curiositycorp.org (hypervoid/admiral#123): the pages a customer lands on load,
// render, show their images and raise no script errors. Read-only: no form is filled or submitted,
// and reCAPTCHA requests are blocked so the run sends no reCAPTCHA traffic.
// The site itself lives on the gh-pages branch; this suite lives on main so it is not published.

const PAGES: ReadonlyArray<{ path: string; what: string }> = [
  { path: '/cause/index.html', what: 'Programs' },
  { path: '/cause/curiosity-camps.html', what: 'A program page (Curiosity Camps)' },
  { path: '/get-involved/give.html', what: 'Donate' },
  { path: '/get-involved/volunteer.html', what: 'Volunteer' },
  { path: '/events/index.html', what: 'Events' },
];

const BLOCKED = /(^https?:\/\/(www\.)?(google\.com|gstatic\.com|recaptcha\.net)\/recaptcha\/)/;

async function open(page: Page, path: string) {
  const problems: string[] = [];
  await page.route(BLOCKED, (route) => route.abort());
  page.on('pageerror', (error) => problems.push(`uncaught: ${error.message}`));
  page.on('console', (message) => {
    if (message.type() !== 'error') return;
    const where = message.location().url;
    // Errors from the requests this test blocks on purpose are not the site's fault.
    if (BLOCKED.test(where) || /recaptcha/i.test(message.text())) return;
    problems.push(`console: ${message.text()}${where ? ` (${where})` : ''}`);
  });
  page.on('requestfailed', (request) => {
    if (BLOCKED.test(request.url())) return;
    if (request.resourceType() === 'image' || request.resourceType() === 'stylesheet' || request.resourceType() === 'script') {
      problems.push(`${request.resourceType()} failed: ${request.url()} (${request.failure()?.errorText ?? 'unknown'})`);
    }
  });
  const response = await page.goto(path, { waitUntil: 'load' });
  // Walk down the page so lazy images load, then give every image a moment to settle.
  await page.evaluate(async () => {
    for (let y = 0; y < document.documentElement.scrollHeight; y += window.innerHeight) {
      window.scrollTo(0, y);
      await new Promise((resolve) => setTimeout(resolve, 100));
    }
    window.scrollTo(0, 0);
  });
  await page
    .waitForFunction(() => Array.from(document.images).every((img) => img.complete), undefined, { timeout: 15_000 })
    .catch(() => undefined);
  return { response, problems };
}

async function brokenImages(page: Page) {
  return page.evaluate(() =>
    Array.from(document.images)
      .filter((img) => img.currentSrc !== '' && img.complete && img.naturalWidth === 0)
      .map((img) => img.currentSrc),
  );
}

test('the landing page loads cleanly for a customer', async ({ page }, testInfo) => {
  const { response, problems } = await open(page, '/');
  // Saved before any assertion, so a red run still shows the page. production-e2e.mjs posts it.
  await page.screenshot({ path: `production-e2e/landing-${testInfo.project.name}.png`, fullPage: true });
  expect(response?.status()).toBe(200);
  await expect(page).toHaveTitle(/\S/);
  expect(await brokenImages(page), 'images that did not load').toEqual([]);
  expect(problems, 'console errors, uncaught exceptions and failed assets').toEqual([]);
});

for (const { path, what } of PAGES) {
  test(`${what} (${path}) loads cleanly`, async ({ page }) => {
    const { response, problems } = await open(page, path);
    expect(response?.status(), path).toBe(200);
    await expect(page).toHaveTitle(/\S/);
    await expect(page.locator('body')).toBeVisible();
    expect(await brokenImages(page), 'images that did not load').toEqual([]);
    expect(problems, 'console errors, uncaught exceptions and failed assets').toEqual([]);
  });
}

// Newsletter sign-ups must never go back to the pre-rebrand Tao Learning Mailchimp list
// (Curiosity-Corp/curiosity-corp#24): these 17 pages carried a form that posted to
// taolearning.us3.list-manage.com until !8 removed it. Read-only: forms are inspected, never submitted.
const FORMER_MAILCHIMP_PAGES: ReadonlyArray<string> = [
  '/index.html',
  '/about/pedagogy.html',
  '/cause/iblossom.html',
  '/get-involved/volunteer.html',
  '/impact/mission.html',
  '/info/index.html',
  '/info/mail.html',
  '/info/mail_orig.html',
  '/info/mailnew.html',
  '/info/tli_invitation.html',
  '/info/welcome.html',
  '/info/welcome2.html',
  '/partner/corporation.html',
  '/partner/higher-education.html',
  '/partner/ngo.html',
  '/partner/research.html',
  '/partner/sme.html',
];

const THIRD_PARTY_LIST = /(^|\.)(list-manage\.com|chimpstatic\.com|mailchimp\.com)$/i;

for (const path of FORMER_MAILCHIMP_PAGES) {
  test(`${path} sends no sign-up to a third-party Mailchimp list (#24)`, async ({ page }) => {
    const requests: string[] = [];
    await page.route(BLOCKED, (route) => route.abort());
    page.on('request', (request) => {
      const { hostname } = new URL(request.url());
      if (THIRD_PARTY_LIST.test(hostname)) requests.push(request.url());
    });
    const response = await page.goto(path, { waitUntil: 'load' });
    expect(response?.status(), path).toBe(200);
    // form.action is the resolved absolute URL, so relative and protocol-relative actions are covered.
    const actions = await page.evaluate(() => Array.from(document.forms).map((form) => form.action));
    const listActions = actions.filter((action) => {
      try {
        return THIRD_PARTY_LIST.test(new URL(action).hostname);
      } catch {
        return false;
      }
    });
    expect(listActions, 'forms that post to a Mailchimp list').toEqual([]);
    expect(requests, 'requests to Mailchimp hosts').toEqual([]);
  });
}
