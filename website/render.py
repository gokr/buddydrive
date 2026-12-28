from pathlib import Path
import html
import subprocess

root = Path(__file__).resolve().parent

PAGES = {
    'docs': 'Getting Started',
    'features': 'Features',
    'security': 'Security',
    'how-it-works': 'How It Works',
    'about': 'About',
}

DESCRIPTIONS = {
    'docs': 'BuddyDrive 0.2.0 installation, CLI tutorial, verified backup walkthrough and one-computer recovery drill.',
    'features': 'Encrypted backup, incremental sync, recovery, restore verification, per-buddy schedules and practical limits of BuddyDrive 0.2.0.',
    'security': 'What BuddyDrive protects today: encrypted backup, transport security, recovery secrets and the current threat model.',
    'how-it-works': 'How BuddyDrive connects peers, stores encrypted files, detects changes and restores a replacement machine.',
    'about': 'The story behind BuddyDrive and Jonas Öhrn.',
}

NAV = '''    <a class="skip-link" href="#main">Skip to content</a>
    <nav class="navbar">
        <div class="container">
            <a href="index.html" class="logo" aria-label="BuddyDrive home">
                <img src="images/logo.svg" alt="" class="logo-mark" width="40" height="40">
                <span class="logo-text">Buddy<em>Drive</em></span>
            </a>
            <button class="nav-toggle" aria-label="Toggle navigation" aria-expanded="false">
                <span></span><span></span><span></span>
            </button>
            <ul class="nav-menu">
                <li><a href="features.html">Features</a></li>
                <li><a href="security.html">Security</a></li>
                <li><a href="how-it-works.html">How It Works</a></li>
                <li><a href="docs.html">Docs</a></li>
                <li><a href="about.html">About</a></li>
                <li><a href="https://github.com/gokr/buddydrive/releases" class="nav-cta">Releases</a></li>
            </ul>
        </div>
    </nav>'''

FOOTER = '''    <footer class="footer">
        <div class="container">
            <div class="footer-grid">
                <div class="footer-brand">
                    <a href="index.html" class="logo">
                        <img src="images/logo.svg" alt="" class="logo-mark" width="40" height="40">
                        <span class="logo-text">Buddy<em>Drive</em></span>
                    </a>
                    <p>Encrypted backup with someone you trust. No accounts, no subscription, no readable copy on someone else's cloud.</p>
                </div>
                <div class="footer-column">
                    <h4>Project</h4>
                    <ul>
                        <li><a href="https://github.com/gokr/buddydrive">Source code</a></li>
                        <li><a href="https://github.com/gokr/buddydrive/releases">Releases</a></li>
                        <li><a href="https://github.com/gokr/buddydrive/blob/master/CHANGELOG.md">Changelog</a></li>
                        <li><a href="https://github.com/gokr/buddydrive/issues">Issues</a></li>
                    </ul>
                </div>
                <div class="footer-column">
                    <h4>Guides</h4>
                    <ul>
                        <li><a href="docs.html">Getting started</a></li>
                        <li><a href="docs.html#one-computer-recovery-drill">Recovery drill</a></li>
                        <li><a href="features.html">Features</a></li>
                        <li><a href="how-it-works.html">How it works</a></li>
                        <li><a href="about.html">About</a></li>
                    </ul>
                </div>
                <div class="footer-column">
                    <h4>Reference</h4>
                    <ul>
                        <li><a href="https://github.com/gokr/buddydrive/blob/master/docs/MANUAL.md">Manual</a></li>
                        <li><a href="security.html">Security notes</a></li>
                        <li><a href="https://github.com/gokr/buddydrive/blob/master/docs/PLAN.md">Development plan</a></li>
                        <li><a href="LICENSE.txt">MIT License</a></li>
                    </ul>
                </div>
            </div>
            <div class="footer-bottom">
                <span>BuddyDrive 0.2.0 · MIT License</span>
                <span>Direct connections use Noise. Relay traffic carries folder-level encryption; the relay adds no transport encryption.</span>
            </div>
        </div>
    </footer>
    <script src="script.js"></script>'''

shell = '''<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{title} - BuddyDrive</title>
    <meta name="description" content="{description}">
    <meta name="theme-color" content="#071a2b">
    <link rel="stylesheet" href="styles.css">
    <link rel="icon" href="images/favicon.png" type="image/png">
    <link rel="icon" href="images/logo.svg" type="image/svg+xml">
    <link rel="apple-touch-icon" href="images/apple-touch-icon.png">
</head>
<body>
{nav}
    <header class="page-header">
        <div class="container">
            <p class="eyebrow">BuddyDrive 0.2.0</p>
            <h1>{title}</h1>
            <p>{subtitle}</p>
        </div>
    </header>
    <main class="content-page" id="main">
{body}
    </main>
{footer}
</body>
</html>
'''

SUBTITLES = {
    'docs': 'Install, pair, back up, and test a real restore on a disposable replacement.',
    'features': 'Encrypted backup, incremental sync, and a restore path built for real machines.',
    'security': 'What is protected today, and what still depends on trusting your buddy.',
    'how-it-works': 'Encrypted backup, peer discovery, relay fallback, and recovery.',
    'about': 'The idea, the friendship, and a finished project.',
}

for name, title in PAGES.items():
    source = (root / 'content' / (name + '.md')).read_text()
    if name == 'docs':
        tutorial = (root.parent / 'docs/TUTORIAL.md').read_text().split('\n', 1)[1]
        tutorial = tutorial.replace('MANUAL.md#installation',
            'https://github.com/gokr/buddydrive/blob/master/docs/MANUAL.md#installation')
        source += '\n' + tutorial
    body = subprocess.check_output(
        ['pandoc', '-f', 'markdown', '-t', 'html5', '--no-highlight', '--wrap=none'],
        text=True, input=source).strip()
    page = shell.format(
        title=html.escape(title),
        description=html.escape(DESCRIPTIONS[name]),
        subtitle=html.escape(SUBTITLES[name]),
        nav=NAV,
        body=body,
        footer=FOOTER,
    )
    (root / 'dist' / (name + '.html')).write_text(page)
