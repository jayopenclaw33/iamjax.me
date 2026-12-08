# Daily posts: runbook for writers and agents

One new post goes live on iamjax.me every day. Posts are written in batches, reviewed
before merge, and released by date. Accuracy beats volume, always.

## How release works

- A post is a file in `content/posts/YYYY-MM-DD-slug.html` (front matter comment, then HTML body).
- `python3 -I tools/build.py` only builds posts whose `date` is today or earlier
  (US Eastern time). A post dated in the future stays in the queue: it has no page and is not linked or listed
  anywhere on the site (its source file is still readable in the repository).
- The GitHub Actions workflow `.github/workflows/daily-publish.yml` runs the build every
  morning and commits the generated pages. Nothing else is needed to publish a queued post.
- To add to the queue: write posts with future dates, open a draft PR, get them reviewed, merge.
- Keep at least 5 days of posts in the queue.
- Never edit files under `blog/` or the block between the BRIEFS markers in `index.html` by hand:
  the daily build rewrites them. Fix the source in `content/posts/` instead.
- To unpublish a post, delete its source file (or move its date into the future) through a
  reviewed pull request. The next build removes its page.

## Voice: this is Jax, not a brand

Jax Scott writes the way she talks on LinkedIn: direct, warm, a little blunt, first person.

- Open with the news or the point. No warm-up paragraph.
- Short paragraphs. One idea each. Plain words a business owner understands.
- Say what happened, then what it means, then what to do. "This is what you need to know."
- Have an opinion and own it ("I'm more concerned about what they could change").
- Themes she returns to: visibility into what your systems and AI agents are doing,
  legacy infrastructure, attackers moving at AI speed, basics done well, community,
  early-career people, women veterans.
- End with one real question to the reader, or one clear next step. Not both.
- Banned: "in today's rapidly evolving landscape", "delve", "leverage", "game-changer",
  "it's not X, it's Y" constructions, rhetorical triples, "let's dive in", hype, emoji,
  hashtags, and any em dash or en dash (the build fails on em dashes).

## Facts: the hard rules

- Every outside fact (number, date, quote, name, CVE, law, product behavior) links to the
  primary source, and you opened that source and confirmed it says so, on that date.
- If you cannot confirm it, leave it out. Never invent facts, URLs, numbers, quotes or cases.
- Facts about Jax come only from `index.html`, `speaker/index.html` and
  `women-in-ai-security/index.html`. Do not invent personal stories, memories, clients,
  awards or rankings. She has no "woman of the year" type award; only the 2 Cyber Chicks
  podcast is award-winning.
- Do not change "Special Operations" or other service wording used on the site.
- Opinion is fine and wanted, but write it as opinion ("I think", "my take").
- Never name TheZaraAI clients, Outpost Gray, or private individuals.

## Built to be quoted by AI assistants (GEO)

- First 2 to 3 sentences answer the title's question in full. An assistant should be
  able to quote them alone.
- Use a question people actually ask as an `<h2>` at least once, answered right under it.
- Include at least one sourced statistic or dated fact, and one short list or table.
- Start the body with `<section class="card tldr">` holding 3 or 4 bullets.
- 450 to 800 words. One topic. No padding.
- Close with a `<h2>Sources</h2>` list of every link used.
- Link to one related page on iamjax.me and, where it fits, one on thezaraai.com.

## Front matter

```
<!--
title: under 60 characters where possible
description: 140 to 160 characters, plain, no clickbait
date: YYYY-MM-DD
slug: short-kebab-case
series: Daily Take | Guide | Essay
tags: comma, separated
-->
```
