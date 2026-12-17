# Agentic Data Platform Migration

Hey there.

This codebase contains a method for migrating legacy data platforms with AI coding agents.

Working in a consultancy, we do a lot of migrations. They used to be projects that took a very long time. They don't any more, and that is 100% down to the possibilities of AI.

However, you cannot just go to AI and say "please migrate everything".

_(Unfortunately..... Trust me, I've tried.... Not even Fable 5 can handle this)_

Instead, you must be involved in drafting a plan, gathering context and configuring the agents' tools. You want to spend this time up front, so you can lean back and let the agents work.

This repo is a small **example** of the pieces you need, not a finished product. The example moves legacy SQL Server code (views and stored procedures) to dbt on Microsoft Fabric.

We've used this method on multiple projects, but it always looks slightly different from one setup to another. 

Don't read too much into the specific code snippets. Take instead the overall method for an agentic setup.

And of course, feel free to reach out to me on [LinkedIn](https://www.linkedin.com/in/elisabeth-falck-41757816b/) if you have any questions.


## The method

Before moving anything to the new platform, set up a solid software development lifecycle (SDLC). 

That means having these in place first:

- CI/CD pipelines to build, test, and deploy automatically
- Automated testing to catch regressions during the migration
- Isolated development environments for each developer, plus a dedicated one for the AI agent

With these foundations in place, every migration step can be tested, reviewed, and rolled back safely.

Now, on the actual Agentic Migration, make sure to setup the following:

1. **Plan:** break the migration into phases and tasks, ordered by dependencies.
   → [migration/plan/](migration/plan/)
2. **Context:** give the agent the legacy code and the rules of the project.
   → [legacy-db/](legacy-db/), [.github/copilot-instructions.md](.github/copilot-instructions.md)
3. **Skills:** step-by-step guides the agent follows, such as how to migrate one table and how to validate it.
   → [.github/skills/](.github/skills/)
4. **Tools:** let the agent build, test and compare its work against the legacy output, so it can check itself.
   → [.github/workflows/](.github/workflows/), [.github/scripts/](.github/scripts/), [.vscode/mcp.json](.vscode/mcp.json)


The agent then works through the plan one task at a time: **migrate → build → validate → fix**.

Start with one small area, and check how good the agents were. Use that feedback to iterate over your context. After a few rounds, the agents should be good enough to work autonomously on larger areas. 

## Repo layout

| Folder | What it is |
|---|---|
| `migration/plan/` | Dependency graph and migration phases |
| `legacy-db/` | Example legacy SQL (tables, views, stored procedures) |
| `target-dbt/` | The target dbt project the agent writes to |
| `.github/` | Agent instructions, skills, validation script and CI workflows |
| `.devcontainer/`, `.dbt_profiles/` | Dev environment and dbt connection profiles |

<br><br><br>

## Having agents do your migration frees up a lot of time

Like the time I went to Bali for two weeks last summer to migrate an entire data platform's business logic by myself... 

Every few hours I would check in on the agents... life was good. :)

<img src="docs/bali.png" alt="Laptop by a pool in Bali" width="400">

(trying not to overheat my computer in the Bali sun)
