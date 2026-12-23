<div align="center">
    <img src="icon_rounded.png" alt="PrimeFreeBird" width="130" height="130">

  # PrimeFreeBird
  <i>A Twitter/X tweak.</i>

</div>

<br>

| | | |
|:-------------------------:|:-------------------------:|:-------------------------:|
|<img width="1604" alt="Screenshot 1" src="1.png">|<img width="1604" alt="Screenshot 2" src="2.png">|<img width="1604" alt="Screenshot 3" src="3.png">|

## Features

### Liquid Glass

- **Liquid Glass, enabled** — the stock app opts out of iOS 26's redesign; this switches it back on, or keeps the flat look.
- **Soft top bar** — content fades under the top bar instead of a solid band with a line.
- **Bar icons that match** — the settings gear, the search filters and the muted-words icon take the color of Twitter's own bar icons and keep it.
- **Tweet zoom** — a Tweet you open grows out of its place in the timeline instead of sliding in.
- **Glass toasts** — Twitter's toasts take the bottom bar's look.
- **Bottom bar** — labels under the icons, a bar that never shrinks, and a fade under the bar.

### Color theme

- **Any color you want** — a *Custom* swatch beside the six preset colors opens the native iOS picker.
- **Applied everywhere** — the bird, links, @mentions, #hashtags and buttons follow it, and the settings switches too with *Switches* on.
- **Dark shades** — choose System, Dim, Gray or Blackout, and every surface follows: sheets, cells, the search field and the bars.

### Explore &amp; search

- **Per-tab control** — hide any of Explore, Trending, News, Sports or Entertainment, rather than the whole page.
- **Advanced search** — the web's full search form (words, accounts, engagement, dates), native, with results in Twitter's own search.

### Filters

- **One list for everything** — a word, a phrase or an @account; the type is recognized from what you type.
- **Filter by language** — keep only the languages you read; Tweets with no detected language always pass.
- **Quick access from the feed** — an icon in the timeline's top bar adds or removes a filter without leaving your scroll.
- **Filters that expire** — give a word 24 hours, 7 days or 30 days, or keep it for good.
- **Precise by default** — whole-word matching, so "cat" never catches "concatenate".
- **Scope you decide** — filter replies inside conversations too, spare the people you follow, and choose whether Retweets count.
- **A quiet tally** — the page keeps a small count of what it filtered out today.

### Timeline

- **Unlimited timeline tabs** — pin far more lists and topics than Twitter allows, and unlock advanced tabs like Ranked Following.
- **Reading marker** — marks where you were when new Tweets arrive above, on Following.
- **Hide topics** — topic Tweets and the "Topics to follow" carousel both go.
- **Remember Home tab** — Home stays on the tab you last picked instead of going back to For You after 12 hours.
- **Remember last screen** — after five minutes in another app, you come back to the screen you left, not to Home.
- **Smooth refresh** — new Tweets fade in when Home refreshes, after a pull or at launch.

### Media

- **Preload media** — images and videos are ready the moment you scroll to them.
- **Tap to play or pause** — tap a video to start or stop it; the controls come up while paused and clear away during playback.
- **Elapsed time** — full-screen videos show the elapsed and total time instead of the countdown, on the bar and beside the progress line.
- **Drag the progress line** — hold the line under a full-screen video and slide to move through it.
- **Sound left alone** — opening a video no longer turns the sound on, in the timeline or full screen; a speaker button on the bar does that when you want it.
- **Full HD uploads** — send your own videos in 1080p.
- **No mini player** — full-screen videos no longer shrink into a floating player when you drag them away.
- **Background audio kept** — muted videos in the timeline no longer stop your music or podcasts.
- **Play videos once** — short videos stop at the end instead of starting over; GIFs keep looping.
- **Pinch to zoom** — pinch a photo in the timeline to zoom in place, with Twitter's own zoom.

### Tweets

- **Poll results before voting** — each option carries its share of the vote, so you can read a poll without joining it.
- **Hide the Tweet button** — remove the compose button from the timeline.
- **Classic compose button** — or bring back the feather on a colored circle instead of the native "+".

### Profiles

- **Bios in full** — long bios open expanded, with no *Show more* to tap.
- **Open profiles where you want** — land on Replies, Highlights, Articles, Media, Videos or Retweets instead of Tweets.
- **Hide the Videos tab** — alongside the existing switches for Articles and Highlights.
- **Copy profile details** — name, username and profile link up front; bio, location, website, user ID and join date under *More*.

### Reply on the web

- **One-time web login** — sign in once in Settings → Tools; the session is saved on-device and cleared in one tap.
- **Native icon bar** — the composer's toolbar is a real iOS bar that follows the keyboard.

### Elsewhere

- **Grouped settings** — every page is split into labeled groups instead of one long list.
- **Twitter's new settings look** — one switch turns on Twitter's redesigned settings, and PrimeFreeBird's settings follow the same look.
- **Twitter wording** — the bird is back, animated on Home's pull to refresh, with “Tweet” and “Twitter” instead of “Post” and “X”.
- **Menu** — choose which items Twitter's side menu shows.
- **Lock Twitter** — Face ID or the passcode to open the app, with an Unlock button on the lock screen.
- **Lock Chat** — the same lock on Chat alone; unlocking Twitter unlocks Chat too.
- **Hide notifications** — the × on a notification, or the Tweet's menu, hides it; the eye at the top lists what is hidden.
- **Clean screenshots** — an on/off switch for Twitter's screenshot detection.
- **Clean links** — tracking parameters stripped from links you open, copy *or* share, profiles included.
- **Block web ads** — pages opened in Twitter's in-app browser load without their ads, trackers, cookie banners, and pop-ups.
- **Compatibility** — after a Twitter update, a tour of the app checks every option and lists what broke.
- **16 languages** — the settings, the Compatibility page and its tour, translated from English.

## Build

Actions → **Debug PrimeFreeBird** or **Release PrimeFreeBird** → Run workflow with the link to a decrypted X IPA. **Name the app Twitter** and **Apply icon pack** set the branding; **Rebrand X** rebrands an IPA that is already built.

- **Debug PrimeFreeBird**: a test IPA, in the `debug` draft release, replaced at each build
- **Release PrimeFreeBird** (default branch only): the numbered version, with the IPA and debs, in a draft release to publish

The icon pack is `branding/resource-pack.zip`; **Other icon pack link** uses another one.

Release asks for the version and the changelog, its items separated by `;`.

## Credits

- [**BHTwitter**](https://github.com/BandarHL/BHTwitter) by BandarHL — the foundation this is built on.
- The [**NeoFreeBird**](https://github.com/NeoFreeBird) project — the base this fork tracks.
- [**scar**](https://github.com/theacrat/scar) by theacrat — rebuilds the app's icon catalog for the icon pack.
