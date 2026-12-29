# Assistant

A Radiant CMS extension that lets people connect the AI assistant they already use to their site. The assistant can look things up on the site and answer questions, such as "How do I show this only to members?" or "Which pages still use the old layout?" It can't change the site. With the Drafts extension, and only if it's allowed to, it can suggest changes for a person to approve.

The site runs no AI itself and pays for none.

This is for Radiant on Rails 8. The gem is `radiant_assistant`.

**Further testing will take place before this is ready for general use.** So far, Claude has answered questions about a made-up site through a connection made with a key. Signing in from the Claude app hasn't been tested all the way through, and ChatGPT hasn't been tested at all. Claude has also suggested changes on the made-up site, over the same kind of connection. It ignored a note planted on a page to mislead it, but that was one try, and another assistant or another note could turn out differently.

## Installing

    gem "radiant_assistant", github: "dsatch/radiant-assistant-extension", branch: "rails8"

Then copy and run its migrations. It's off to begin with.

## Connecting

1. An administrator opens **Settings → Assistant** and ticks **Let people connect their assistants**.
2. Anybody with an admin login copies the address from the same page, and adds it in their AI app as a connector (Claude) or a custom MCP server (ChatGPT).
3. The app sends them to the site, where they log in to Radiant and press **Allow**.

For Claude Code, run this and then type `/mcp`:

    claude mcp add --transport http radiant https://example.org/admin/assistant/mcp

Claude and ChatGPT connect from their own servers, so the site has to be on the internet, with https. If it's behind a firewall or a service that blocks automated visitors, let them reach `/admin/assistant/` and `/.well-known/`. With Cloudflare, its "Block AI bots" setting stops Claude: the person can log in and press **Allow**, but Claude then says it couldn't connect. Addresses ending in trycloudflare.com block Claude too. OpenAI's help says custom servers are for ChatGPT's Business, Enterprise and Edu plans.

**With a key instead.** For a program that can't sign in, name a connection under **Or connect with a key**. The page shows the key once. Anybody with the key can use the connection, so don't put one in an account that others share.

A connection ends when it's removed on that page, when its owner's login is removed, when their password changes, or when it hasn't looked anything up for 90 days. Apart from on the computer the site runs on, connections need https.

## How signing in works

It's OAuth 2.1 as the Model Context Protocol uses it, by [Doorkeeper](https://github.com/doorkeeper-gem/doorkeeper).

- **Only listed apps can ask.** An app is known by the address of a page its maker publishes about it (a client ID metadata document). An administrator lists the companies: claude.ai and chatgpt.com to begin with. No other address is ever fetched. The older way, where an app registers itself, isn't offered.
- **The person is always asked**, even about an app they allowed before, on a page that can't be shown inside another website.
- **A pass lasts an hour**, and works only for this site's assistant at the address it was made for. The app renews it. A renewal can be repeated until the new pass is first used, in case the reply didn't arrive, and is then finished.
- **Only digests are kept** of keys, passes and codes, and they're filtered out of the site's log.
- **A site has one Doorkeeper set-up.** If yours already uses Doorkeeper for something else, that's left alone and signing in isn't offered. Keys still work.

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

## Suggesting changes

An extension can let assistants suggest changes. Drafts (`radiant_drafts`) does, for pages. Suggestions wait there until a person approves them, and no ability approves, publishes or deletes.

It's off to begin with. An administrator ticks **Let assistants suggest changes**, which is shown once there's an extension for it. Then each person allows it for their own connection: with the box on the page where they press **Allow**, or under **Connections**. Nobody can allow it for somebody else, but an administrator can stop anybody's.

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

- **An ability is a lookup or a suggestion.** There's no kind that approves, publishes or deletes. `assistant.suggestion` takes the same options, and is only for connections allowed to suggest, on a site that allows it. A lookup about suggestions, such as how they're going, takes `suggesting: true` and is offered to the same ones.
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

Written by Dean Satchell. Uses the [MCP Ruby SDK](https://github.com/modelcontextprotocol/ruby-sdk) and [Doorkeeper](https://github.com/doorkeeper-gem/doorkeeper).
