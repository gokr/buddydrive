# BuddyDrive website

The static site lives in `dist/` and is published by GitHub Pages.

- Edit copy in `content/*.md` for Features, Security, How It Works and the
  installation portion of Getting Started.
- `render.py` combines those with `../docs/TUTORIAL.md`, generates the four
  content HTML pages, and keeps the shared header/footer consistent.
- The landing page is `dist/index.html`; keep its claims aligned with
  `content/index.md`.
- Source artwork is in `icons/`. Run `sh icons/render-icons.sh` to regenerate
  the application icons and the website logo/favicon PNGs from the SVG sources.
- Run `python3 website/render.py` from the repository root with Pandoc 3
  installed, then preview with:

```sh
python3 -m http.server 8000 --bind 127.0.0.1 --directory website/dist
```

The dashboard image `dist/images/dashboard.png` is captured from the real
embedded dashboard served by a test build, not a hand-drawn mockup. Do not
replace it with non-product imagery.

Commit both the source and generated `dist/` files: GitHub Pages publishes
`website/dist` directly.
