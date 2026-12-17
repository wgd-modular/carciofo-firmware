# Knock on Wood

A physically modelled percussion voice for Carciofo. It generates a strike
and the resonances it excites, from wooden knocks and soft mallet hits to
ringing struck strings.

## Controls

| Control | What it does |
| --- | --- |
| P1 | Pitch |
| P2 | Softness |
| P3 | Strike Position |
| P4 | Decay |
| CV1 | Trigger |
| CV2 | Decay |
| B1 | Tap for a hit. |
| B2 | Tap for the next patch. Hold to map CV2. |
| Audio outputs | The same mono signal on both jacks. |

Send a gate or trigger to CV1 and patch either audio output to your mixer.
The eight Cedar Strikes patches are built in. The LED flashes a different
color for each patch. Tuning with P1 carries across patches until power-up.

## CV Mapping

CV2 can modulate any of the four sound controls.

To change what CV2 is mapped to, hold **B2** until the LED pulses purple,
then release. Move the knob you want to map and return it to noon. Green
flashes confirm the assignment.

To free up CV1 for mapping too, hold **B1 at power-up** to enter **Audio
Trigger Mode**. Use **Audio 1** for triggers instead of CV. Both CV inputs
are now mappable. CV1 defaults to Pitch. CV2 still defaults to Decay.
Use the same gesture with **B1** to map CV1.

Once mapped, that knob becomes the **CV attenuverter**. Noon is zero depth.
Clockwise is positive, and counterclockwise inverts the CV.

With the default CV1 mapping, pitch tracks at a nominal 1 V per octave.
Use P1 to tune the reference note at 0 V. At 5 V, the pitch is five octaves
above the reference note. Hits get quieter at high pitches.

For a sequence, send each pitch to CV1 before its trigger reaches Audio 1.
If the trigger arrives first, the strike starts at the previous pitch. A
strike that starts high can sound very quiet as the pitch falls.

CV1 accepts voltages from 0 V to 5 V. Carciofo reads negative CV as 0 V.

### Special CV Destinations

**Start the same way as mapping a knob.** Release when the LED pulses purple.
Hold and release the same button a second time. Green flashes confirm.

Mapping **B1** enables velocity or accent on **CV1** in Audio Trigger Mode.
0 V gives a soft, quiet hit and 5 V gives full strength.

Mapping **B2** lets **CV2 select patches**. Sweep 0–5 V to step through the
saved patches in order.

CV1 needs the new velocity before the trigger arrives. In Ableton Live,
I add a small delay to the trigger note so the velocity CV arrives first.

## Credits

Knock on Wood is by Odd Harmonics. The original code uses the MIT license.
The component notices cover third-party material. [Notices](NOTICES.md)
