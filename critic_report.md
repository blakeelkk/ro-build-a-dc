# Goldfish Review Report (Stage 7, Critic Review)

**Target:** `C:\Users\Dee\BuildADataCentre\docs\designs\build-a-data-center-v0.4.md` (lines 1-479. The Detailed Implementation Plan from line 480 was not reviewed.)

## Reviewer Status

| Reviewer | Status |
| --- | --- |
| `egm-design` | completed |
| `egm-structural` | completed |
| `egm-style` | completed |

**Severity breakdown after deduplication:** 0 Blocker, 16 Major, 20 Nit.

**Caveats:**
- The design reviewer worked from memory of how ProfileStore behaves (session takeover, EndSession, Reconcile) and did not check the library's source. Check that behaviour before acting on Majors 5 and 6.
- I checked the line numbers quoted below against the target.

---

## Major

### 1. No Risks & Mitigations section
- **Lens:** design, structural
- **Where:** the whole document. Risk content is currently scattered across "Open Questions" (L66-72), "Non-Functional Requirements" (L456-465) and the Cons of several alternatives.
- **Problem:** The feature-spec standard requires failure modes, security, scalability limits and their mitigations to be called out explicitly. The document has no such section.
- **Fix:** Add an H2 "Risks & Mitigations" table with columns Risk / Impact / Mitigation / Version. Include at least:
  - session-lock or version-check failure
  - data loss from the repair rule
  - friction when upgrading racks
  - whether ProfileStore is on Wally
  - DataStore budget
  - part count on phones
  - debug commands in live servers
  - rollback across a change to the save layout

### 2. Debug-command permissions are stated three different ways, and the live scope is unsafe
- **Lens:** design, structural, style
- **Where:**
  - L167: "UserIds on an allowlist"
  - L315: "only for UserIds in DebugService's allowlist"
  - L458: "only for the place owner (`game.CreatorId`) and UserIds on the allowlist"
- **Problem:**
  - The three statements disagree.
  - `game.CreatorId` is a group id when a group owns the game.
  - `/givecash` and `/loadsave` in a live server write straight into `DataCenter_live` and the leaderboard. That goes against the goal that "the server owns every number".
- **Fix:**
  - State one rule, once, and refer to it from the other places.
  - Check against an allowlist of `Player.UserId`.
  - Limit commands that write data to Studio.

### 3. Part budget contradicts itself and is duplicated
- **Lens:** structural, style, design
- **Where:**
  - "### Performance" L320: "a single part, or 3 at most"
  - NFR Performance L460 and Alternative P L440: one part per item
  - L252: each server in a rack is a lit panel, and a Quantum Rack holds 8 servers
- **Fix:**
  - Pick one budget, for example "rack: 1 part + 1 per server panel".
  - State it in one place and point to it from the others.
  - Add a numeric ceiling: plots × tiles × trees.

### 4. The repair rule cannot handle the v0.3 slot-key change it claims to cover
- **Lens:** design, style
- **Where:** L225, "the repair step re-places racks from counts in the meantime". See also L216-218.
- **Problem:**
  - Repair only runs when the number of placements differs from the counts. A v0.1-v0.2 save with racks at `r1...` has matching counts, so nothing triggers. Those racks then sit on keys that are no longer valid slots.
  - Even if repair did run, one cleared tile cannot hold up to 32 tester racks. L218 says that outcome "should never happen", yet here it is certain.
  - Rebuilding rack placements drops each rack's `servers` list, and the order of repair steps is not stated.
- **Fix (either one):**
  - Wipe tester saves at v0.3 as well, by switching to a new `_test` store, and delete the claim.
  - Or make repair drop placements on invalid keys and state the order: racks, then generators and cooling, then servers.

### 5. "A second session for the same player is refused" does not match ProfileStore
- **Lens:** design
- **Where:** L50 (v0.1 "done when"). L311 already expects a "session lock taken over" warning.
- **Problem:** ProfileStore hands the session to the new server and ends the old one. It does not refuse the newcomer. As written, the test cannot pass, and the document never says what the old server does when its session ends.
- **Fix:**
  - Restate the test: "the older session ends, its player is kicked, nothing is written after".
  - Add an on-session-end rule to the server-side Rules (L108-113): kick the player, stop their income, free the plot.

### 6. The version check runs before the lock is taken, and the fallback in Open Questions is not available
- **Lens:** design
- **Where:** Load order step 1 (L206) and Open Questions L70, "the session is ended without saving".
- **Problem:**
  - Step 1 reads without holding the lock. Step 2, under the lock, can return a newer save than step 1 saw.
  - Ending a session without saving is not something ProfileStore offers.
- **Fix:**
  - Check `version` again on the locked data right after step 2, before Reconcile, repair or ticks touch it.
  - Change the guarantee from "doesn't save over it" to "doesn't modify it".

### 7. Server auto-placement plus a 50% sell-back makes rack upgrades punishing
- **Lens:** design
- **Where:**
  - L249: "puts it in the lowest-numbered rack that has a free space and accepts its tier"
  - Open Questions L71 ("Upgrading a rack")
- **Problem:**
  - Basic servers can fill a Quantum Rack. That later causes "Needs a better rack" or "No rack space" refusals.
  - From v0.3, one tile holds one rack, so upgrading a rack tier means selling the rack and its servers at 50%.
  - This is core friction caused by the Alternative T design, not an edge case to watch for.
- **Fix:**
  - Place each server in the lowest-tier rack that accepts it.
  - Consider an "upgrade rack in place" ShopRequest action that charges the price difference.

### 8. The tutorial order does not match the v0.3 starting numbers
- **Lens:** design
- **Where:** Tutorial table (L283-292), CUJ 1 (L79) and Starting state (L259).
- **Problem:**
  - With 5 power, 1 power per Basic Server, 2 servers per Small Rack and 1 rack per tile, the player runs out of slots or rack space long before power runs out. So `expand` happens before the power and heat steps.
  - `expand` only fires when a rack purchase is refused. A player whose only rack is full gets "No rack space" on a *server* purchase, so they may never see the hint.
- **Fix:**
  - Also fire `expand` on "No rack space" when no slot is free.
  - Either reorder the table and CUJ 1, or retune the starting values.
  - Add a worked number check, as CUJ 2 does.

### 9. Ownership-refusal tests cannot be observed
- **Lens:** design
- **Where:**
  - L53 (v0.4 "done when": a chop on another player's plot is refused and logged)
  - L312: `chop.notOwner`
  - L274: ChopRequest takes no arguments, and the server picks the nearest tree the player owns.
- **Problem:** The client never names a target, so there is no ownership check that can fail, and `chop.notOwner` can never rise. The "build on another plot" check has the same problem, because builds are auto-placed.
- **Fix:**
  - Redefine the test as "trees on a neighbouring plot take no damage; `chop.noTreeInRange` rises".
  - Remove `chop.notOwner`.

### 10. StreamingEnabled conflicts with tutorial arrows and nearby effects
- **Lens:** design
- **Where:** L324 (the client never looks parts up), L285-292 (arrows to the "nearest tree" and "their stand") and L277/L323 (effects for plots near the player).
- **Problem:** With streaming on, the target parts may not exist on the client. Phones are the most likely case, and phones are part of the v0.4 "done when".
- **Fix:** Have TutorialStep carry a target position chosen by the server, or make the stand model Persistent. Say which approach is used.

### 11. An empty mapped `assets` folder breaks "a fresh clone rebuilds the game"
- **Lens:** design
- **Where:**
  - L126: `assets` is mapped to ServerStorage and is "empty in v0.0 to v0.4"
  - L48
  - Open Question L69
- **Problem:**
  - Git does not store empty folders, so a fresh clone has no `assets/`. This is the same missing-`$path` failure L69 worries about, and `wally install` will not create it.
  - `Packages` may also never exist, because the `[dependencies]` table in `wally.toml` is empty.
- **Fix:**
  - Drop the `assets` mapping until a model exists, or commit a placeholder file.
  - Widen L69 to cover `Packages`.

### 12. "Server" means both the game server and the item you buy
- **Lens:** style
- **Where:**
  - L50: "a server stopped right after a purchase loses nothing"
  - L307: "The server never calls a client"
  - L249: "Buying a server"
- **Problem:** A "done when" criterion that can be read two ways is a test that can be read two ways.
- **Fix:**
  - Define "game server" and the server item separately in the Overview, or rename the item.
  - At minimum, rewrite L50.

### 13. Rejection reasons are attributed to "author" and often restate the decision
- **Lens:** structural, design, style
- **Where:**
  - Every "Reason for Rejection: Rejected by author: …" (L332, 338, 344, 362, 380, 386, 392, 410, 416, 422, 428)
  - Reasons that only restate the decision include F L362 ("both records are kept"), T L422 ("both racks and servers have tiers"), S L416, J L386, I L380, N L410 and U L428.
- **Problem:**
  - The standard forbids attributing a rejection to a maintainer without a link.
  - The standard requires a concrete trade-off.
  - F is the worst case: keeping both records is what creates the whole repair subsystem and Major 4. `concepts_brief.md` item 10 recommended a single source of truth.
- **Fix:**
  - Drop "by author", or link the record (for example a section of `concepts_brief.md`).
  - Make each reason name the deciding cost.
  - Justify F against "placements only, counts derived".

### 14. "Additional Resources" and "Future Improvements" are nested under NFRs
- **Lens:** structural
- **Where:** the H3s at L467 and L472, inside "## Non-Functional Requirements".
- **Fix:**
  - Promote both to H2.
  - List the sources once; L23 duplicates them.

### 15. Version-scope claims contradict the document
- **Lens:** style
- **Where:**
  - L41: "each version adds its systems on top without changing those foundations". This contradicts the save layout dropping `expansions` at v0.3 (L196), the change of slot-key format (L225), and Goals L46.
  - CUJ 1 title L76: "First session (v0.1 to v0.4)". Its content (a $0 start, the Hand Axe, the tutorial) only applies from v0.3/v0.4.
- **Fix:**
  - Qualify L41 with "after v0.4".
  - Retitle CUJ 1 "(v0.4)", or add a variant for v0.1-v0.2.

### 16. Two v0.3 "done when" criteria cannot be measured
- **Lens:** style
- **Where:** L52: "testers keep chopping after they have the slots they need", and "about 20 seconds or less".
- **Fix:**
  - Give a threshold, for example "2 of 3 testers clear an extra tile unprompted".
  - Use one hedge, not two.

---

## Nit

1. **Alternatives are lettered out of order.** They run A-N, S, T, U, O-R (L326-452). Re-letter them, or group them under H3 themes. (structural, design, style)
2. **Alternative R miscounts.** L451 says "seven services and four tutorial steps". The table has 7 steps, and there are 6 services plus Log and SelfChecks. (structural, style)
3. **Alternative U says "Matches the design doc" (L426).** The design doc starts players with a *small* clearing. The large clearing came from the brainstorm. (style)
4. **Alternative F uses a different layout.** It has "Counts only / Placements only" bullets instead of Pros/Cons/Reason. Split it into F1 and F2. (structural)
5. **The Components diagram is malformed (L130-156).**
   - L137 is missing its right border.
   - The CLIENT label is inside the SERVER box.
   - The client `Main` is missing. (structural)
6. **Open Questions comes before the design it questions (L66).** Move it near Risks. (structural)
7. **Horizontal rules are used unevenly (L7, 454, 478).** (structural)
8. **Source paths are written as inline code, not links (L23, 469-470).** (structural)
9. **`buyExpansion` has no cost or rule.** It appears in the Remotes table (L303), but Economy "Buying" (L266) never mentions it. (structural)
10. **Store naming mixes styles.** `Config.DataStoreName .. "_Studio"` sits next to literal store names (L178-182). (design)
11. **The order of request checks needs fixing (L110).**
    - Put the rate limit first.
    - Say which checks apply to which action; distance does not apply to the shop. (design)
12. **The way `lastSeen` is set "on every save" is unstated (L268).** Name a mechanism that is known to work. If `lastSeen` goes stale, offline earnings overpay. (design)
13. **Buying axes is underspecified (L275).**
    - Can a player downgrade?
    - Can axes be sold?
    - Are they counted in `items`? (design)
14. **Starting-clearing storage and chop adjacency are unstated (L225, L273).** It is also unstated what happens to `"x,y"` keys if the grid size changes. (design)
15. **Starting items can be sold.** Selling them at a $0 start gives $17.50, which sidesteps "chopping pays for the first rack" (L259, L267). (design)
16. **Behaviour of counted-but-unplaced servers is undefined (L218, L250).** They earn without a rack, and the sell rule does not cover them. (design)
17. **Overstated or vague wording.** (style)
    - "Progress is never lost" (L45)
    - "Bugs in live servers can be seen" (L54)
    - "if it hurts" (L71)
    - "somehow not free … a message" (L98). The actual behaviour is a kick.
    - "harmless leftover key" (L196)
    - "only invites mistakes" (L202)
    - "can't be automated anyway" (L445)
18. **Wording that is easy to misread.** (style)
    - "1 until v0.4; v0.4 publishes as 1" (L190)
    - "slightly longer" payback (L247): give the number.
    - "skip several prestige levels" (L391): give the number or drop it.
19. **The tutorial summary at L29 leaves out step 7 `expand`. L410 repeats L287.** (style)
20. **Mixed "Rejected by author:" and "Rejected:" forms.** Make them consistent; see Major 13. (style)
