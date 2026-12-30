# Sound on the CS4232: how to install it

## What is needed

- A PC with ReactOS 0.4.16 on its hard disk, on which nothing dear is kept.
- A sound card, or sound on the main board, with Crystal's CS4232 in plug and play form. ReactOS knows it as
  `ISAPNP\CSC4232_DEV0000`. A card on which jumpers set the addresses does not have that form.
- The files of the folder `files`: on a CD made from `images/reactos-drivers.iso`, or copied to the hard disk in any other way.
- Loudspeakers or headphones, turned down for the first try.

## Install

1. Start ReactOS and put the CD in. If a window offers to look for a driver for new hardware, choose **Cancel**, each time:
   there can be one for every part of the sound card.

   ![The window for new hardware](pictures/1-new-hardware.png)

2. Open **Command Prompt** on the desktop (double-click).
3. Go to the folder with the files. From the CD, if it is drive D:, type

       d:
       cd \cs4232

4. Type

       cscinst

   Its answer ends with `Please start the PC again.` The number of completed entries can be another one.

   ![The answer of cscinst](pictures/2-cscinst.png)

5. Start the PC again: the button at the left end of the task bar, **Shut Down...**, **Restart**.

   ![Sleep, Shut Down, Restart](pictures/3-restart.png)

## Check that it works

ReactOS plays a sound as the desktop appears. To hear more, open Command Prompt, go to the same folder and type

    play test

It plays tones of 440, 880, 660 and 550 Hz in different formats, one of them with a pause in it. The line `open refused` for 12345 Hz is
right: the chip does not have that rate.

![The answer of play test](pictures/4-play-test.png)

If the first line says `wave devices: 0`, type `cscinst list` and then `play test` again. The next section says why.

## What the program changes

`cscinst` gives `csc4232.inf` and `csc4232.sys` to ReactOS's own installation of drivers. Then it repairs a list: ReactOS 0.4.16 shows
programs no sound device at all if one entry in its list of audio devices lacks the name of its device
(`HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\DeviceClasses`, value `DeviceInstance`). Such an entry is left over when the driver of
another part of the same card, for example its MIDI port, does not start. `cscinst` writes the missing name, only into entries of this
card; `cscinst list` does this alone.

## Take it out again

In the same folder type

    cscinst remove

and start the PC again. This takes away the driver, its settings and ReactOS's copy of `csc4232.inf`. The names written into the list of
audio devices stay; they do no harm.

## If ReactOS does not start any more

1. Switch the PC off and take the sound card out. Sound on the main board is switched off in the BIOS setup instead. Without the chip ReactOS
   does not load the driver. (Safe Mode does not help here: ReactOS 0.4.16 loads the drivers of plug and play cards in it too.)
2. Start ReactOS, open Command Prompt, go to the folder with the files and type `cscinst remove`.
3. Switch the PC off, put the card back and start again.
