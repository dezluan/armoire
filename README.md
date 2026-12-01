<img src="icon-preview.png" alt="Armoire icon" width="128" align="right">

# Armoire

A menu bar launcher for Claude artifact apps: open, close and group them from one menu.

[![Latest release](https://img.shields.io/github/v/release/dezluan/armoire)](https://github.com/dezluan/armoire/releases/latest)
[![Changelog](https://img.shields.io/badge/changelog-what%27s%20new-informational)](CHANGELOG.md)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![Apple silicon and Intel](https://img.shields.io/badge/arch-Apple%20silicon%20%7C%20Intel-lightgrey)
[![Licence: all rights reserved](https://img.shields.io/badge/licence-all%20rights%20reserved-lightgrey)](LICENSE)

<p>
  <img src="docs/menu.png" alt="Armoire's menu: apps listed under Work, Personal and Other, each with an open and a close button, and a green dot on the open ones" width="308">
  &nbsp;&nbsp;
  <img src="docs/groups.png" alt="The Groups submenu: ticking apps into the Work group, with Open All, Close All, Rename, Move Up and Delete Group" width="600">
</p>
<p>
  <img src="docs/not-installed.png" alt="The Not Installed submenu: a search for 'plan' narrows the artifacts without an app to four, each with an Open button" width="650">
</p>

<sub>Screenshots use example apps and artifacts.</sub>

## Download

**What's new:** see the [changelog](CHANGELOG.md) for every version.

1. Download **Armoire.zip** from the [latest release](https://github.com/dezluan/armoire/releases/latest)
   and unzip it. Each release lists its SHA-256 checksum, if you want to check the download.
2. Move **Armoire.app** to your Applications folder.
3. The first time you open it, **right-click → Open**, then **Open** again. Armoire isn't
   notarised by Apple, so macOS asks once. If macOS still blocks it, go to **System
   Settings → Privacy & Security** and click **Open Anyway**.
4. A closet icon appears in your menu bar. To start Armoire automatically, choose **Open at
   Login** from its menu.

It needs macOS 13 or later, on Apple silicon or Intel, and the Claude desktop app with at least
one artifact installed as an app.

## Why I built it

I build a lot of artifacts in Claude. They aren't throwaway answers: most of them are
resources and tools I come back to every week. Some are trackers, some are reference pages,
some are small working apps I rely on. Claude can now install an artifact as a native Mac app,
which made them feel like real tools. But the more I installed, the harder they became to find
and manage.

## The problem

- **Finding the right artifact takes too long.** Inside Claude, an artifact sits in the
  conversation that produced it or in a long gallery list. To reach a tool I use every day, I
  have to remember where it lives and dig for it.
- **Installed apps scatter across my Mac.** Each one is a separate app in its own folder. If I
  pin them, they crowd my Dock. If I don't, I'm back to searching.
- **There's no way to organise them by what I'm working on.** My artifacts cluster around
  projects and roles, but Claude and the Dock both show them as one flat list.
- **Managing what's open is manual.** When I switch context, I open and close the related
  tools one at a time.

## What Armoire does

- **One place for all of them.** A single closet icon in the menu bar lists every installed
  artifact app, with its icon. New installs appear automatically, and removed ones disappear.
- **Open, switch and close in one click.** Every app row has its own open and close buttons,
  and a green dot marks the apps that are open. Clicking a row opens the app or brings it to
  the front; Close All shuts every app down at once.
- **Install the rest.** The **Not Installed** submenu lists the artifacts in your claude.ai
  gallery that don't have an app yet, with a search field that filters as you type. **Open**
  takes you to the artifact in the Claude app, where you choose **Install as App…**.
- **Groups that match how I work.** I can make groups such as one per project or workflow and
  tick apps into them. An app can sit in several groups. The menu lists apps under their group
  headings.
- **Whole workspaces at once.** Each group has Open All and Close All, so switching context
  means opening or closing that context's tools in one go.
- **Out of the way.** It lives in the menu bar instead of the Dock, starts at login, and opens
  with the number keys 1 to 9.

## The value

- **Time:** reaching a tool takes one click from the menu bar, without searching
  conversations or Finder.
- **Focus:** my Dock stays clean, and only the tools for my current context are open.
- **Higher return on my artifacts:** tools I can find are tools I keep using. That makes
  building good artifacts worth more.
- **Structure as the collection grows:** groups keep my artifacts manageable whether I have
  ten or a hundred.

## Limits

- An artifact app still shows its own Dock icon while it's open. Claude seals each installed
  app, so changing it to hide the icon makes Claude refuse to open it.
- Armoire is ad-hoc signed and not notarised, so macOS asks before you open it the first time.
- It reads `~/Applications/Claude Apps` and `/Applications/Claude Apps`, which is where
  Claude installs artifact apps, and Claude's list of installed apps. It never modifies them.
- The **Not Installed** list is the only part that goes online. It needs you to sign in to
  claude.ai in Armoire's own sign-in window; Armoire never reads the Claude app's cookies or
  passwords. It then loads your artifact gallery page in the background, at most every 15
  minutes while you use the menu, and reads the list off that page. It talks to claude.ai
  only. If claude.ai changes its gallery page, the list can stop updating until Armoire is
  updated. **Sign Out of claude.ai** removes the session.
- Armoire can't install an artifact by itself. Claude installs an app only when you click
  **Install as App…** in Claude and confirm its name, so **Open** takes you there.

## Using it

Click the closet icon in the menu bar:

| What | Where |
|---|---|
| Open an app or bring it to the front | Click it, its ↗ button, or press 1–9 |
| Close an app | Its ⊗ button (the menu stays open, so you can close several) |
| Close every app | **Close All Apps** |
| Install an artifact that has no app yet | **Not Installed**, type to search, **Open**, then **Install as App…** in Claude (sign in to claude.ai first) |
| Create a group | **Groups → New Group…** |
| Add an app to a group or remove it | **Groups → *group*** and click the app (✓ means it's in) |
| Open or close a whole group | **Groups → *group* → Open All / Close All** |
| Rename, reorder or delete a group | **Groups → *group* → Rename… / Move Up / Delete Group** |
| Start Armoire at login | **Open at Login** |

Groups are saved in `~/Library/Application Support/Armoire/groups.json`, and the cached
Not Installed list in `catalog.json` next to it. Each app is stored by
its file name, which, unlike the app's internal ID, stays the same when you reinstall it.

## Feedback

- Found a bug or have an idea? [Open an issue](https://github.com/dezluan/armoire/issues/new/choose).
- Security problem? Report it privately; see [SECURITY.md](SECURITY.md).
- Pull requests aren't accepted; see [CONTRIBUTING.md](CONTRIBUTING.md).
- What changed in each version: [CHANGELOG.md](CHANGELOG.md).

## Licence

© 2026 Dez-Luan. All rights reserved. You may download and use the released app. The source is
public to read, but you may not copy, modify or redistribute it. See [LICENSE](LICENSE).

Armoire is an independent project. It isn't made, endorsed or supported by Anthropic.
"Claude" is a trademark of Anthropic and is used here only to say what Armoire works with.
