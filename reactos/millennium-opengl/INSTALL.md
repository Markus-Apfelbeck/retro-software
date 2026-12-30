# OpenGL on the Matrox Millennium: how to install it

## What is needed

- A PC with ReactOS 0.4.16 on its hard disk, on which nothing dear is kept.
- A Matrox Millennium for PCI (chip MGA-2064W) with 8 MB of memory. With less memory the driver refuses to start. The Millennium II and the
  Mystique are other chips.
- The files of the folder `files`: on a CD made from `images/reactos-drivers.iso`, or copied to the hard disk in any other way.

The card's display stays with ReactOS's own driver. This driver only adds OpenGL.

## Install

1. Start ReactOS and put the CD in. If a window offers to look for a driver for new hardware, choose **Cancel**, each time.
2. Right-click an empty place of the desktop and choose **Properties**, then **Settings**. Under **Colors** there has to be
   **True Color (32 Bit)**, and the screen area may be at most 1152 by 864. Then **OK**.

   ![The display settings, 800 by 600 pixels with 32 bits](pictures/1-colours.png)

3. Open **Command Prompt** on the desktop (double-click).
4. Go to the folder with the files. From the CD, if it is drive D:, type

       d:
       cd \opengl

5. Type

       mgainst

   The answer is `OpenGL draws by the card`. The PC need not be started again.

   ![The answer of mgainst](pictures/2-mgainst.png)

## Check that it works

In the same folder type

    gears

Three wheels turn in a window with `MGA-2064W` in its title.

![Three wheels, drawn by the card](pictures/3-gears.png)

Close the window. The command prompt then shows two lines such as

    Mesa CalcSim MGA-2064W: 525 pictures of 300 x 300, error 0
    card: 334134 triangles, 0 refused, 0 moves

The second line is there only if the card drew. `ReactOS SW Implementation` in the first line means that the system's own renderer drew: the
colours or the screen area are not those of step 2, or another program is using the card.

## Back to the system's own renderer

    mgainst off

gives OpenGL programs ReactOS's own renderer again, for the user who types it; `mgainst` switches back.

## Take it out again

Close all OpenGL programs, go to the same folder and type

    mgainst remove

This takes the driver, its library and their settings out of the system. A file in use goes at the next start.

## If ReactOS does not start any more

1. Start the PC again. As soon as the list **Please select the operating system to start** appears, press **F8**.
2. Choose **Safe Mode** and press Enter, then choose **ReactOS** and press Enter. ReactOS leaves this driver out in Safe Mode.
3. Open Command Prompt, go to the folder with the files and type `mgainst remove`.
4. Start the PC again.
