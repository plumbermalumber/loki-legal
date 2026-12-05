# LOKI public pages

`privacy/index.html` is LOKI's privacy policy. It is published with GitHub Pages from the public
repository `loki-privacy` (copy this file there as `index.html`). The app links to it from
Config.privacyPolicyURL, and App Store Connect needs the same URL.

Keep it in step with the Privacy & AI page in the app (LOKI/Views/InfoSheet.swift).

`verify/index.html` is the public page for checking a Certificate of Authorship. Copy it to the
same `loki-privacy` repository as `verify/index.html`, so it's served at
https://plumbermalumber.github.io/loki-privacy/verify/ (the address printed on certificates,
AuthorshipReceipt.verifyPage in LOKI/Views/Certificate.swift).
