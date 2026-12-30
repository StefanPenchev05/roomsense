# Follow a measurement

The homepage tracks a 22.4 °C sample from Lab 204 at 10 am. [Original section](measurement/original.webp) · [Final WebKit chart](ranking.webp) · [French phone view](measurement/mobile-fr.webp) · [French compact desktop](measurement/tablet-fr.webp)

## Why the priorities ring covered the controls

The old SVG was a grid item with a viewBox, an aspect ratio and no explicit dimensions. At 1728 × 1094 on commit `01d7647`, WebKit gave it the full 557 px width of the preferences panel even though the first track was 32%. Its painted area crossed the sliders. Chromium resolved the same SVG to 178 px. Removing the entrance and ranking transforms did not change the oversized box. Giving the SVG a definite width corrected it in WebKit.

| WebKit before                                                                                         | WebKit after                                                                                 |
| ----------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| [![Ring covering labels and sliders](measurement/webkit-before.webp)](measurement/webkit-before.webp) | [![Separate ring and sliders](measurement/webkit-after.webp)](measurement/webkit-after.webp) |

[Ranking](../src/demos/Ranking.tsx) now places the SVG inside a square HTML grid item. [The grid](../src/styles/demos.css) limits the desktop track to 140–200 px. The SVG fills the square, the slider track can shrink, and the ring stacks above the inputs on phones. Both engines now show a 178 px ring with a 48 px gap at the reproduction size. The centre shows the sum of the unrounded weights, while each label rounds independently. The [mobile layout](measurement/ranking-fr.webp) keeps all four labels and percentages visible.

The existing [demo model](../src/data/demo.ts) still filters ineligible rooms before weighting them. Raising noise to 10 moves Studio to first place. Reset restores Lab 204. Neither action changes exclusions.

## Eight stages

[![All eight chapters in order](measurement/story.webp)](measurement/story.webp)

| Stage                                         | What the illustration shows                                                                                                       |
| --------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| [01 Sensors](measurement/01-sensors.webp)     | A classroom gives way to a conceptual sensor and a pulse marks the sample.                                                        |
| [02 Arduino](measurement/02-arduino.webp)     | Circuit traces lead to a short JSON excerpt with device and message IDs.                                                          |
| [03 HTTPS](measurement/03-https.webp)         | The board sends the sample to a proposed Rust gateway over an encrypted channel.                                                  |
| [04 Rust](measurement/04-rust.webp)           | Device authentication, format validation and HTTP acceptance leave persistence pending.                                           |
| [05 Internal MQTT](measurement/05-mqtt.webp)  | Mosquitto accepts the gateway message and routes it to the ingestion worker. Broker receipt is separate from storage.             |
| [06 PostgreSQL](measurement/06-database.webp) | A committed reading becomes a point in the history chart. The device and message ID pair prevents duplicate samples.              |
| [07 Decision](measurement/07-ranking.webp)    | Mandatory checks precede the four weighted comfort criteria. Rankings use the same illustrative defaults as the interactive demo. |
| [08 Flutter](measurement/08-desktop.webp)     | The existing product preview shows the reading alongside humidity, CO₂, noise and the best eligible match.                        |

The [engineering plan](../../docs/architecture.md) describes MQTT or USB serial from the board. The HTTPS ingress shown here remains a proposal. See the [telemetry contract](../../docs/contracts.md) for message fields and uniqueness, and the [desktop integration review](../../desktop/INTEGRATION.md) for simulation status. The website has no telemetry connection.

## Navigation and verification

- The [animation module](../src/animation/telemetry.ts) uses a reversible [GSAP timeline](https://gsap.com/docs/v3/GSAP/Timeline/) and [ScrollTrigger](https://gsap.com/docs/v3/Plugins/ScrollTrigger/). The 388 svh section sticks below the header when the viewport is at least 900 × 660 and the content fits. Only chapter changes enter React state. Selecting a step holds its view. [**Follow scroll**](telemetry.webp) rejoins the current scroll position. [matchMedia](https://gsap.com/docs/v3/GSAP/gsap.matchMedia%28%29/) handles teardown.
- On narrow or short screens and with reduced motion, choose steps directly. The detailed technology page retains its explanations. A text list remains available without JavaScript. The inert artwork stays out of the tab order. English and French captions carry the explanation.
- The recording caught completed layers flashing before their first animation and the classroom disappearing too early. The timeline now prepares those layers before playback. Compact desktop and phone crops were adjusted to keep the simulated app and its caption apart.
- [Browser checks](../tests/engines.mjs) passed on Playwright WebKit 27.2 and Chromium 161. They measure rendered overlap and layout width separately, exercise each slider, open both disclosures, resize and switch languages. The [journey checks](../tests/measurement.mjs) inspect the actual art, labels and buttons through forward and reverse scrolling, rapid manual changes, keyboard selection, resume and reduced motion. The resize checks span 375 to 1920 px. The WebKit run does not cover the Safari app or physical iOS devices.
- `npm run check`, `npm run test:browser` and `npm run test:engines` passed. Five model and configuration tests and seven static output tests passed. Axe found no violations on seven English routes in desktop reduced-motion mode. Local Lighthouse 13.9.1 mobile scored 100 in all four categories with LCP 0.9 s and CLS 0. Field performance and assistive technology still need separate evaluation.
- The desktop scroll module is about 54 kB gzipped and loads on eligible displays. A [concept render](ART.md#sensorwebp) supplies two lazy WebP sizes. Existing classroom, board and dashboard assets provide the other scenes. Review captures stay outside the deployed bundle.

The [skills and design review](CINEMA.md#skills-and-visual-references) documents available capabilities. This pass used frontend-design and ui-ux-pro-max for layout and composition, build-web-data-visualization for the path and chart sequences, imagegen for the sensor, react-best-practices for state boundaries, and frontend-testing-debugging and Playwright for diagnosis and recording. The commit-push workflow kept the layout fix, sequence and checks independently reviewable. Browser animation work followed the GSAP references above. No video runtime or 3D dependency was added.
