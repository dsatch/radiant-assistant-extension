# Layouts, snippets and files

## Making a layout
<!-- also: template design theme html create new page -->

Designers and administrators can open **Design → Layouts** and press **New Layout**. A layout is the whole HTML page, with tags where the page's own content goes:

```html
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title><r:title /> - <r:site:title /></title>
    <r:if_field name="Description"><meta name="description" content="<r:escape_html><r:field name="Description" /></r:escape_html>"></r:if_field>
  </head>
  <body>
    <h1><r:title /></h1>
    <main><r:content /></main>
    <r:if_content part="sidebar" inherit="true"><aside><r:content part="sidebar" inherit="true" /></aside></r:if_content>
  </body>
</html>
```

`<r:content />` is the body part. Without it, the page's text doesn't show.

## Choosing a page's layout
<!-- also: template inherit which default -->

On the page's edit screen, choose from **Layout**. With `<inherit>`, the page uses the layout of the page above it, and so on up to the home page. So a layout chosen on the home page is used by the whole site, except where a page has its own.

A page with no layout anywhere above it shows only its body.

If a layout is removed, pages that used it go back to the layout of the page above.

## Content type of a layout, for feeds and other files
<!-- also: mime xml plain text json -->

Press **More** on a layout's edit screen to set its **Content-Type**, such as `application/rss+xml` for a feed, or `text/plain`. Empty means an ordinary web page.

## Using one sidebar on many pages
<!-- also: column inherit same all every share right left -->

To show the same sidebar on every page of a section, put the part on the page at the top of it, and let the pages below it inherit it. In the layout:

```html
<r:if_content part="sidebar" inherit="true">
  <aside><r:content part="sidebar" inherit="true" /></aside>
</r:if_content>
```

A page with its own `sidebar` part uses that one instead, even if it's empty. Tags inside an inherited part work as if they were on the page being looked at. Add `contextual="false"` to make them work as if on the page the part came from.

## Text used in many places (snippets)
<!-- also: reuse shared footer header common everywhere update once phone number repeat place -->

Snippets need the Snippets extension. Designers and administrators edit them under **Design → Snippets**. Show one with:

```html
<r:snippet name="footer" />
```

Changing a snippet changes it everywhere. Without the extension, put shared text in the layout, or in a part of the home page that other pages inherit.

## Stylesheets and JavaScript
<!-- also: css js script colour color font style look design green heading size -->

With the Sheets extension, designers and administrators edit them under **Design → Stylesheets** and **Design → Javascripts**, and a layout links to one with `<r:stylesheet slug="site.css" as="link" />` or `<r:javascript slug="site.js" as="link" />`.

Without it, they're files put on the server by a developer and linked with ordinary HTML in the layout.

If a changed stylesheet doesn't show, the browser may have kept the old one. Reload with Shift held down. Turning on the setting `sheets.use_cache_param?` avoids this.

## Pictures and other files
<!-- also: image photo upload pdf document download attachment media logo -->

Radiant itself has no place to upload files. The Clipped extension, whose menu tab is called **Assets**, adds one. You can upload pictures and documents there or on a page's edit screen, attach them to pages, and insert them in the text. In a text box it inserts a tag, and in CKEditor the picture itself. Its tags are listed under Available Tags, beginning with `asset`.

Without it, a developer has to put files on the server.

## A different layout for one section of the site
<!-- also: template own look -->

Choose the layout on the page at the top of that section. Leave the pages below it on `<inherit>` and they all use it.

## Showing something only on the home page, or only in one section
<!-- also: condition front page if banner -->

In a layout:

```html
<r:unless_parent>Only on the home page</r:unless_parent>
<r:if_parent>On every other page</r:if_parent>
<r:if_path matches="^/about/">On About and every page below it</r:if_path>
```

`matches` is a regular expression, compared with the page's address. `^` means "begins with". Without it, `/about/` also matches `/people/about/`.
