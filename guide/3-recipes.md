# How to do things with tags

## How Radius tags work
<!-- also: r: code syntax learn context -->

A tag begins with `<r:`. It's either closed by itself, as in `<r:title />`, or goes around something, as in `<r:children:each>...</r:children:each>`. Every opened tag has to be closed, the innermost first.

A tag is about a page. To begin with that's the page being looked at. Some tags change it for whatever is inside them: `<r:children:each>` to each page below, `<r:parent>` to the page above, `<r:find path="/news">` to another page.

A colon joins a tag to the one it belongs in. `<r:children:each>` is the same as `<r:children><r:each>` closed with `</r:each></r:children>`.

Tags work in page parts, layouts and snippets. They don't work in page titles or fields. **Available Tags** on the edit screen lists every tag on the site.

## A menu of the top pages
<!-- also: navigation nav navbar top main menu bar links make -->

```html
<ul>
  <r:find path="/">
    <r:children:each>
      <li<r:if_ancestor_or_self> class="here"</r:if_ancestor_or_self>><r:link /></li>
    </r:children:each>
  </r:find>
</ul>
```

It lists the published pages directly below the home page, in the site's page order. `class="here"` marks the page being looked at and the section it's in, for a stylesheet to highlight. `<r:link />` uses the page's title. For the breadcrumb, which can be shorter, write `<r:link><r:breadcrumb /></r:link>`.

With the Navigation Tags extension, `<r:nav depth="2" />` makes a whole menu with levels.

## A menu with two levels (drop-down)
<!-- also: dropdown submenu navigation nested sub hover subpages -->

```html
<ul>
  <r:find path="/">
    <r:children:each>
      <li><r:link />
        <r:if_children><ul><r:children:each><li><r:link /></li></r:children:each></ul></r:if_children>
      </li>
    </r:children:each>
  </r:find>
</ul>
```

For a dropdown menu, opening and closing the inner list is up to the site's stylesheet.

## Leaving a page out of a menu
<!-- also: navigation exclude omit hide listed list skip remove unpublish -->

Give the page a field, such as `no menu`, with any text in it, and have the menu skip pages that have the field:

```html
<r:find path="/">
  <r:children:each>
    <r:unless_field name="no menu"><li><r:link /></li></r:unless_field>
  </r:children:each>
</r:find>
```

Don't use the Hidden status for this. It takes the page off the site altogether.

## A menu of the pages in this section
<!-- also: navigation side subpages submenu siblings children -->

On the page at the top of a section, `<r:children:each>` lists the pages below it. For the pages beside the one being looked at, go up first:

```html
<ul>
  <r:parent>
    <r:children:each><li><r:if_self><strong><r:title /></strong></r:if_self><r:unless_self><r:link /></r:unless_self></li></r:children:each>
  </r:parent>
</ul>
```

## A menu with links you choose yourself
<!-- also: navigation external custom own -->

`<r:navigation>` takes the titles and addresses:

```html
<r:navigation paths="Home: / | News: /news/ | Contact: /contact/">
  <r:normal><a href="<r:path />"><r:title /></a></r:normal>
  <r:here><strong><r:title /></strong></r:here>
  <r:between> | </r:between>
</r:navigation>
```

Or write ordinary HTML links.

## Breadcrumbs: showing where a page is in the site
<!-- also: trail path parent above -->

```html
<r:breadcrumbs separator=" / " />
```

Each page's name comes from its Breadcrumb, under **More** on its edit screen. Add `noself="true"` to leave out the page itself. To leave them off the home page, put them inside `<r:if_parent>...</r:if_parent>`.

## The latest news: listing the newest pages of a section
<!-- also: recent article articles blog posts events list home -->

Works on any page, for the pages below `/news/`:

```html
<ul>
  <r:find path="/news/">
    <r:children:each by="published_at" order="desc" limit="5">
      <li><r:link /> <small><r:date format="%-d %B %Y" /></small></li>
    </r:children:each>
  </r:find>
</ul>
```

`limit` is how many. On the news page itself, leave out the `<r:find>` tags. To show the start of each item, give those pages a part called `summary` and add `<r:content part="summary" />` inside the list.

`<r:children:each>` lists only the pages directly below. For the pages one level further down, use `<r:grandchildren:each>` the same way. For several sections in one list, use `<r:aggregate>`.

## Splitting a long list over several pages
<!-- also: pagination paginate next previous archive article -->

```html
<r:children:each by="published_at" order="desc" paginated="true" per_page="10">
  <h2><r:link /></h2>
</r:children:each>
```

The links to the other pages of the list come after it by themselves.

## Grouping a list by month or year
<!-- also: archive header heading date -->

```html
<r:children:each by="published_at" order="desc">
  <r:header><h2><r:date format="%B %Y" /></h2></r:header>
  <p><r:link /></p>
</r:children:each>
```

`<r:header>` shows only when it's different from the one before.

## Links to the next and previous page
<!-- also: sibling forward back article -->

```html
<r:previous><r:link>Previous: <r:title /></r:link></r:previous>
<r:next><r:link>Next: <r:title /></r:link></r:next>
```

They follow the site's page order. For news, add `by="published_at"` to both.

## Linking to another page
<!-- also: link url hyperlink broken id -->

An ordinary link works: `<a href="/about/contact/">Contact us</a>`. It breaks if the page's address changes. A link by the page's id doesn't:

```html
<r:find path="/about/"><r:link>About us</r:link></r:find>
```

For the id, write `<r:find id="12">` in place of the path. The id is the number in the address of the page's edit screen, such as `/admin/pages/12/edit`. If the page isn't published, nothing shows.

## Showing a date, and changing how it looks
<!-- also: format day month year time published copyright -->

`<r:date />` is the page's publishing date, such as "Tuesday, January 05, 2027". Choose another form with `format`:

```html
<r:date format="%-d %B %Y" />
<r:date for="updated_at" format="%d/%m/%Y" />
<r:date for="now" format="%Y" />
```

They give "5 January 2027", when the page was last changed, and this year. `%d` is the day, `%-d` the day without a leading zero, `%B` the month's name, `%m` its number and `%Y` the year. The page's time zone is the site's setting `local.timezone`.

## Showing something until a date, or after it
<!-- also: expire notice temporary event past until -->

`<r:if_date_later than="today">` and its relations compare the page's own date with a day. To show a notice only until a certain day, there's no tag in Radiant itself. Use a page with an **Expires on** date, with the Scheduler extension.

## A page of questions and answers (FAQ)
<!-- also: faqs help accordion -->

Make a page for each question below the FAQ page, with the question as the title and the answer as the body. On the FAQ page:

```html
<ul>
  <r:children:each><li><a href="#<r:slug />"><r:title /></a></li></r:children:each>
</ul>
<r:children:each>
  <h2 id="<r:slug />"><r:title /></h2>
  <r:content />
</r:children:each>
```

## A sitemap page
<!-- also: google search engine xml submit index seo -->

For visitors, list the pages in levels. Repeat the inner list for as many levels as the site has:

```html
<ul>
  <r:find path="/">
    <r:children:each>
      <li><r:link />
        <r:if_children><ul><r:children:each><li><r:link /></li></r:children:each></ul></r:if_children>
      </li>
    </r:children:each>
  </r:find>
</ul>
```

For search engines, make a layout with the content type `application/xml` and a page with the slug `sitemap.xml` that uses it. Put this in the layout, again with a list inside for each level:

```html
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <r:find path="/">
    <url><loc>https://<r:site:host /><r:path /></loc></url>
    <r:children:each><url><loc>https://<r:site:host /><r:path /></loc></url>
      <r:children:each><url><loc>https://<r:site:host /><r:path /></loc></url></r:children:each>
    </r:children:each>
  </r:find>
</urlset>
```

It needs the setting **Site domain** (`site.host`), without `https://`. It lists every published page, including any that only some readers may open.

## An RSS feed of the news
<!-- also: subscribe reader atom podcast feed -->

Make a layout with the content type `application/rss+xml`, and a page with the slug `feed.xml` that uses it. In the layout:

```html
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <title><r:site:title /></title>
    <link>https://<r:site:host />/</link>
    <description>News from <r:site:title /></description>
    <r:find path="/news/">
      <r:children:each by="published_at" order="desc" limit="20">
        <item>
          <title><r:escape_html><r:title /></r:escape_html></title>
          <link>https://<r:site:host /><r:path /></link>
          <guid>https://<r:site:host /><r:path /></guid>
          <pubDate><r:date format="%a, %d %b %Y %H:%M:%S %z" /></pubDate>
          <description><r:escape_html><r:content /></r:escape_html></description>
        </item>
      </r:children:each>
    </r:find>
  </channel>
</rss>
```

Set **Site domain** (`site.host`) in the settings first. Old recipes write the date with `format="rfc1123"` or `<r:rfc1123_date />`. At present both give an error page on a server with Ruby 4. Tell browsers about the feed in the site's main layout with `<link rel="alternate" type="application/rss+xml" href="/feed.xml">`.

## Using Radiant as a blog
<!-- also: post article comment category archive -->

Make a page called Blog and put each post on a page below it. List the posts on the Blog page as in "The latest news", with `paginated="true"`. `<r:author />` shows the name of the user who made the page. There are no comments or post categories in Radiant itself.

## A contact form
<!-- also: email enquiry message send visitor submit contact us -->

Radiant itself has no forms that send email. The Mailer extension adds them: the page has a part called `mailer` that says who the form goes to, and tags beginning `<r:mailer:` for the form. Read that extension's help for the details. Changing who gets the email means changing the `mailer` part.

## Showing something only to people who are signed in, or to members
<!-- also: private login logged hide restrict reader group password protect -->

Radiant itself doesn't have visitors who sign in. The Reader extension adds them, with groups, and pages that only some groups can open. Look at its tags, such as `r:if_reader`, and at the membership manual if the site has the membership manager. Tags only change what a page shows. For something private, limit the page itself:

1. An administrator makes a group under **Readers**, **Groups**, **New Group**, and adds the people to it.
2. On the page's edit screen, press **Open** under **Access**, beside **Published On**. Access is there only once the site has a group.
3. Tick the group, press **Set access**, then save the page.

The page then says **Restricted**. Visitors are asked to sign in, and pages below it are limited too. To open it again, untick the group and save.

## Hiding a note in a page
<!-- also: comment reminder invisible -->

What's inside `<r:hide>...</r:hide>` never reaches visitors. An HTML comment does, in the page's source.

## Showing a tag as text instead of running it
<!-- also: escape example literal -->

Write `&lt;r:title /&gt;` in place of `<r:title />`.

## Changing something in every page at once
<!-- also: find replace bulk mass everywhere rename -->

With the Find and Replace extension, designers and administrators can search all pages, layouts and snippets and replace text in the ones they choose, under **Content → Find/Replace**. There's no undo, so ask for a backup first. Without it, search for the pages and change each one.
