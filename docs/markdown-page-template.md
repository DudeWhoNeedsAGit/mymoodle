---
title: "Markdown Page Template for Course Content"
---

Use this template when you prompt another agent to create a new `[Moodle Page]` or section summary. Replace the placeholder text in double braces.

````markdown
**Lernziele (SMART)**  
- {{SMART goal 1}}  
- {{SMART goal 2}}  
- {{SMART goal 3}}  

[Moodle Page] Einstieg: {{Title}}  
{{Brief motivating introduction (max 2 sentences).}}

[Moodle Page] Kerninhalt: {{Core topic}}  
- {{Bullet 1 with explanation}}  
- {{Bullet 2 with explanation}}  
- {{Bullet 3 with explanation}}  

[Moodle Page] Beispiel  
{{Describe an example or scenario that illustrates the core content (2–3 short paragraphs).}}

[Moodle Page] Optional: Transfer  
{{Suggestion for extra practice or application tasks.}}

[Forum]  
{{Ask a question that invites reflection or sharing.}}

[Assignment]  
{{Short hands-on task (format/length).}}

[Quiz]  
- MC: {{Question?}} A) {{Option}} B) {{Option}} C) {{Option}} (Answer: {{Letter}})  
- Gap-Fill: {{Prompt with blank (Answer)}}  
- Short Answer: {{Prompt}}
````

1. Provide the topic title and subject context before requesting the AI fill the template.  
2. Mention the target grade/age (e.g., “Klasse 6-8, Gymnasium, no prior knowledge”).  
3. Ask for German text and Moodle-specific headings.  

Example prompt to another AI:
> "Create a new Moodle course section for 6-8th graders about ‚AI im Alltag‘. Use the template from `docs/markdown-page-template.md` and keep everything in German."
