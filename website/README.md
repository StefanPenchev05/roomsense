# RoomSense website

The independent marketing frontend lives entirely in this directory. It needs no device, backend, account, API key or running Flutter build. The [implementation report](review/REPORT.md) includes screenshots, references, testing and outstanding approvals.

See [The Invisible Environment](review/CINEMA.md) for the scene map, animation lifecycle, verified routes and before-and-after gallery. For local motion review, build and preview as below. Start at the top with a viewport of at least 900 × 660 and reduced motion off. Resize or enable reduced motion to inspect the inline alternative.

See [Follow a measurement](review/MEASUREMENT.md) for the recommendation layout fix, the eight telemetry frames and the WebKit and Chromium checks.

See the [developer redesign report](review/REDESIGN.md) for before-and-after views and verification. See the [developer portal guide](review/DEVELOPERS.md) for the draft contract, local simulator, OpenAPI export, screenshots and review checklist. During development open `/developers/`. The default production build uses `/roomsense/developers/`.

## Local development

Use Node.js 24 and npm. From the repository root run

```sh
cd website
npm ci
npm run dev
```

Open the root URL printed by Vite. To reproduce the release checks, run the following in `website/`.

```sh
npm run check
npx playwright install chromium --only-shell
npm run test:browser
npm run preview
```

Preview at [the project URL](http://localhost:4173/roomsense/) unless Vite selects another port. On Linux, add `--with-deps` to the Playwright install command if browser libraries are missing. Run `npm run format` to write Prettier changes. The `check` command checks formatting, ESLint, strict TypeScript and Node tests, then builds and validates the static output. Run the browser test after building. It starts and closes its own preview server.

To check the priority chart and telemetry journey in both engines, run the following after building. These checks cover English and French, resizing, scroll direction, keyboard selection and reduced motion.

```sh
npx playwright install chromium webkit
npm run test:engines
npm run test:developers
```

## Project map

| Location                                           | Responsibility                                                        |
| -------------------------------------------------- | --------------------------------------------------------------------- |
| `src/App.tsx`, `src/pages`                         | Router, language state, independent pages                             |
| `src/components`, `src/sections`                   | Layout, wordmark, media, product preview and marketing sections       |
| `src/styles`                                       | Tailwind theme and component styles, including reduced motion         |
| `src/animation`                                    | Desktop-only GSAP, ScrollTrigger and Lenis                            |
| `src/i18n`                                         | English and French copy by subject. English starts each page load     |
| `src/data`, `src/charts`, `src/demos`              | Typed fixtures, scoring, releases and team, lazy charts and controls  |
| `public`                                           | First-party static assets, locally hosted font and licence            |
| `src/prerender.tsx`, `src/components/Metadata.tsx` | HTML, route registry, social metadata, sitemap, robots and 404        |
| `tests`                                            | Data invariants, release validation, built HTML and browser behaviour |
| `review`                                           | Review screenshots and QA notes. Excluded from the Pages artifact     |

## GitHub Pages

The [website workflow](../.github/workflows/website.yml) checks pull requests to main and pushes to main when the website or that workflow changes. Manual runs are also possible. Only main can upload or deploy the verified artifact. The deployment job alone gets Pages write and OIDC permissions.

1. Review the content checklist in the [report](review/REPORT.md). Keep the release flag off until public assets exist. Review draft privacy content before publication.
2. In **Settings → Pages → Build and deployment**, select **GitHub Actions** as the source. Allow the workflow actions and restrict the **github-pages** environment to main. Add reviewers there if desired.
3. After approval and merge, inspect **Actions → RoomSense website**. Use **Run workflow** from main if Pages settings were enabled later. The job publishes only `website/dist`. A PR does not publish a site.
4. Check [the expected site](https://stefanpenchev05.github.io/roomsense/), refresh `product/`, `technology/`, `team/` and `download/`, and test an unknown path. If rollback is needed, revert through a reviewed PR and deploy the verified revision.

The fallback URL in `src/data/site.ts` comes from the repository owner and project name. Set the Actions repository variable `WEBSITE_URL` to the full public HTTPS URL for another host or a custom domain and configure the corresponding Pages domain and DNS. Rebuild after changing it. For local builds, set `SITE_URL` for both build and preview. For example, `SITE_URL=https://example.org/ npm run build` generates root-relative assets and canonical links. Never put secrets in these values.

Vite builds the client and a temporary build-time renderer. The latter emits one index per route plus `404.html` so static hosts can refresh clean URLs without SPA rewrites or hash routing. React hydrates that markup. The fragment is free for section links. Use the asset helper and router links for new content. Add new public routes to both the route registry and router, and extend the HTML checks. Project Pages serves `robots.txt` under the project prefix. A crawler looking for the origin-level file needs that file on the account site or a dedicated domain. The sitemap can be submitted directly.

## Proposed roles and permissions

The homepage and Product page share the [role comparison](src/sections/Roles.tsx). The footer links to `product/#roles`. [Desktop preview](review/roles.webp) · [French mobile preview](review/roles-fr-mobile.webp)

Edit [the proposed permission groups](src/data/access.ts) and [the English and French explanations](src/i18n/access.ts) together. The matrix describes a proposal and grants no access. Keep operational alerts distinct from the [desktop prototype’s personal alerts](../desktop/README.md). If the proposal changes, update the expected permissions in `tests/browser.mjs` and rerun `npm run check` and `npm run test:browser`.

## Update the team

Edit `src/data/team.ts` to update the homepage and team page together. Array order controls the story and chapter numbers. Provide each verified name once. In both `profile.en` and `profile.fr`, set the verified `role`, a short `chapter` title and a `story` paragraph. The story follows a teacher looking for a quiet room for twelve. Keep the example consistent across chapters. Contributor-approved biographies (`bio` in each language) and public `github` or `linkedin` links are optional and appear on the team page.

Place approved portraits in `public/team/` as optimised square WebP thumbnails without embedded metadata. Set each member’s `portrait` to a relative path such as `team/portrait.webp`. Leave the field unset to show initials while a photo is pending. Check both pages in English and French at phone and desktop sizes.

## Publish an application release

1. Publish the actual installers as public GitHub Release assets. Check that the release and its links work while signed out. Keep binaries and credentials out of the website.
2. Edit `catalogue` in `src/data/releases.ts`. Prepend a release with a unique `version`, an ISO date (`YYYY-MM-DD`), plain-text `notes` and an `installers` array. Use the typed platform and architecture values. Each installer needs a stable public HTTPS asset URL, display size and system requirements. Provide its verified 64-character hexadecimal SHA-256 digest when available.
3. Check every asset against the release. The validator checks structure and duplicate builds, not remote availability or binary contents. Run `shasum -a 256 <file>` on macOS or `sha256sum <file>` on Linux and compare with the publisher’s digest.
4. Set `available` to true only once the release is verified. Empty releases are omitted. The first valid entry is current and the remaining versions appear in history. False immediately hides all downloads on the next build. The navigation still leads to the status page.
5. Run the checks and test each selection, file URL, notes, date, checksum and previous version in preview. Submit a PR. To replace the source later, supply the same catalogue shape during the build and keep the validation boundary.

## Content and privacy

No production telemetry is requested. Charts, alerts, scores, sensor status, user initials and teaching scenarios are illustrative. No analytics, forms, cookies or persistent preference store are added by the app. A route change can reset a demo, and a reload returns to English. The draft privacy route is unlinked and marked noindex. It remains reachable by URL. Publish approved legal copy and a terms route only after team review, then update footer links, metadata and tests.
