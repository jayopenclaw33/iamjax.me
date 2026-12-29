# Daily posts: runbook for writers and agents

One new post goes live on iamjax.me every day. Posts are written in batches and released by date.
A person or agent working by hand opens a draft pull request and gets it reviewed. The two scheduled
cloud jobs at the end of this file (weekly batch, breaking news) commit straight to `main` with no
human review, which Jax asked for on 2026-12-08 on the condition that every fact is sourced. That
makes the fact rules below the only gate for those jobs. Accuracy beats volume, always.

The cloud jobs work in `TheZaraAI/iamjax.me`, a copy of this repo, because they cannot push to
the live one. See "How cloud work reaches the live site" at the end of this file.

## How release works

- A post is a file in `content/posts/YYYY-MM-DD-slug.html` (front matter comment, then HTML body).
- `python3 -I tools/build.py` only builds posts whose `date` is today or earlier
  (US Eastern time). A post dated in the future stays in the queue: it has no page and is not linked or listed
  anywhere on the site (its source file is still readable in the repository).
- The GitHub Actions workflow `.github/workflows/daily-publish.yml` runs the build every
  morning and commits the generated pages. Nothing else is needed to publish a queued post.
- To add to the queue by hand: write posts with future dates, open a draft PR, get them reviewed, merge. (The scheduled cloud jobs are the stated exception.)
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

Body: plain HTML using only `<p>`, `<ul><li><p>`, `<a href>` and `<strong>`. 250 to 400 words, not counting the call to action and signature. In order:
1. One or two sentences on why this matters. Vary the opener from letter to letter; do not reuse an opening phrase within the same week.
2. The two or three facts that matter, each with its source named in the sentence and linked. Only facts that are in the site post.
3. "My read:" her opinion.
4. "What I'd do:" two to four concrete steps. Omit this step if the site post gives the reader no steps; never invent one.
5. "A question for you:" one question.
6. One line linking to the full post at `post_url`.
7. The call to action (below), then `<p>Jax</p>`.

Call to action: every letter has exactly one, as the last paragraph before `<p>Jax</p>`. Front matter `cta` names which kind. Rotate them so a week of seven letters has two or three `business` or `speaker` and the rest `heart` or `share`. Jax's direction: it does not have to be the website every time; get the reader into action.
- `heart`: `<p><strong>If you learned something new, tap the heart.</strong> It tells me which of these to write more of, and it helps other people find this letter. For help putting AI to work safely, my team is at <a href="https://thezaraai.com/">thezaraai.com</a>.</p>`
- `share`: one bold question naming who should get it, then "Share this letter with them." Example: `<p><strong>Know someone a year out from leaving the service?</strong> Share this letter with them. It could save them months.</p>`
- `business` (threats, incidents, defense, AI risk, compliance): `<p><strong>Want a second set of eyes on this in your own environment?</strong> My team at <a href="https://thezaraai.com/">TheZaraAI</a> runs secure AI assessments and builds AI agents that are safe to use. See what we do at <a href="https://thezaraai.com/">thezaraai.com</a>, or <a href="https://calendly.com/thezaraai/discovery-call">book a call with us</a>.</p>`
- `speaker` (career, veterans, women in the field, leadership, her own story): `<p><strong>Planning an event?</strong> I speak on AI security, leadership and the path into this field. <a href="https://iamjax.me/speaker/">Book me to speak</a>. If your organization needs help putting AI to work safely, reach my team at <a href="https://thezaraai.com/">thezaraai.com</a>.</p>`
The bold line may be reworded to fit the topic. The links may not change, and no other links may be added to this paragraph. Never promise free work, never state a price, hours or a rate. A `share` call to action never asks the reader to contact a politician or sign anything.

The voice and fact rules above apply in full. Extra rules for letters: no first-person claims about things she did, saw, checked or was told unless the site post says it; no invented calls to political action; no hashtags; no em or en dashes. Never say she wrote or authored the Jax Act; say it is named for her and that she is a board member of the Special Operations Association of America, which has pushed for the bill (some site pages word this differently; do not copy them).

Letters reach Substack from Jax's own signed-in browser on her Mac (Substack has no posting API). `content/substack/SENT.md` lists the letters already placed in Substack; only the Mac-side publisher edits it. Cloud jobs never touch Substack and never edit SENT.md. A letter is sent or scheduled no earlier than 7:00 AM Eastern on its `date`, so its `post_url` is live when readers click. Friday Security Brief posts do not get a letter.

## Weekly batch (cloud job, Sundays)

This job commits straight to `main` of the repo it was started in (the TheZaraAI copy). Start with `git pull --rebase origin main`.

Covers the coming Monday through Sunday. A date is covered if any file in `content/posts/` other than `*-friday-security-brief.html` has that date in its filename. For each of the seven dates:
- Not covered: research and write one post (rules above), then its letter.
- Covered, but `content/substack/` has no letter with that date: write only the letter, from the post. Name it with the post's date and the `slug` in the post's front matter (a post's file name can differ from its slug).
- Post and letter both exist: leave them alone.

Mix for a week of new posts: four or five news takes from the past seven days (primary sources, dated inside the window) and two or three personal-brand guides or essays aimed at the search terms in the brand list (women in AI security, veterans in cyber, AI security speaker, early career). Put news takes on the earliest dates and guides or essays on the later ones, and write changeable facts with an "as of" date. Check the Friday Security Brief and the last 14 days of posts so nothing is covered twice. The daily post on a Friday is a different topic from the brief.

Never edit, rename or delete an existing post or letter. Before committing, validate: run `BUILD_DATE=<the batch's Sunday, YYYY-MM-DD> python3 -I tools/build.py` and check that `feed.xml` and `sitemap.xml` parse as XML. The build parses every post, so one bad file would stop the daily publisher for all posts. If either check fails, fix the new files or commit nothing. Then discard the build output: `git restore index.html feed.xml sitemap.xml llms.txt blog && git clean -fdq blog`. Check each new letter by hand against the letter rules (no dashes, allowed tags only, exactly one call to action with unchanged links). Stage the new files by name, never `git add -A`, and commit only new files under `content/posts/` and `content/substack/`. Do not commit generated output: the daily publisher builds and releases each post on its date. Push to `main`; if the push is rejected, `git pull --rebase origin main` and push again.

## Breaking news (cloud job, weekdays)

This job commits straight to `main` of the repo it was started in (the TheZaraAI copy). Most days the right answer is to publish nothing. Publish only when a story from the last 24 hours clears one of these:
- a government emergency directive or joint advisory on active exploitation, or
- a breach or outage, confirmed by the affected organization or a government agency, at a widely used vendor, a critical infrastructure operator, or one affecting over a million people, or
- a security failure or attack involving a major AI system or AI agent platform, confirmed by the vendor or a government agency, or
- a vendor or government disclosure of a vulnerability under active exploitation in a product small and mid-sized organizations commonly run, where the source tells customers to act immediately.

In every case at least two reputable sources, one of them primary, must confirm the facts. Rumor, vendor marketing, predictions, leak-site claims the victim has not confirmed, routine monthly patch releases, and a story already published or in the queue do not clear the bar. No more than two per week and one per day: count letters in `content/substack/` with `kind: breaking` and a `date` in the last seven days; if there are two, or one is dated today, stop.

When it clears: `git pull --rebase origin main`, then write one post dated today in US Eastern time (`TZ=America/New_York date +%F`) with `series: Daily Take` and a slug not used by any file in `content/posts/`, and its letter with `kind: breaking`. Say plainly what is confirmed and what is not yet known. Run `python3 -I tools/build.py` and check the feeds parse. The build output must list the new slug under `built`, not `queued`. If the build or the parse fails, push nothing. Otherwise discard the build output (`git restore index.html feed.xml sitemap.xml llms.txt blog && git clean -fdq blog`), stage the two new files by name, commit exactly the new post and the new letter, and push to `main`. Do not commit generated output: the sync refuses any commit that is not purely new post and letter files. Never edit or delete another post or letter. The post goes live once the sync has carried it to the live repo and the publisher has run, which the job cannot see; report the expected URL, `https://iamjax.me/blog/SLUG/`, and do not wait for it.

## How cloud work reaches the live site

The site is served from `jayopenclaw33/iamjax.me`. The cloud jobs (weekly batch, breaking news, Friday Security Brief) have no push access there, so they run in `TheZaraAI/iamjax.me` and push to its `main`. `tools/sync-mirror.sh` carries their work across:

- It runs on Jax's Mac every 30 minutes (LaunchAgent `com.thezaraai.iamjax-sync`, from an installed copy at `~/Library/Application Support/iamjax-sync/sync-mirror.sh`; copy the script there again after changing it). It only runs while the Mac is awake, so cloud work written overnight goes live when the Mac next wakes.
- It keeps the two repos identical. When the live repo moves (daily publisher, a merged pull request), it updates the copy. When the copy has new commits, it merges them into the live repo and then asks the daily publisher to run.
- It carries only commits that add files named `content/posts/YYYY-MM-DD-slug.html` or `content/substack/YYYY-MM-DD-slug.html`. An edit, a delete, a change under `tools/` or `.github/`, or a commit that includes build output is refused, and nothing moves until a person looks. So a cloud job must commit new post and letter files and nothing else.
- Before pushing it builds the site with the new files. If the build fails, nothing is pushed.
- It refuses merge commits too, so a cloud job always uses `git pull --rebase`, never a merge.
- The daily publisher workflow is switched off on the copy (and only runs when the repo is `jayopenclaw33/iamjax.me`), because build output committed on the copy would be refused.
- If the Mac has been asleep the copy can be behind the live site. Before choosing dates or topics, a cloud job also checks what is already published at `https://iamjax.me/feed.xml`.
- Log: `~/Library/Logs/iamjax-sync.log`. A line starting `REFUSED`, `BUILD FAILED`, `FAILED` or `QUEUE LOW` needs a person (a refusal and a low queue also show a Mac notification). A refused commit stays on the copy, so every later run refuses too. After looking, clear it by running the installed script once by hand with `DISCARD_MIRROR=1`: the live files stay exactly as they are, both repos are brought level without a force push, and anything worth keeping is added again by pull request. Tests: `tools/test-sync-mirror.sh` (run in Docker, see its first lines).

This arrangement ends when the site is served from the TheZaraAI repo.

**Queue running low.** Every time the sync job runs it also counts how many days in a row, starting tomorrow (US Eastern), have a post in the live repo. If fewer than 3 are queued it writes a `QUEUE LOW` line to the log and shows a Mac notification, at most once a day, because that usually means a writer job has failed. Set `QUEUE_MIN_DAYS` in the LaunchAgent's environment to change the 3; 0 switches the warning off. A `queue check skipped` line in the log means the count could not be made.

**Late publisher.** GitHub sometimes runs the scheduled daily publisher many hours late. Every time the sync job runs it also checks whether the post dated today is live. If the post is in the live repo, it is after 5 AM Eastern, and the page answers 404, the sync asks the publisher to run, at most once every 50 minutes. This only works while the Mac is awake.
