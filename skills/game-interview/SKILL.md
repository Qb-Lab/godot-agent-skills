---
name: game-interview
description: Turn a short description of a 2D game into a design that can be built, by asking the user only what the description left open — camera, controls, what the player does, enemies and hazards, how to win and lose, how many levels, progression, mood, music — one question at a time, each with options and a recommended answer, at most twelve, then writing it all into docs/design/GAME.md. Use when the user describes a game and wants it built, says "make me a game about", "build this game", "interview me about my game" or "ask me what you need to know"; when an Anticrunch pipeline's interview step starts; or when a build is about to begin from a brief that leaves the camera, the controls or the win condition unsaid.
category: design
---

# Game Interview

A two-sentence description of a game leaves most of the game undecided. Somebody decides the
camera, the controls and how the player loses, and if nobody asks, the builder decides
silently and the user meets those decisions for the first time in the finished build, where
changing them costs hours. This skill moves those decisions to the front, where each one
costs a click.

It is the opposite of a design questionnaire. The user described a game because they want a
game, not a meeting: ask what you cannot settle yourself, recommend an answer every time, and
stop. A good interview is short, and an interview of zero questions is a good interview when
the description already said everything.

This skill settles **what the game is**. It does not judge whether it should be built
(`concept-eval`), how big the first version is (`scope-control` does that next), or how it
looks (`art-direction`). Do not ask about any of those here.

## What a buildable 2D game needs settled

These nine things. A builder cannot start without each of them, and each one changes what
gets built:

| | What must be known | Typical answers |
|---|---|---|
| **Camera** | The view the game is played from | Side view, top-down, a single fixed screen |
| **Controls** | The input device, and how movement works | Keyboard, keyboard and mouse, gamepad; free movement, grid steps, point and click |
| **Verbs** | The two to four things the player does, most of the time | Run and jump; move and shoot; push blocks; place and upgrade |
| **Enemies and hazards** | What opposes the player | Patrolling enemies, pits and spikes, a timer, the puzzle itself, nothing |
| **Win and lose** | What ends a level well, what ends it badly, and what losing costs | Reach the exit; collect everything; survive; lives, a restart of the level, no fail state |
| **Levels** | How many, and about how long one takes | Five levels of two minutes; one endless run; twelve single-screen puzzles |
| **Progression** | What changes from the first level to the last | New hazards, a new ability, only harder layouts, upgrades bought between levels |
| **Mood** | The feeling in a few words | Cosy, tense, silly, lonely, frantic |
| **Music** | The kind of music, and whether there is any | Calm loops, driving chiptune, ambient only, none |

Genre is not on the list on purpose: camera plus verbs plus win-and-lose *is* the genre, and
asking for a genre label gets a word, not a decision.

## Step 1 — read before asking

Read, in this order:

1. **The brief**: what the user wrote. In an Anticrunch run it is under "What the user asked for".
2. **`docs/design/GAME.md` and `docs/design/DECISIONS.md`**, if they exist: a project that
   already has a record is not interviewed from the start. Ask only about what the record and
   the brief together still leave open.
3. **Answers already given.** A session that takes this step over from an earlier one is
   handed the user's earlier answers in its context. Those questions are closed: never ask
   one of them again.

Then go down the nine rows and put each in one of three states:

- **Said.** The brief states it. "A top-down game" settles the camera.
- **Follows.** The brief does not state it, but only one answer fits what it does state. A
  platformer is played from the side. A game "about dodging traffic" has hazards and they are
  cars. Record what follows as yours to have inferred, and do not ask. When two answers fit,
  it does not follow: ask.
- **Open.** Everything else. These are your questions.

Be honest about "follows". The pull is to call everything open, because asking feels
careful. Twelve questions to a user who wrote two clear sentences is not care, it is the
questionnaire this skill exists to prevent.

## Step 2 — ask, one question at a time

**How to ask.** In an Anticrunch step that may ask, the session has the tool `ask_user` (it is called
as `mcp__anticrunch__ask_user`). Every question goes through it, one question per call, and you
wait for the answer before the next. Never put a question in plain text there, and never ask
several at once: the user answers on a card with buttons, and a paragraph of five questions
has no buttons. Outside Anticrunch, where that tool does not exist, ask in plain text in the same
shape, still one at a time.

**The shape of a question.**

- `question`: the question in one plain sentence, then one line of why you recommend what you
  recommend. "Which view is the game played from? Side view is the usual one for running and
  jumping, and the easiest to make read well."
- `options`: two to four concrete answers that exclude each other, in the user's words where
  the brief has any. Not "Option A". Short enough for a button: under 25 characters where
  you can.
- `recommended`: one of the options, written exactly as in `options`. Always set it. A
  question without a recommendation hands the user your job.
- `kind`: leave it out for a choice of one. `multiple` when several can hold at once (which
  hazards). `text`, with no options, only for something no list can hold: a name, a
  setting. Prefer a choice: it is one click, and a text field is homework.

**Let the user hand a choice back.** When an answer plausibly does not matter to this user,
add a last option `You decide`. If they pick it, take your recommended answer and record it
as decided by you. Do not add it to a question whose answers lead to different games.

**Order.** Ask what the other answers depend on first: camera, then verbs, then win and lose.
Each answer may close later questions (a game with no enemies has no question about them) or
change their options, so decide the next question after each answer, not all of them up
front.

**The limit is twelve, and the target is far below it.** Three to eight questions is a normal
interview for a two-sentence brief. If you reach twelve with rows still open, settle the rest
yourself with the answer you would have recommended, and record each as decided by you.

**When everything is said or follows**, ask nothing, or ask one closing question that states
the game in three lines and offers `Yes, build this` (recommended) and `Something is off`. If
the user picks the second, ask what, as a `text` question, and take it from there.

**What not to ask.** The engine and anything technical. The art style, the palette, pixel or
painted: `art-direction` shows pictures for that, and a question in words is the worse tool.
How much of it to build first: `scope-control` proposes that next. Whether it will sell.
Names of things, unless the brief turns on one.

**A brief that is not a 2D game.** This pipeline builds 2D games. If the brief plainly wants
3D, ask one question before any other: build it as a 2D game (say which view you would use
and why), or stop. Record the answer. Do not quietly turn someone's 3D idea into a
platformer.

## Step 3 — write it down

Write `docs/design/GAME.md` in `design-record`'s format (load that skill for the format; do
not invent another). The interview fills these parts:

- **Vision**: the game in a sentence and the experience it is for, from the brief, in the
  user's words where they gave any.
- **Pillars**: two to four, drawn from what the user stressed. If the brief gives no basis
  for a pillar, write two and say they are provisional.
- **The game, as agreed**: a section this skill owns, one line for each of the nine rows, in
  the table's order, each saying where the answer came from:

  ```markdown
  ## The game, as agreed
  - **Camera**: side view, the screen follows the player — said in the brief
  - **Controls**: keyboard; left and right, jump — follows from the brief
  - **Verbs**: run, jump, throw the lantern — the user chose (asked: "What does the player do besides running and jumping?")
  - **Enemies and hazards**: moths that drift toward light; pits — the user chose
  - **Win and lose**: reach the lighthouse door; falling restarts the level, no lives — the user chose
  - **Levels**: 5, about two minutes each — decided by the interviewer (the user said "You decide")
  - **Progression**: each level adds one hazard — decided by the interviewer
  - **Mood**: quiet, a little lonely — said in the brief
  - **Music**: slow ambient loops — the user chose
  ```

  Every answer the user gave must be on one of these lines, in their words. This section is
  what the later steps build from; an answer that is only in the chat is lost with the
  session.
- **Open questions**: anything the user raised that the nine rows do not hold.

Leave **Current MVP scope**, **Rejected ideas** and **Backlog** for `scope-control`.

Then add one entry to `docs/design/DECISIONS.md`, not nine: "The game as interviewed", with
the date, the nine lines in short, and under Evidence which were the user's choices and which
were yours. The single calls are cheap to revisit and do not each earn an entry.

Finish with `session-handoff`: `HANDOFF.md` says the interview is done, where the record is,
and that scope comes next.

## Step 4 — say what was settled

End with a short reply the user can check at a glance: the nine lines, the ones you decided
yourself marked as such, and one sentence saying they can change any of them at the next
step. No recap of the conversation.

## Failure modes

- **Asking what the brief said.** The user wrote "top-down" and is asked for the camera. Read
  again before each question.
- **Asking everything at once.** A wall of text with nine questions. The tool takes one.
- **Options that do not exclude each other**, or that only differ in wording. Each option is
  a different game, or it is not an option.
- **No recommendation**, or a recommendation with no reason. The reason is what lets a user
  who does not know the craft disagree with you usefully.
- **Design by interview.** Inventing features to have something to ask about ("should there
  be a crafting system?"). Ask about what the nine rows need; the brief decides what is in
  the game, and `scope-control` what is in the first version.
- **Answers left in the chat.** The step is done when `GAME.md` holds every answer, not when
  the last question is answered.
