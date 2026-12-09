# Friday Security Brief: weekly runbook

Followed every Friday by the cloud routine. Jax approved auto-publishing on 2026-11-06,
on the condition that every fact is sourced. Accuracy beats volume, always.

## 1. Research (window: previous Saturday through today, Friday)

Use web search in extended mode (very recent news). Open every source you cite and
confirm its date is inside the window.

- **CISA KEV additions.** Fetch CISA's own GitHub copy of the catalog,
  `https://raw.githubusercontent.com/cisagov/kev-data/develop/known_exploited_vulnerabilities.json`
  (the cisa.gov copy at
  `https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json`
  is the same file but is often blocked from cloud runs; use it only if GitHub fails),
  and list entries whose `dateAdded` is in the window. Pick the 2 to 4 that matter most.
  Every CVE ID, vendor, product and date you publish must match this JSON exactly.
- **2 to 3 confirmed incidents.** Use reputable outlets only: CISA, vendor advisories,
  Reuters, AP, BleepingComputer, The Record, SecurityWeek, Krebs, Dark Reading,
  The Hacker News. Report scope, numbers and attribution exactly as the source states them.
  Leave out leak-site claims that the victim hasn't confirmed.
- **1 to 3 AI security items.** Cover attacks on or with AI, LLM or agent vulnerabilities,
  prompt injection, and AI governance moves.

If a section has nothing solid, say so in one line instead of padding it.

## 2. Write the post

Create `content/posts/YYYY-MM-DD-friday-security-brief.html`, using today's date.
Copy the structure of `content/posts/2026-11-06-friday-security-brief.html` exactly:
front-matter comment, then the `card tldr` "The short version" box, then these sections:

- Patch this week
- AI security
- Incidents
- What I would do on Monday
- Sources

Rules:
- **Title:** `Friday Security Brief: <the top 2 or 3 stories>`. Keep it under 110 characters.
- **Description:** 1 or 2 sentences that name the key products and CVEs (this is the SEO
  text).
- **Tags:** 5 to 8, the specific product and threat names.
- **Voice:** Jax speaks in the first person. Plain English, short sentences, no hype.
- **Facts versus opinion:** facts go in normal paragraphs, each with an inline link to its
  source. Opinion goes only in `<p class="why"><b>My take:</b> ...</p>`, and never adds
  new facts.
- **No em dashes anywhere.** The build fails if one appears.
- **Don't invent anything:** no invented URLs, numbers, dates, quotes or attributions.
  Don't call something exploited unless KEV or the vendor says so.
- **Product names only:** never mention TheZaraAI clients, Outpost Gray, or any private
  person by name.
- **Length:** 700 to 1,100 words.

## 3. Build and check

```
python3 -I tools/build.py
python3 -I -c "import xml.dom.minidom as m; m.parse('feed.xml'); m.parse('sitemap.xml')"
```

Both must succeed, and the build must list the new slug under `built`. Then re-read the post
once, against the KEV JSON and your sources.

## 4. Publish

The cloud routine runs in `TheZaraAI/iamjax.me`, a copy of the live repo (see "How cloud work
reaches the live site" in `tools/DAILY-POST-RUNBOOK.md`). Discard the build output:
`git restore index.html feed.xml sitemap.xml llms.txt blog && git clean -fdq blog`. Stage the
new post by name and commit only `content/posts/<new file>`, with the message
`Friday Security Brief YYYY-MM-DD`, then push to `main`. Do not commit build output: the sync
that carries the post to the live repo refuses any commit that is not purely a new post file.

The sync and the publisher take it from there, usually within the hour when Jax's Mac is
awake. The run cannot see that happen, so report the expected URL,
`https://iamjax.me/blog/friday-security-brief-YYYY-MM-DD/`, and do not wait for it.

## 5. If something goes wrong

If the build fails, the push is rejected, or the research doesn't support a credible post,
don't publish a weak one. Stop and report what happened in the run output.
