# Pennysleeve for iPhone

A real iPhone app project. The scanner and card list are inside it. Card pictures and sold prices load from the internet.

## Build it (needs a Mac with Xcode, or an online Mac build service)
0. In the main folder run `node phone/build.js` once.
1. In this folder run `npm install`, then `npx cap sync ios`.
2. Run `npx cap open ios`.
3. In Xcode choose your Apple developer team under Signing, and change the bundle id if `app.pennysleeve.cards` is taken.
4. Run it on an iPhone. For TestFlight or the App Store: Product > Archive > Distribute.

## Before it goes in the App Store
- Get permission or a paid plan that allows commercial use for prices. The TCGplayer data here comes from TCGCSV.
- Get permission for the card pictures, or take them out. Do not use Pokemon names or art in the app's icon or title.
- Add a privacy policy link and a support link. Photos never leave the phone, and nothing is collected.
- Say in the app that it is not connected with Nintendo, The Pokemon Company or TCGplayer.

## New cards and prices
The card list is fixed when the app is built. To refresh it: `node phone/build.js`, then `npx cap sync ios`.
