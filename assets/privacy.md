# Privacy policy for FeFu

Last changed on 26 December 2026.

FeFu shows a digital lung that breathes your air and shares your smoking habits. For that it needs some data about you. This page says which data, why, where it goes and how you delete it.

In short: FeFu has no ads and sells nothing about you. It does not measure how you use the app, and sends no crash reports. If you buy a lung, the store of your phone takes the payment, and we never see your name or your card. You can take a copy of your data or delete all of it in Settings.

FeFu is for people aged 18 and over.

## What FeFu keeps about you

You enter most of this yourself:

- **Your age,** which is the age your lung starts at.
- **Your smoking:** how many cigarettes on a usual day, each one you log and when, and your answers about smoke-free days. If you enter it, also what set off a cigarette and what a pack costs you.
- **Your cravings:** when you ask for help with one, which help you see, and how you say it ended.
- **Your habits:** hours outside, an air purifier, days with an N95, breathing sessions.
- **Your plan,** steps, goals and milestones, and what you want to do instead of smoking, in your own words if you like.
- **Your places:** each city you pick and each rough area you were in with the app open, and when. The lung needs them to know the air it has breathed.
- **Your settings,** and the names of your lungs.
- **What you paid for a lung,** if you did: which item, when, and whether its lung has died.
- **A random number for each device,** so that only one of them sets the place.

What you say about smoking and cravings is information about your health. It is used only to work out how your lung is doing, to help you with a craving, to show what you have saved, to plan with you, and to remind you.

Everything FeFu shows is an estimate and not medical advice.

## Your location

- FeFu uses only your rough area, a square about 11 km across, and looks it up only while the app is open. On Android it cannot see more than a rough position. Other devices can give it a finer one, which it rounds at once. Only the rough area is stored or sent to our server.
- It asks first. You can say no and pick a city by hand.
- Your device or browser finds its position with its own location service, for example Google’s, Apple’s or Microsoft’s. Phones and Macs also ask Google or Apple which country the rough area is in, for the right AQI scale, quitline and currency.

## Where your data is

- **On your device.** Everything is there, and FeFu works from it.
- **On our server,** as a backup and for the air alerts. It is run by Supabase, in Mumbai, India. All data travels encrypted.

You need no name, email address or password. FeFu makes a hidden account for you with a random number. Supabase notes with it when you connected, from which internet address and with what kind of device.

## Signing in with Google

This is optional and not offered everywhere. If you do it, Google gives our server your name, your email address, the web address of your profile picture and the number of your Google account. They are used only to find your lung again on a new phone. Google learns that you use FeFu, but nothing about your lung or your smoking.

## Bad-air alerts

If you allow notifications, our server can tell you when the air is much worse than in the last week. These alerts are on until you switch them off in Settings. They need:

- **An address for your phone,** a random number from Firebase, a service of Google. Our server keeps it, with the day of the last alert, the days with no room for one, and the day the app last asked for alerts.
- **Your last place,** which the server has already.

Google delivers the message, on an iPhone together with Apple, and so sees its words, such as “Today’s air in Delhi is like 6 cigarettes”. That is about the air. It never says anything about your smoking or your lung.

If you switch the alerts off, the address is deleted, here and at Google. All other notifications are made on your phone, and nobody else sees them.

## Buying a lung

Where FeFu sells lungs, Google Play or Apple’s App Store takes the payment, by their own rules. They know who you are and what you bought. We do not get your name, your address or your card from them.

Our server asks the store whether a payment is real and whether it was given back. For each payment it keeps the store’s number for it, the item, when it was made, a random number that ties together what one store account has bought, and whether its lung has died or was replaced for free. The store does not learn anything about your lung or your smoking, except that a later lung is only for sale after an earlier one died.

**This is kept when you delete your data,** but no longer says whose it was. Without it “Restore purchase” could not bring back what you paid for, and a lung that died could come back for free. The purchase itself also stays with the store.

## Giving or getting a lung

If you buy a lung for someone else, our server makes a code for it. With the payment it keeps that code and whether it was used, for as long as the gift can be used, so for good. You do not tell us who it is for. Your message is only on the picture: it is not sent to our server. The picture stays on your phone as said under “Pictures you share”.

If you use a code, our server keeps when that was, what became of the lung, and a second code that is only for you, to bring the lung back on a new phone. Whoever gave you the gift can see that it was used, but not by whom, and nothing about your lung.

**A gift still works after its giver deletes their data.** Then it no longer says whose it was, and the giver cannot see it any more. If the receiver deletes theirs, only the second code can bring the lung back.

The link on a gift opens a page on the web. The code in it stays in the browser, but like every web page it can see your internet address.

## Pictures you share

You can share a picture of your progress, a milestone, your week or a comparison. It is made on your device. You see it first, and your city, your cigarettes and your lung’s name are on it only if you turn them on. A comparison also says what it is about, for example “What if I smoked less?”. It goes only to the app or person you pick, and what they do with it is up to them. Where the share menu does not open, as in some browsers, it is saved as a file instead. FeFu does not send it anywhere, and does not note that you shared it. The last picture stays in FeFu’s temporary files until you share another one or delete your data.

## Who receives data

- **Supabase** runs our server and stores what is listed above.
- **Open-Meteo** gives us the air quality and finds cities. Our server sends it the square of about 11 km, or the city name you typed, but nothing about who asked. It deletes its logs after 90 days.
- **Google Firebase** delivers the air alerts, on phones where they are on.
- **Google,** if you sign in with it.
- **Google Play or Apple,** if you buy a lung: our server names the payment it asks about.
- **The location service of your device or browser,** for your position and country, as said above.
- **Google,** if you use FeFu in a web browser: the browser loads parts of the app and its letters from Google’s servers, which see your internet address.

Nobody else gets your data. It is never sold and never used for ads.

## How long it is kept

- Your data stays until you delete it. FeFu needs all of it, because your lung is worked out from its whole life.
- How many times you asked for new air is counted each day, to protect the server. The count is deleted on a later day, as soon as anyone asks for air.
- Supabase keeps technical logs, which can hold your internet address, for about a day.
- What is kept about a payment or a gift stays, because a lung is yours for as long as it lives. So does the store’s own list of what you bought.
- How many payments were checked for you is counted each day, to protect the server, and deleted on a later day.
- The phone’s address for alerts is deleted when you switch them off. Our server also deletes it after 270 days without opening FeFu. Google can take up to 180 days to remove it from its systems.
- The air of each square stays on our server. It does not say who asked for it.

## Take a copy, or delete everything

- **Copy:** Settings, Your data, Export my data. You get one file that any spreadsheet opens. FeFu keeps no copy of it, so the file stays wherever you put it, until you delete it yourself.
- **Delete:** Settings, Your data, Delete my data. This deletes everything on this device and on our server, with your account. It cannot be undone. What is left are the technical logs, for about a day, the alert address, until Google has removed it, and payments without your account, as said under “Buying a lung” and “Giving or getting a lung”.
- **Settings is not always there.** After some days away FeFu first asks how they were. After a lung’s death, Settings comes back once you start a new lung or choose “Not now”.
- **Other devices** keep their own copy. Delete it on each one.
- **If this device is signed out of Google** while your lung is saved there, sign in first. Otherwise only the copy on this device is deleted.
- **If you removed the app** without deleting first, your data is still on our server. Google also keeps the alert address, because only the app can delete it: switch the alerts off before you remove FeFu. If you had signed in with Google, install FeFu again, sign in, and delete your data there. Otherwise write to us. We need the number of your hidden account, which is in the exported file. Without it we cannot tell which data is yours.
- Backups of an iPhone or a computer, such as iCloud or OneDrive, can hold a copy of FeFu’s data. You delete it there.

## Your rights

You can ask what we have about you, have it corrected or deleted, and take it with you. You can change your mind at any time about location and notifications. FeFu has no way to sign out of Google again without deleting everything. Depending on where you live, you can also complain to the data protection authority of your country.

## Changes

If FeFu starts to use data in another way, this page changes first, and the date at the top with it.

## Who is responsible, and how to reach us

FeFu is made by [name to be added]. Write to [address to be added] with any question about your data.
