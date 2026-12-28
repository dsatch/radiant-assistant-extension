# Pages

## What a page is made of
<!-- also: tab tabs anatomy -->

A page has a title, a slug, a breadcrumb, one or more parts, some fields, a layout, a page type and a status. All of them are on the page's edit screen. Open **Content → Pages** and click the page's title.

- **Parts** are the tabs, such as body and extended. Each holds text.
- **More**, under the title, opens the slug, the breadcrumb and the fields, such as Keywords and Description.
- **Layout, Page Type and Status** are below the text.

## Adding a page
<!-- also: create new make start -->

In **Content → Pages**, find the page the new one belongs under and press **Add Child** on its row. If a menu opens, choose **Page** unless you need a special page type. Type a title, write the body, choose a status and press **Create Page**.

A new page starts as a draft unless the site's default page status says otherwise, so visitors can't see it until its status is Published.

A site has one home page, at the top of the tree. Every other page is below it.

## Changing a page's address (the slug)
<!-- also: url link web rename path redirect shorten -->

A page's address is its own slug after the slugs of the pages above it. A page with the slug `contact` under `about` is at `/about/contact/`.

To change it, open the page, press **More** under the title and change the slug. Letters, numbers, `-`, `_` and `.` are allowed. Two pages under the same parent can't have the same slug.

While you type the title of a new page, the slug and breadcrumb follow it. On an existing page they follow only while they still match the title.

Changing a slug, or moving a page, changes the address of every page below it too. Radiant doesn't send visitors on from the old address, so links to it stop working. Search the site's pages for the old address and change those links. Capital letters matter in addresses.

## Publishing a page: what each status means
<!-- also: live visible invisible unpublish offline status draft review -->

| Status | On the live site |
|---|---|
| Draft | Not shown |
| Reviewed | Not shown. A label for "checked, but not published yet" |
| Scheduled | Not shown until its date. Radiant sets this itself |
| Published | Shown |
| Hidden | Not shown, not even at its own address |

Hidden isn't "shown but left out of menus". To keep a published page out of a menu, see "Leaving a page out of a menu".

A published page below a draft or hidden page still works at its own address. To take a whole section down, change every page in it.

## Scheduling a page to appear later
<!-- also: publish future go live date time automatic embargo timed announcement release tomorrow midnight -->

A published page whose **Published On** date is in the future becomes Scheduled. It appears after that date begins, in the site's time zone, once somebody has opened the home page. Until then its address gives "page not found".

The **Published On** box shows only when you edit a page that's already published or scheduled. So for a new page: save it as Published, then open it again, change the date and save. Visitors could see it in between. To avoid that, prepare it with only a line of text, or ask whether the site has the Scheduler extension.

With the Scheduler extension, a page has **Appears on** and **Expires on** dates under **More**. These work from the start and can also take a page down on a day.

## Changing a page's date
<!-- also: published backdate day -->

Open a published page and change **Published On**, next to the status. Write the date like `January 5, 2027`. `<r:date />` shows this date, and lists of news are often sorted by it.

## Moving a page to a different section
<!-- also: parent put under relocate tree -->

In **Content → Pages**, move a page to a different section by dragging it. Drag the page by the handle beside its title and drop it on the middle of the page it should go under. Pages below it move with it, and all their addresses change.

It isn't allowed when the new parent already has a page with that slug, when you drop a page into its own branch, or when the new parent's page type doesn't allow it.

With the page copy extension, there's also a **Move** link that asks where to put the page, which is easier with a long tree or without a mouse.

## Changing the order of pages
<!-- also: sort reorder arrange sequence position menu wrong first -->

In **Content → Pages**, drag a page by its handle to the top or bottom edge of another page's row, or use the up and down arrows on its row. Menus made with `<r:children:each>` follow the same order.

This works while the setting **Child page order** (`defaults.page.child_order`) is `position`. A site upgraded from an old Radiant may not have it set. Its lists then go by publishing date, oldest first, whatever order you drag pages into. An administrator can choose `position` under **Settings → General → Edit Configuration**. That changes every list on the site that doesn't say its own order, so check the menus afterwards.

## Deleting a page
<!-- also: remove undo restore recover trash delete back -->

Press **Remove** on the page's row. The next screen lists the page and every page below it, and all of them are deleted. There's no undo and no bin, so a page deleted by mistake can only come back from a backup of the database. If you aren't sure, set the page's status to Draft instead.

## Previewing a page before publishing
<!-- also: check look draft show colleague test try out -->

Press **Preview** on the edit screen. It shows the page as it would look with your changes, without saving them. From there you can save, or go back to the editor.

To let others look at drafts, a site can have a development address, set as **Dev site domain** (`dev.host`) in the settings. An address that begins with `dev.` works too, if it's been set up to reach the site. It shows drafts, hidden and scheduled pages to anybody who knows the address, so it isn't private.

## Adding a part to a page, such as a sidebar
<!-- also: tab column extra area block section -->

Press the **+** beside the tabs, type the part's name and press **Add Part**. The name has to match what the layout asks for: `<r:content part="sidebar" />` shows a part called exactly `sidebar`.

A part shows on the site only if the layout, or another part, has a tag for it.

New pages start with the parts listed in the setting **Page parts** (`defaults.page.parts`).

## Removing a part from a page
<!-- also: delete tab column -->

The page editor has no button for this at present. Emptying the part is usually enough. An empty part still counts as there: `<r:if_content part="sidebar">` still shows its contents, and `inherit="true"` finds the empty part and stops looking further up. If that matters, a developer can delete the part.

## Fields: keywords, description and your own
<!-- also: seo meta google search engine custom property summary results -->

Press **More** on the edit screen to see a page's fields. The **+** beside a field adds another, and the **-** removes it. A field holds one short line, up to 200 characters.

Show a field with `<r:field name="Description" />`. Show something only when a field is there with `<r:if_field name="Author">...</r:if_field>`. New pages start with the fields listed in the setting **Page fields** (`defaults.page.fields`).

## Two people editing the same page
<!-- also: conflict modified loaded lose overwrite somebody else version history colleague both saved -->

If somebody else changed the page while you were editing it, Radiant won't let the second save wipe out the first. The second person is told that the page has been changed since they opened it. They should copy their text somewhere safe, open the page again and put their changes in. There's no history of earlier versions.

## Making a "page not found" page (404)
<!-- also: missing wrong address error broken link custom links message -->

This is the page for error 404. Add a page under the home page with the page type **File Not Found**, and publish it. Visitors see it for any address that doesn't exist, in the site's own layout. `<r:attempted_url />` in it shows the address they tried. One further down the tree covers only its own section.
