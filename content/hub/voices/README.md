# What the lobby's characters say

`lines.json` holds the speech bubbles: `anyone` is shared by all five, and `frog`, `wizard`, `lady`, `sage` and
`mouse` have their own. `laters` is what the wizard says before he goes up in
flames. `hurt` is for when one is shot, and `back` for when it returns from the dead.

To keep a shared line from one of them, list it under their name with `_skips`, as `sage_skips` does.

`lady_often` is what she says every other time; the others can have one too.

Recordings (.wav, .ogg or .mp3) go in the folder of whoever says them. Name one after its line, such as
`Top of the morning to you.wav` or `Bush did 911.wav`, and the two go together (capitals and punctuation do not matter).
A recording with any other name plays without a bubble. A line without one gets little chirps instead. Everything is picked up the next time the lobby opens.

- They speak when a player walks up to them, and now and then to themselves when someone is in earshot.
- Every line is used once before any repeats, nobody says what another has just said, and only one of them talks at a time.
- Trim the silence off both ends. Aim for about as loud as the game's own sounds.
