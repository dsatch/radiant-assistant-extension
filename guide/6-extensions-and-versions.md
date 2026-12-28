# Extensions, versions and developers

## Seeing which extensions a site has
<!-- also: plugin installed list -->

Administrators can open **Settings → Extensions**. An extension can't be turned on or off there. It's installed or removed by a developer.

## Adding an extension to a site
<!-- also: plugin install module gem add-on old work compatible -->

It takes a developer, or whoever looks after the server. An extension is a Ruby gem. Add it to the site's Gemfile as its README says, run `bundle install`, copy and run its migrations if it has any, and restart the site. Try it on a copy of the site first.

An extension written for an old Radiant (0.x or 1.x) doesn't work in Radiant 8. It has to be rewritten as a Rails engine.

## Which extension does what
<!-- also: plugin feature need recommend search shop comments -->

Radiant itself is small. These are some of the extensions that work with Radiant 8. The site summary says which are on this site.

| Wanted | Extension |
|---|---|
| Text or HTML used in many places | Snippets |
| Stylesheets and JavaScript in the admin | Sheets |
| Uploading pictures and documents | Clipped (the Assets tab) |
| A visual editor | CKEditor Filter |
| Forms that send email | Mailer |
| Menus with levels in one tag | Navigation Tags |
| Copying pages | Page Copy |
| Pages that appear and expire on a day | Scheduler |
| Find and replace | Find and Replace |
| Visitors who sign in, groups, private pages, messages | Reader |
| Members, subscriptions and payments | Membership manager, with Reader |
| Letting people edit only some pages | Page Reader Group Permissions, with Reader |
| Dates, numbers and yes-or-no page parts | Page Parts |
| Keeping slow parts of a page | Fragment Cacher |

Searching the site for visitors, comments and an online shop aren't in this list. A site can use an outside service for them, by putting its HTML in a layout or page.

## What's different from old Radiant (0.x and 1.x)
<!-- also: upgrade version new changed wiki -->

Advice from the old wiki, old blog posts and old books is mostly wrong for Radiant 8.

- **Extensions are gems.** There's no `vendor/extensions`, no `script/extension install`, no `rake radiant:extensions:...` and no extension registry.
- **Snippets are an extension**, not part of Radiant. So are Markdown and Textile.
- **Moving and ordering pages** is built in. The old Reorder and Copy Move extensions aren't needed, though copying is still an extension.
- **`<r:grandchildren>`, `<r:next>`, `<r:previous>`, `<r:if_date_earlier>` and `<r:if_id>`** are new in Radiant itself.
- **There's no page cache on the server.** `Radiant::Cache` and `tmp/cache` don't apply. Browsers may keep a page for five minutes.
- **It runs on Rails 8 and Ruby 3.3 or later.**

## Old tags and what to use now
<!-- also: deprecated replaced url upgrade right -->

| Old | Now |
|---|---|
| `<r:url />` | `<r:path />` |
| `<r:if_url>`, `<r:unless_url>` | `<r:if_path>`, `<r:unless_path>` |
| `<r:find url="...">` | `<r:find path="...">` |
| `<r:navigation urls="...">` | `<r:navigation paths="...">` |
| `<r:comment>` | `<r:hide>` |
| `<r:meta:description />` | `<r:field name="Description" />` |
| `<r:rfc1123_date />` | `<r:date format="%a, %d %b %Y %H:%M:%S %z" />` |

The old ones still work at present, except `<r:rfc1123_date />` on Ruby 4, but they'll go in a later version. Search the pages, layouts and snippets for them.

## Writing your own extension, tag or page type
<!-- also: develop plugin programmer code custom generator -->

It's for a Ruby developer. `bin/rails generate radiant:extension my_feature` makes the beginnings of one. A tag is added to `Page`:

```ruby
Page.class_eval do
  desc "Shows a greeting."
  tag("hello") { |tag| "Hello, #{tag.attr['name']}" }
end
```

`<r:hello name="Dana" />` then shows "Hello, Dana". A page type is a class that inherits from `Page`. Read "Radiant Extension API" in the developers' help for the rest, including menus, settings and migrations.

Don't change Radiant's own files. An upgrade would replace them.

## Backups, before a big change
<!-- also: restore copy save safe database -->

Radiant has no backup of its own and no undo. The pages, layouts, users and settings are all in the site's database, and uploaded files are in the site's storage. Whoever looks after the server should back up both.
