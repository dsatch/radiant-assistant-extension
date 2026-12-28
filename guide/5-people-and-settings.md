# People and settings

## What each role can do
<!-- also: permission editor admin access allowed see layouts menu compared -->

| | Pages | Layouts, snippets, stylesheets | Users, extensions, changing settings |
|---|---|---|---|
| No role ticked (an editor) | Yes, all of them | No | No |
| Designer | Yes | Yes | No |
| Administrator | Yes | Yes | Yes |

An editor can change, publish and delete every page. With the Page Reader Group Permissions extension, people without a role can be limited to the pages of their own groups.

Somebody who can't see the Layouts menu, or Users, doesn't have the role for it. Everybody can change their own name, email, password and language under **Settings → Personal**.

## Adding somebody who can edit the site
<!-- also: user login account new person staff volunteer secretary invite access -->

To let someone edit the site, an administrator opens **Settings → Users** and presses **New User**. Fill in a name, a username of at least three characters and a password, and tick **Admin** or **Designer** if they need it. Radiant doesn't email them, so tell them their username and password safely, and ask them to change the password.

## Making somebody a designer, or taking it away
<!-- also: role user permission tick promote admin -->

Tick **Designer** when you add the person. At present, a change to that box on an existing user isn't saved. A developer can change it, or an administrator can add the person again with a new username. The **Admin** box does save. Don't untick **Admin** on your own login: at present Radiant doesn't stop you, and another administrator would have to give it back.

## Somebody has forgotten their password
<!-- also: reset lost forgot locked sign in -->

An administrator opens **Settings → Users**, chooses the person, types a new password and saves. There's no "forgot my password" link on the sign-in page. The setting **Allow password reset** doesn't do anything in Radiant 8 yet.

If the only administrator has lost theirs, somebody with access to the server has to set it:

    bin/rails runner 'User.find_by(login: "admin").update!(password: "...", password_confirmation: "...")'

These are logins for the admin area. Readers or members who sign in to the site itself are separate, and the Reader extension's help covers them.

## Being signed out often
<!-- also: session log out timeout remember -->

Signing in lasts until the browser is closed. **Remember me in this browser** doesn't do anything in Radiant 8 yet.

## Removing a user
<!-- also: delete person account left leaver -->

**Settings → Users → Remove**. Their pages stay. You can't remove yourself.

## The site's settings
<!-- also: configuration options preferences general title name -->

Everybody can see them under **Settings → General**. Administrators change them with **Edit Configuration**.

| Setting | What it's for |
|---|---|
| Site title (`site.title`) | What `<r:site:title />` shows |
| Site domain (`site.host`) | What `<r:site:host />` shows, for feeds and sitemaps. No `https://` |
| Dev site domain (`dev.host`) | An address that shows unpublished pages too |
| Local timezone (`local.timezone`) | For dates, and when scheduled pages appear |
| Default language (`defaults.locale`) | The admin's language, for people who haven't chosen one |
| Page parts, page fields, page status, page filter | What a new page starts with |
| Child page order (`defaults.page.child_order`) | How pages are listed: `position`, `published_at` or `title` |

Extensions add their own, here or on their own pages.

## Changing the admin's language
<!-- also: translate translation german dutch locale -->

Under **Settings → Personal**, choose a language. It changes the admin area, not the site. Languages other than English come from language pack extensions.

## Changing the name at the top of the admin
<!-- also: title logo header brand -->

That's the setting `admin.title`. It isn't on the settings page yet, so a developer has to change it.
