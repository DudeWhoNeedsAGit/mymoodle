# Gamification support

This workspace now ships with the pieces you asked for:

| Mechanic | Implementation |
| --- | --- |
| **Progress bars** | `block_completion_progress` (Completion Progress) shows a graphical bar per section and can track activity completion inside a course. |
| **Achievements** | Moodle's **built-in badges** cover course/activity/criteria-based achievements and can be awarded automatically by completion rules or grades. |
| **Level system** | `block_xp` (Level Up XP) injects XP points, levels, leaderboards and notifications into any course page. |

## Progress bars

1. As an administrator or course editor, add the **Completion Progress** block to the course page (look under `Add a block → Completion Progress`).
2. Configure the block in its gear menu:
   * Choose whether to display a horizontal bar, long bars per section, or the compact view.
   * Use the "Wrap after" setting to control when bars break into new rows.
   * Enable "Show inactive" if you want to display future sections.
3. Completion rules (activity completion) are used to calculate the bars. Set each activity to require viewing/grade/submission as necessary.

## Achievements

Badges are shipped with core and can live in the **Site administration → Badges** area:
1. Create a badge (system, course or activity level) and choose the icon/description.
2. Define the criteria (e.g., Zone completion, quiz grade, forum posts).
3. Enable automatic issuance or require manual approval.
4. Students see earned badges on their **Profile → Badges** page.

Combine progress bars with badges to highlight milestones (e.g., “Completed Lesson 04” badge once the progress bar hits 75%).

## Level system (Level Up XP)

- Block: `Level Up XP` (`block_xp`) is installed at `/opt/bitnami/moodle/blocks/xp`.
- Version: `2025100500`, supports Moodle 5.0+.
1. Add the Level Up block to your dashboard or course page.
2. Configure the XP settings from **Course administration → Level Up XP**:
   * Enable the block in the course and select the layout (standard ladder, leaderboard, etc.).
   * Define XP actions (forums, quizzes, lessons) and optionally restrict how many points can be earned per time window.
   * Set point thresholds for each level and map levels to badges/notifications if desired.
3. Use the **Leaderboard** block to foster friendly competition, and enable notifications to congratulate learners when they level up.

See the official documentation for reference: https://docs.levelup.plus/xp/docs.

## Next steps

- Pair XP actions with the Section 11 “Supply Chain” quiz/activities so students see their progress throughout the week.
- Define a course-level badge for “AI Explorer” and award it by unlocking all lessons.
- Encourage learners with a Level Up leaderboard block placed under `AI-Klassenraum`.

