# Assistant

A Radiant CMS extension that lets people connect the AI assistant they already use to their site. The assistant can look things up on the site and answer questions, such as "How do I show this only to members?" or "Which pages still use the old layout?" It can't change anything.

The site runs no AI itself and pays for none.

This is for Radiant on Rails 8. The gem is `radiant_assistant`.

**So far it works with AI programs that can be given a token, such as Claude Code.** Connecting from the Claude and ChatGPT apps, by signing in, isn't built yet.

## Installing

    gem "radiant_assistant", github: "dsatch/radiant-assistant-extension", branch: "rails8"

Then copy and run its migration. It's off to begin with.

## Connecting

1. An administrator opens **Settings → Assistant** and ticks **Let people connect their assistants**.
2. Anybody with an admin login opens the same page, names a connection and presses **Connect**.
3. The page shows an address and a token, once. For Claude Code, it also shows the command to run.

A connection ends when it's removed on that page, when its owner's login is removed, or when their password changes. The site keeps only a digest of the token. Apart from on the computer the site runs on, connections need https.

## What it can look up

| Lookup | What comes back |
|---|---|
| Site summary | Radiant's version, the extensions, page types and text filters, and what the guide covers |
| Search the help | Passages from the Radiant 8 guide and each extension's manual, and the help for every tag |
| Tag help | One tag's help, or the list of tags |
| Check some tags | Whether tags exist here and are closed properly |
| Page tree | Titles, addresses, statuses, page types and layouts |
| Read a page | Its parts and fields as they're written, tags and all |
| Search pages | Pages with some words, or using a tag, layout, snippet or page type |
| Read a layout or snippet | Its content, for designers and administrators only |
| Settings help | What a setting does, and its value if that's safe to show |

What it looks up is sent to the company that runs the assistant.

## What it isn't told

- Readers, orders, payments, messages, registrations and forum posts. No lookup reads them.
- Users' email addresses, passwords and sign-in details.
- The value of any setting an extension hasn't listed as safe.
- Drafts, hidden pages, pages limited to groups, and the pages below those. An administrator can open these up with **Let assistants read unpublished and private pages**.
- Page parts called `mailer` or `config`, which can hold the addresses a form is sent to.

A page is read as it's written. Text inside a tag such as `<r:if_member>` is part of the page, so it's included if the page itself is public.

Each lookup is recorded for 30 days, without the words people search for. Everybody sees their own, and administrators see everybody's. The database refuses changes while a lookup runs.

## For other extensions

An extension's `docs/manual.md`, or its `README.md`, is searched without doing anything. To add more:

    config.to_prepare do
      if defined?(RadiantAssistant)
        RadiantAssistant.add("Forum") do |assistant|
          assistant.lookup "forum_categories", title: "Forum categories", description: "Lists the forum's categories.",
                           roles: [:admin], input: { words: { type: "string" } } do |input, context|
            # Return a string, or a hash to send as JSON. context.user is who's
            # asking, context.pages the pages they may see, and
            # context.refuse("why") says no.
          end
          assistant.manual "Moderators' guide", root.join("docs/moderators.md")
          assistant.safe_settings "forum.name"
          assistant.private_parts "notes"
          assistant.private_pages { |pages| pages.select(&:secret?).map(&:id) }
        end
      end
    end

- **An ability is a lookup or a suggestion.** There's no kind that approves, publishes or deletes. `assistant.suggestion` takes the same options, and is only for connections whose owner ticked **Let it suggest changes**. That box appears once an extension adds a suggestion. None does yet.
- **`records:`** takes the input and returns what the record of lookups should say was looked up. Leave out people's own words.
- **`safe_settings`** shows values to administrators. Give `roles: []` for everybody with an admin login.
- **`RadiantAssistant::TagCheck.problems(text)`** checks tags anywhere, and **`RadiantAssistant::PageText.version(page)`** changes whenever what's written on a page does.

What an assistant is told when it connects is in `guide/briefing.md`. Keep it under 2,000 characters, as some programs cut off longer ones.

## The guide

The rest of `guide/` is a guide to Radiant 8, written for this and read a section at a time. Under each heading, `<!-- also: ... -->` lists other words people use for the same thing. The search uses them, and nobody sees them. An extension's manual can have them too.

The tests run the guide's examples and check the tags it names. They also fail when Radiant fixes a fault that the guide works around, so the guide can be put right.

`test/questions.yml` has 44 questions with the right answers. The tests check that a search finds each answer. How well an assistant uses them has to be tried by putting the questions to one, with and without a connection, and marking what it says.

## Tests

    bundle exec rake

## Acknowledgements

Written by Dean Satchell. Uses the [MCP Ruby SDK](https://github.com/modelcontextprotocol/ruby-sdk).
