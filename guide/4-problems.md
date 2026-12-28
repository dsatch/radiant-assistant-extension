# When something goes wrong

## A page isn't showing in the menu
<!-- also: navigation missing listed absent disappear link header published -->

Check these, in this order:

1. **Is it Published?** Draft, Reviewed, Scheduled and Hidden pages are left out of lists.
2. **Is it in the right place?** A menu lists the pages below one page. A page elsewhere in the tree isn't in it.
3. **How is the menu made?** Read the layout. If it uses `<r:navigation>` or ordinary links, somebody has to add the page by hand. If it uses `limit` or `<r:unless_field>`, the page may be left out on purpose.
4. **Has the page been kept by the browser?** See "A change isn't showing on the site".

With the Scheduler extension, look at **Appears on** and **Expires on** too. With Navigation Tags, a page with a part called `no-map` is left out.

## A page gives "page not found"
<!-- also: 404 missing broken link can't open -->

- It isn't published, or it's scheduled for later.
- The address is wrong. It's made from the slugs of all the pages above. Capital letters matter.
- The page, or one above it, was moved or given a new slug. The old address stops working.
- With the Scheduler extension, it hasn't appeared yet or has expired, or a page above it has.

Pages limited to groups of readers usually give a refusal or a sign-in page, not "page not found".

## A change isn't showing on the site
<!-- also: cache clear empty save saved old update updated refresh different website stale purge last week version visitors -->

- **Was it saved?** Preview doesn't save.
- **Five minutes.** Radiant lets browsers, and any cache in front of the site, keep a page for five minutes. Reload with Shift held down, or open a private window.
- **Is it the right place?** The text may come from the layout, a snippet or a page above that has the part. Search for some of the words.
- **A stylesheet** can be kept for much longer. See "Stylesheets and JavaScript".
- **With the Fragment Cacher extension**, what's inside `<r:cache>` is kept for its number of minutes, but dropped whenever a page, layout or snippet is saved.

There's no button to clear a cache in Radiant 8, and no cache folder on the server to empty.

## The page shows "undefined tag" or another error in bold
<!-- also: message vanished disappeared broken end tag -->

The message takes the place of the tag that failed.

- **undefined tag** means the site has no tag with that name. It's misspelt, or needs an extension that isn't installed. Or it's used outside the tag it belongs in.
- **end tag not found for start tag** means a tag was never closed. The whole part is replaced by the message, so the text seems to have vanished. It's still there in the editor. Close the tag, or write it as `<r:title />`.
- **wrong end tag** means two tags are closed in the wrong order.
- **Recursion error: already rendering** means a part contains itself, such as `<r:content />` in the body.

Visitors see these messages too, so fix them soon. Preview a page after adding tags.

## A tag shows nothing at all
<!-- also: blank empty missing -->

- `<r:content part="...">`: does the page have a part with exactly that name? Add `inherit="true"` to use one from a page above.
- `<r:find>`: is there a published page at that address?
- `<r:children:each>`: it's about the page you're on, unless it's inside `<r:find>`. Has that page any published pages directly below it?
- `<r:site:title />`: is **Site title** filled in under **Settings → General**?
- `<r:snippet>`: is there a snippet with that name?

## A tag appears on the page as it was typed, or not at all in the text
<!-- also: code visible raw quote -->

A tag not written properly isn't seen as a tag. Look for a missing `>`, a missing or curly quotation mark (`”` in place of `"`), or a space after `<`. Text pasted from a word processor often has curly quotation marks. The browser may hide what's left, so look in the page's source.

If the page was written in a visual editor, the tag may have been typed as text and saved as `&lt;r:title /&gt;`. Use the editor's source view.

## The home page is blank, or shows only text without the design
<!-- also: white empty unstyled plain layout -->

Without a layout, a page is only its body. Choose a layout on the home page, and make sure that the layout has `<r:content />` in it. The home page itself has to be published.

## The page's text runs together, or shows # and * characters
<!-- also: heading hash star symbols paragraph line break markdown textile filter formatting joined asterisk bold word -->

The part's text filter decides how it's read. With no filter, it's HTML: blank lines don't make paragraphs, so write `<p>` tags. With a Markdown filter, `#` makes a heading. If those characters show, the filter isn't chosen.

Radiant 8 itself comes with no text filters. Markdown, Textile, CKEditor and others come from extensions. The site summary lists the ones here.

## An error page: "something went wrong", or the server's own error
<!-- also: 500 crash down broken log -->

That's a fault in the site, not in how a page was written. Note the address, the time and what was being done, and give them to whoever looks after the server. The details are in the site's log.

## Saving says the page has errors
<!-- also: validation can't save slug invalid -->

The most usual are a slug that another page under the same parent already has, or one with characters that aren't allowed. Press **More** to see the slug.
