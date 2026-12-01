---
name: result-brief
description: Report completed code changes as a self-contained HTML page opened in the browser, with planned intent versus applied changes (including unplanned changes), before/after SVG diagrams checked by the reviewer, verification and review results, and a user checklist. Use when the user or project requests a result brief, work report or review handoff after implementation. Not for planning proposed work or performing code review itself.
---

# Result Brief

Show what was actually done, as one self-contained HTML file styled by `assets/brief.css`. The diagrams explain the change to the developer; they are the most important part. Use the user's language. Report only changes made and checks run; mark anything not run as `미실행`.

## Order

1. After implementation and before review, draw the diagrams (section 2) and save each as an `.svg` file in a temporary directory outside the repository, using the `dg` classes listed under Output. These files are review inputs, not viewable on their own: their colors come from `brief.css` once inlined.
2. Review with a model other than the implementer, without asking, in one read-only call covering code and diagrams (T3 Code `delegate_task`, otherwise `agy --mode plan --sandbox --model gemini-4-neon --effort xhigh --add-dir <svg-dir> -p "<instructions>"`; headless agy refuses files outside the workspace, so `--add-dir` is required for the SVGs; a `delegate_task` reviewer whose file tool refuses that directory reads the SVGs with `cat`). The instructions forbid editing files, name the SVG files and the base revision and ask, per node and edge, whether it matches the code at its `data-ref` (OK or wrong, with the reason), and what the diagram is missing.
3. Do not change code for review findings; they go into the brief for the developer. Fix diagram errors the reviewer found, and mark each fixed diagram `리뷰 지적으로 수정`.
4. Write the brief, open it and stop. Wait for the developer's feedback before acting on any finding.

## Sections

0. **결론**: one line on the outcome, plus remaining risks.
1. **의도 → 적용**: one row per item of the issue or planning document (linked); without one, use the user's request. Status `적용 / 부분 적용 / 미적용 / 변경됨` and where it landed. Then **기획에 없던 변경**: every change no item explains, with its reason, or `없음`.
2. **Before / After 다이어그램**: hand-drawn SVG files. Draw before from the base revision's code and after from the final code, never from the plan. Use the same layout in both and mark changed nodes and edges with color and a text label. Every node and edge carries `data-ref="path:line"`. Choose the form by what changed: call order or interaction between components → sequence; state transitions → state; type, module or dependency relations → structure; branches or processing steps → flow. If structure and behavior did not change, write `다이어그램 없음: <reason>`. Show the reviewer's verdict under each diagram.
3. **검증 / 리뷰**: commands run and their results, then the reviewer (model) and its findings verbatim, each marked `결정 대기`, with the agent's opinion labeled as such.
4. **사용자 체크리스트**: only what the agent could not verify, such as real devices, UX judgment, external services or real data. Do not repeat checks that already passed. `없음` if nothing remains.

## Output

Write `brief.html` in the same temporary directory as the SVGs. Start with `<!doctype html>`, `<html lang>`, `<meta charset="utf-8">` and `<meta name="viewport" content="width=device-width,initial-scale=1">`. Copy `assets/brief.css` verbatim into one `<style>` in `<head>`; add no other CSS, scripts or external resources. Inside `<main>`, one `<section>` per section in order; the header and section 0 share the first `<section>`, which starts with the `<h1>` and has no `<h2>`, and every later `<section>` starts with an `<h2>`. Inline each SVG (not an `<img>`) so it follows the light and dark theme.

| Section | Markup |
|---|---|
| Header, 0 | one `<section>`, no `<h2>`: `<h1>` title, `.meta` with `<span>`s (repo, branch, base revision, date), `.bluf` with `.line` and a risk list |
| 1, 3, 4 | `<table>` inside `.table-wrap`; statuses as `.pill` `ok`, `warn`, `bad`, `changed` or `skip`; numbers in `td.num`; command output in `<pre>` |
| 2 | `.compare` holding a before and an after `<figure>`, each with an `<h3>`, `<div class="scroll"><svg class="dg">`, and a `.verdict` with the reviewer's result; one `.legend` of `<span class="new">`, `changed` or `removed` |
| 3 findings | one `.finding` each: the finding verbatim in a `<blockquote>` ending with `<span class="pill warn">결정 대기</span>`, then `.opinion` for the agent's opinion |

SVG classes: `.box` with `new`, `changed` or `removed`; `.edge` with `hl` or `back`; `.life` for sequence lifelines; `.head` (`hl`) for arrowheads, drawn as `<path>` (no `<marker>` or other `id`s, since both SVGs share one page); `text` with `sub` or `mono`. Changed nodes and edges still carry a text label, not only color.

Open the brief in the browser with `open <path>`, in T3 Code too. The chat reply is the conclusion, the decisions waiting for the developer, and the brief's absolute path; nothing else. Do not save the brief or the SVGs in the repository. Planning-stage diagrams are drawn only when the developer asks for them.

This skill reports; it does not implement fixes, commit or merge.
