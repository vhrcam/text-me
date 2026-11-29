# text me

A Mac app that finds the businesses texting you ads and unsubscribes you by replying STOP for you.

![text me in demo mode](docs/screenshot.png)

## What it does

- Reads the texts that sync from your iPhone to your Mac and finds the businesses in them: short codes, toll-free numbers, and regular numbers that say things like "Reply STOP to opt out."
- Sorts them into folders: **Ads**, **Alerts** (login codes, deliveries, bank and flight updates), **Stopped** and **Kept**.
- Sends STOP to one sender, or to everything in Ads at once. It goes out through the Messages app, the same as if you typed it.
- Watches for the "you've been unsubscribed" reply and flags anyone who keeps texting after a STOP.
- Senders that have ever sent a login code stay in Alerts, so Stop all never cuts off your verification codes.
- Keep any sender you still want to hear from and it stays out of the way.

Everything happens on your Mac. There's no account and no server, and your texts never leave the computer.

## What you need

- A Mac on macOS 15 or later, with Xcode to build it
- Your iPhone texts syncing to the Mac. On the iPhone:
  - Settings > Apps > Messages > Text Message Forwarding: turn on this Mac (needed to send STOP)
  - Settings > your name > iCloud > Messages in iCloud: on (brings over older texts)

## Run it

1. Open `TextMe.xcodeproj` in Xcode. (If you change `project.yml`, run `xcodegen generate` first.)
2. Pick the **TextMe** scheme and press Run.
3. The first time, text me asks for **Full Disk Access** so it can read the Messages database. Click Open Settings, turn on text me, then come back.
4. The first time you send STOP, macOS asks whether text me can control Messages. Click Allow.

### Try it without your real texts

Demo mode fills the app with made-up businesses and never texts anyone. In Xcode, go to Product > Scheme > Edit Scheme > Run > Arguments and add `-demo YES`.

## How it works

- **Reading:** opens `~/Library/Messages/chat.db` read-only and looks at one-on-one chats. Chats where you've sent a lot of texts (real people) are skipped. Newer macOS stores message text inside `attributedBody`, so that gets decoded too.
- **Sorting:** pattern matching on the texts themselves. Opt-out wording marks a business, and words like "verification code," "delivered" or "% off" decide between Alerts and Ads. The brand name comes from how most marketing texts start ("Brand: ...").
- **Sending:** AppleScript tells Messages to send STOP to that conversation. Carrier rules require businesses to honor STOP.
- **Watching:** checks every couple of seconds whether Messages has added a text, and rescans only when it has.

## Tests

```
xcodebuild test -project TextMe.xcodeproj -scheme TextMe -destination 'platform=macOS'
```

## Credits

Pixel font: [Departure Mono](https://departuremono.com) by Helena Zhang, under the SIL Open Font License.
