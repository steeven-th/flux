# Spaces

Each space has its own tabs, pinned tiles and profile, and its own look.

## Switching spaces

Click a space at the bottom of the sidebar, press ⌃1 to ⌃9, or swipe two fingers left or right over
the sidebar. The sidebar follows the fingers and moves to the next or previous space once they let
go far or fast enough.

## Customizing a space

Right-click a space at the bottom of the sidebar and choose Customize Space…. The window shows the
new look while you choose it, as Arc did:

- **Name**, and an **emoji** or an SF Symbol for the icon.
- **Color**: one of the eight presets, or any other from the color well. It tints the window and
  is the space's color for its icon.
- **Intensity**: how strongly the color tints the window, from a hint to a vivid one.
- **Gradient**: up to two more colors, and the dial sets the direction they blend in. The first
  color stays the space's own.
- **Grain**: a film grain over the color, as on paper.
- **Appearance**: System follows the Mac, or the space stays light or dark. It sets the window,
  its sidebar and menus. Pages keep following the Mac, as in Arc, and a private window is always
  dark.
- **Shuffle** picks colors, a direction and an intensity at random, which keep text easy to read.
  It keeps the grain and the appearance.

Save keeps the new look, and Cancel or Escape brings the old one back. Clicking away from the
editor after a change asks whether to save it.

The look is kept as JSON in the space's `theme` column of `Flux.sqlite`, next to its `color`, which
older versions of Flux read.

## Exporting spaces

File > Export Spaces… saves the spaces you check to a `.fluxspaces` file, and right-clicking a
space at the bottom of the sidebar and choosing Export Space… saves that one. The file keeps each
space's name, icon and look, its pinned tabs and its favorites, with their folders, the names
given to tabs, their icons and the source of live folders. Tabs of Today stay out, and so does
everything kept in the space's profile: history, passwords, sign-ins and extensions.

File > Import Spaces…, or opening the file, adds them back after asking. Each space comes as a new
one with a profile of its own, and live folders fill again from their source.

The file is JSON. `version` goes up when its format changes, and a Flux too old for a file says so
instead of adding part of it. It names the parts of a space as Arc does, as most browsers that
import from Arc follow it: `favorites` holds the icons at the top of the sidebar, Flux's pinned
tabs, and `pinned` holds the tabs below them with their folders, Flux's favorites.

## Sharing a folder or a space

Right-click a folder and choose Share Folder…, or a space and choose Share Space…, to copy a link
to it. Anyone with the link sees its tabs on flux-browser.com/share, in any browser, and Add to Flux
adds them to their own Flux, which asks first and opens none of them. A shared folder goes among the
favorites of the space they choose.

The tabs travel in the link itself: the same JSON as an exported file, without the icons,
compressed with raw DEFLATE and encoded in base64url after the `#`. Browsers never send that part to
the server, so the site stores nothing and needs no account. The link is a copy and doesn't follow
later changes. Very long links can be cut by some apps, and a file works better for many tabs.

Only `http` and `https` addresses become tabs, from a link as from a file. `flux://add#…` is the
same content for Flux itself.

Copy Links, in a folder's menu, copies its tabs as a Markdown list, and as HTML for the apps that
keep links.
