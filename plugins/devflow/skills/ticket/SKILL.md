---
name: ticket
description: Create a well-formed ticket, or audit and update an existing one — on GitHub issues, GitLab issues, or Jira when Jira is configured. Learns each tracker's required fields from the tracker itself, checks for duplicates, and writes nothing before the approval point. Use for "file a bug for this", "create an issue", "what's missing on this ticket", "move this ticket to <status>".
argument-hint: "<what to file | ticket key or URL> [apply]"
---

# Ticket

Create or update a ticket with every field the tracker requires, and nothing
invented. All writes wait for the approval point.

References: `ref/trackers.md` (every tracker command), `../triage/ref/stages.md`
(the approval point).

## Step 1 — Create or update?

A key or URL means **update**. A description of a problem or a task means
**create**. Ask if it is unclear.

## Step 2 — Which tracker

List the trackers available here (`trackers.md`, first table). If more than one
fits, ask which; if the repo or the person names one, use it. With no Jira
configured, Jira is not an option: never offer it or ask for its details.

## Create

1. **Draft the content** from what the person said and what is in the session:
   - a title of one line, saying what is wrong or wanted;
   - a body with context, details, and for a bug: steps, expected, actual, and the
     environment.
   Use the repo's issue template if it has one. Leave out what you do not know;
   do not fill gaps with guesses. List them as open questions instead.
2. **Learn the required fields** from the tracker itself (Jira `createmeta` for
   the chosen project and issue type; GitHub/GitLab templates and labels). For
   each required field: the value if the person or the context gives it, else
   ask. Never pick a value for a field that decides ownership, priority or
   scheduling on the person's behalf. Ask instead.
3. **Look for duplicates** (`trackers.md`, search). Show close matches. If one
   is the same thing, offer to comment on it instead of creating a new one.
4. **Parent or epic**, where the tracker has them: suggest a match from search,
   or ask. Do not invent one.

## Update

1. Read the ticket fully, with its field names (`trackers.md`).
2. **Audit:** list required or expected fields that are empty, from `editmeta` /
   `createmeta` for Jira, or from the template for GitHub/GitLab.
3. **Next status, if asked:** read the transition's required fields, and list
   which are empty.
4. Propose values only from what is known. Ask for the rest.

## Act

Show the exact write: every field and its value, the body text, the transition,
or the comment. Follow the approval point (`stages.md`). With no one to ask, save
the plan and stop. `apply` performs the saved plan, exactly as shown, after the
checks in `stages.md`, "Saved plans and the Act argument". A run that has `apply`
but no saved plan builds the plan, shows it, saves it, and stops.

After writing, read the ticket back and compare (`trackers.md`, "After every
write"). Report the key or number and URL, and any field that did not take.
