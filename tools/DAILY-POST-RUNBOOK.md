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

## Substack letters

Every site post gets a matching Substack letter in `content/substack/YYYY-MM-DD-slug.html`, same date and slug as the post. The build ignores this folder. A letter is not a copy of the post: it is a short personal version that sends the reader to the full post.

Front matter (an HTML comment, like posts): `title`, `subtitle`, `date`, `slug`, `post_url` (https://iamjax.me/blog/SLUG/), `kind` (daily or breaking), `cta` (business or speaker).

Body: plain HTML using only `<p>`, `<ul><li><p>`, `<a href>` and `<strong>`. 250 to 400 words. In order:
1. One or two sentences on why this matters. Vary the opener from letter to letter. No "caught my attention this week".
2. The two or three facts that matter, each with its source named in the sentence and linked. Only facts that are in the site post.
3. "My read:" her opinion.
4. "What I'd do:" two to four concrete steps.
5. "A question for you:" one question.
6. One line linking to the full post at `post_url`.
7. The call to action (below), then `<p>Jax</p>`.

Call to action: every letter has exactly one, and every one links thezaraai.com so readers can reach out.
- `business` (threats, incidents, defense, AI risk, compliance): `<p><strong>Want a second set of eyes on this in your own environment?</strong> My team at <a href="https://thezaraai.com/">TheZaraAI</a> runs secure AI assessments and builds AI agents that are safe to use. See what we do at <a href="https://thezaraai.com/">thezaraai.com</a>, or <a href="https://calendly.com/thezaraai/discovery-call">book a call with us</a>.</p>`
- `speaker` (career, veterans, women in the field, leadership, her own story): `<p><strong>Planning an event?</strong> I speak on AI security, leadership and the path into this field. <a href="https://iamjax.me/speaker/">Book me to speak</a>. If your organization needs help putting AI to work safely, reach my team at <a href="https://thezaraai.com/">thezaraai.com</a>.</p>`
The bold question may be reworded to fit the topic. The links may not change. Never promise free work, never state a price, hours or a rate.

The voice and fact rules above apply in full. Extra rules for letters: no first-person claims about things she did, saw, checked or was told unless the site post says it; no invented calls to political action; no hashtags; no em or en dashes.

Letters reach Substack from Jax's own signed-in browser on her Mac (Substack has no posting API). `content/substack/SENT.md` lists the letters already placed in Substack; only the Mac-side publisher edits it. Cloud jobs never touch Substack and never edit SENT.md.

## Weekly batch (cloud job, Sundays)

Covers the coming Monday through Sunday. For each of those seven dates:
- If `content/posts/` has no post for the date, research and write one (rules above), then its letter.
- If the post exists but `content/substack/` has no letter for it, write only the letter, from the post.
- If both exist, leave them alone.

Mix for a week of new posts: four or five news takes from the past seven days (primary sources, dated inside the window) and two or three personal-brand guides or essays aimed at the search terms in the brand list (women in AI security, veterans in cyber, AI security speaker, early career). Check the Friday Security Brief and the last 14 days of posts so nothing is covered twice. Leave Fridays' brief to its own job; the daily post on a Friday is a different topic.

Never edit, rename or delete an existing post or letter. Commit only new files under `content/posts/` and `content/substack/`. Do not commit generated output: the daily publisher builds and releases each post on its date.

## Breaking news (cloud job, weekdays)

Most days the right answer is to publish nothing. Publish only when a story from the last 24 hours clears this bar:
- a government emergency directive or joint advisory on active exploitation, or
- a confirmed breach or outage at a widely used vendor, a critical infrastructure operator, or one affecting over a million people, or
- a confirmed security failure or attack involving a major AI system or AI agent platform, or
- a primary-source disclosure that changes what a small or mid-sized organization should do this week.
And at least two reputable sources, one of them primary, confirm the facts. Rumor, vendor marketing, predictions and a story already in the queue or published do not clear the bar. No more than two breaking posts in a week (count files with `kind: breaking` dated in the last seven days).

When it clears: write one post dated today with `series: Daily Take` and a slug that does not collide, and its letter with `kind: breaking`. Say plainly what is confirmed and what is not yet known. Then build, check the feeds parse, commit the post, the letter and the generated output, and push, so it is live at once.
