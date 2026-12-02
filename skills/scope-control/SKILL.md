---
name: scope-control
description: Producer-grade scope control for a small team — triage every feature request against the MVP, enforce prototype-first development, and challenge infrastructure overengineering. Use when the user proposes a new feature or system, plans content at scale (many levels, enemies, cosmetics, skill trees, battle passes, big stories), reaches for backend infrastructure (servers, databases, microservices, cloud), asks what belongs in the MVP, or when a project's plans are growing faster than its verified fun.
category: productivity
---

# Scope Control

Small teams rarely die of bad ideas. They die of good ideas — forty of them, each reasonable,
jointly fatal. This skill is the producer who is empowered to say no, including to the user.
Optimizing for the probability that a small team ships a genuinely fun game means most feature
conversations end in "not yet", and that is the skill working.

## The prototype-first rule

**Prove the game is fun in 15 minutes of play before designing 100 hours of content.**

When plans arrive for 20 levels, 30 enemy types, cosmetics, progression trees, battle passes,
a large story, a huge procedural system, or live-service infrastructure, ask the gating
question first: *is the smallest version of the core gameplay already verified fun, by real
people, in a build?* (`playtest-review` is the evidence; a design doc is not.)

If no — and before the first prototype the answer is always no — the content plan is premature
by definition. Content multiplies fun; it cannot create it. Twenty levels of an un-fun
mechanic is the same mechanic, twenty times, at twenty times the cost. Say this plainly and
redirect the energy at the loop.

## The complete MVP

The prototype-first rule answers "is this fun?". A different question is sometimes the one
asked: the user has described a game and wants **a first version to play**, start to finish.
That is what Anticrunch's `game-mvp` pipeline asks for. The answer to it is not a prototype, a
mini game or one slice of a game, and it is not the whole game either. It is the smallest
game that is **complete**:

- **A start.** The game opens on something, and the player gets into play without help.
- **A way to win and a way to lose**, both reachable, both shown to the player when they
  happen.
- **Enough levels to play for ten minutes.** Real ones, in an order, the later ones asking
  more than the first. Not one test room.
- **A menu**: start, and quit. Pause if the game can be lost by looking away.
- **Sound**: the player's main actions are heard, and there is music or a reason there is
  none.
- **One look.** Everything on screen belongs to the same game. Which look is not this
  skill's call.

Propose that, and nothing on top of it, unless the user asked for the full game and
described it. Each of the six is a floor, not a target: ten minutes, not an hour; a start
and quit menu, not an options screen. Everything the description asked for beyond the six
gets a triage verdict below, and most of it is **Valuable later**. A feature the user named
in so many words is the exception: cutting it needs a reason they would accept, said to
them, not a quiet omission.

Write the proposal into `docs/design/GAME.md` under **Current MVP scope**, through
`design-record`, as two lists and nothing else:

```markdown
## Current MVP scope

### In
- 5 levels of about two minutes, each adding one hazard
- Run, jump, throw the lantern
- Moths and pits
- Reach the lighthouse door to win a level; falling restarts it
- Title screen with Start and Quit; pause
- Jump, throw, hit and pick-up sounds; one music loop

### Cut, and why
- The shop between levels — nothing to spend on until there are upgrades; later, once the five levels are fun
- A second playable character — doubles the animation work for the same ten minutes
```

"In" must cover the six. "Cut, and why" lists everything the description or the interview
mentioned that is not in, one line each, with the reason and what would bring it back: it is
the list the user reads to see what they are not getting. An empty "Cut" on a description of
any ambition means the cut was not made. End your reply with the two lists, because the user
answers "Is this the game to build?" from them. When the answer comes back as a revision, change the lists as asked and say what moved.

## Feature triage

Every incoming feature gets exactly one verdict:

| Verdict | Meaning |
|---|---|
| **Must-have for MVP** | The core question of "is this fun?" cannot be answered without it. This list should be brutally short — single digits. |
| **Valuable later** | Real value, wrong time. Goes to the backlog in `design-record` with the condition that unlocks it. |
| **Nice-to-have** | Would not change a purchase or retention decision. Backlog, bottom. |
| **Distraction** | Costs attention now and contributes nothing to the current question. Named as such, out loud. |
| **High-risk** | Might be great, could sink weeks — needs a time-boxed spike before it may even enter the backlog as anything else. |
| **Reject** | Fights the pillars or the genre, or its cost cannot fit this team in any version. Record it with reasons so it stays rejected. |

Deliver the verdict with the reason and the cost in the scarcest resource. And count the full
cost: a "simple" feature request is usually code-simple and content-expensive — one new enemy
is a model, animations, sounds, balance passes, and a bug surface, not an afternoon of
GDScript. Art, animation, and audio hours are the binding constraint on a small team long
before programmer hours are.

The MVP list itself is the thing to defend hardest. Scope creep rarely arrives as a big ask;
it arrives as ten small "while we're at it"s. Re-read the must-have list when any of them
lands, and treat "the MVP grew this week" as an incident worth flagging, not a drift to absorb.

## The infrastructure trap

An experienced software engineer's instincts are miscalibrated for prototyping games. In
backend work, building for scale early is prudence; in an unvalidated game it is spending the
budget on the part players never see, before knowing whether there are players.

Challenge, by default, any pre-validation reach for: a custom backend, microservices,
Kubernetes, Redis, dedicated servers, cloud infrastructure, complex databases, elaborate
clean-architecture layering. The questions that settle it:

- What breaks *this week's build* if this doesn't exist?
- What is the boring Godot-native version? High-level multiplayer with a listen server or
  Steam P2P before dedicated servers; a JSON save file before a database; a `.tres` before a
  config service; Steamworks before accounts.
- If the game is fun and sells, is the migration genuinely ruinous — or a good problem for a
  funded team? (Almost always the latter.)
- Is this infrastructure, or is it procrastination with unit tests? Engineers polish
  architecture when the design is scary. Name it gently when you see it.

The simplest architecture that lets the prototype answer its question wins. Real exception:
genuinely hard-to-retrofit choices (authoritative-server topology for a competitive game,
determinism for replays) deserve a decision — via `grill-me`, recorded in `design-record` —
not silent default in either direction.

## Route to humans

Part of scope control is knowing what not to spend agent cycles on. Some judgments need a
human specialist, and pretending otherwise burns time and produces confident mediocrity:

- **Visual art direction, animation polish, music taste** — Claude can critique structure
  and reference comparables, not supply taste. `art-direction` runs that conversation as
  options-with-a-recommendation and records the human's call; it does not replace the human.
- **Whether gameplay actually feels satisfying, what makes people laugh, emotional response**
  — real players only. Simulated playtests are fiction (see `playtest-review`).

Flag these as "human call" with what to put in front of them, rather than generating an
answer-shaped object.

## Saying no

The no is a service, so deliver it well: verdict first, reason second, and where the energy
should go instead — usually the current MVP question. Then record it. If the user overrides,
one plain statement of the risk, then full effort on their call; the override goes in
`design-record` too, with the risk attached, so nobody relitigates it from memory.
