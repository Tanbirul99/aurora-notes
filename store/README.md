# Google Play listing kit: Aurora Notes

Everything the Play Console asks for, ready to paste or upload.

| Asset | File | Play requirement |
|---|---|---|
| App icon | `icon-512.png` | 512 × 512 PNG |
| Feature graphic | `feature-graphic.png` | 1024 × 500 |
| Phone screenshots | `screenshots/01…07.png` | 2–8 images, 1080 × 1920 (9:16) |
| Privacy policy | `privacy-policy.md` | Must be published at a public web address (see below) |

The screenshots and feature graphic are rendered from the real app screens with demo notes by `flutter test tool/store_art_test.dart`. The icons come from `tool/brand_art_test.dart`. Rerun them after UI changes.

---

## Store listing

**App name** (30 max)
```
Aurora Notes
```

**Short description** (80 max)
```
Glass notes, lists and reminders over a living aurora. Private, no account.
```

**Full description** (4000 max)
```
Aurora Notes is a calm, beautiful place for everything on your mind. Your notes float as frosted glass over a slowly drifting aurora, in light or dark.

WRITE WITHOUT FRICTION
• Notes and checklists that save as you type
• Undo and redo while you edit
• Turn any note into a checklist, and back
• Drag list items to reorder; done items glide away with a little burst of light

STAY ORGANISED
• Pin what matters to the top
• Colour notes green, blue or purple
• Labels to group notes your way
• Swipe a note to archive it; long-press to select several
• Search every note, list and label as you type, with matches highlighted

REMEMBER AT THE RIGHT MOMENT
• Set a reminder on any note: tomorrow morning, next week or any date and time
• Tap the notification to open the note
• Reminders survive restarts

PHOTOS
• Add photos from your gallery or camera to any note

PRIVATE BY DESIGN
• No account, no ads, no tracking, no data collection
• Everything stays on your phone
• Back up all notes, labels and photos to one file whenever you like, and restore it on a new phone

MADE TO FEEL GOOD
• Fluid motion everywhere, with respect for Android's "remove animations" setting
• Readable at large text sizes
• Trash keeps deleted notes for 7 days, just in case
```

**Category:** Productivity
**Tags:** Notes, To-do list, Productivity
**Contains ads:** No
**In-app purchases:** No

---

## App content answers

**Privacy policy:** publish `privacy-policy.md` at a public address and paste the link. Free options include a GitHub Pages page or a Google Sites page. Put your contact email in the last section first.

**Ads:** No, the app contains no ads.

**App access:** All functionality is available without special access. There is no login.

**Content rating questionnaire:** Category "Utility, Productivity, Communication or Other". Answer No to every content question: no violence, sexual content, gambling, drugs, user-to-user chat or sharing, or location sharing. The expected result is Everyone / PEGI 3.

**Target audience:** 13 and over. This keeps the app out of the Families programme, which has extra rules. The app is still fine for younger users.

**Data safety:**
- Does your app collect or share any of the required user data types? **No**
- Is all user data encrypted in transit? Not applicable, because nothing is transmitted.
- Do you provide a way for users to request deletion? Not applicable, because nothing is collected. Uninstalling the app removes all data.

Backups are files that the user saves through Android's own file dialog to a place the user chooses. The developer never receives them, so they don't count as collection.

**Permissions** that Play may ask about:
- `SCHEDULE_EXACT_ALARM` needs no declaration form. Only `USE_EXACT_ALARM` needs one, and the app does not use it. The app asks the user before relying on exact alarms.
- `POST_NOTIFICATIONS` and `RECEIVE_BOOT_COMPLETED` are used for reminders.

---

## Release steps

1. **Create your upload key** (once). Run this in PowerShell and choose a password:
   ```powershell
   & "E:\Mobile App Project\aurora_notes\tool\create-upload-key.ps1"
   ```
   It creates `E:\Mobile App Project\keys\aurora-upload.jks` and `android\key.properties`. **Back up both the .jks file and the password.** Neither goes into git.
2. **Build the bundle:**
   ```powershell
   cd "E:\Mobile App Project\aurora_notes"; flutter build appbundle --release
   ```
   Output: `build\app\outputs\bundle\release\app-release.aab`
3. **Play Console** (play.google.com/console): create the app, fill in "App content" using the answers above, upload the store listing assets, then upload the `.aab` to a testing track.
   - New **personal** developer accounts must run a closed test with at least 12 testers for 14 days before they can publish to production.
   - Keep **Play App Signing** on, which is the default. Google holds the app signing key, and your upload key can be reset if it's lost.
4. **For each update**, raise `version:` in `pubspec.yaml` (for example `1.0.1+2`; the number after `+` must always go up), then rebuild.
