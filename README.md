# Noon

Noon is a folder backup scheduling tool for macOS.

[lucasradouch.com/noon](https://lucasradouch.com/noon)

## System Requirements

* Apple Silicon or Intel Mac
* macOS 12.4 or later

## Installation

Download [Noon.zip](https://github.com/lucasradouch/Noon/releases/latest/download/Noon.zip).

The zip is not signed with an Apple certificate. Unzip it, move Noon to the Applications folder, then right-click Noon and choose Open the first time.

## How to Use Noon

Noon lives in the menu bar. Click the icon and choose Settings to open the window. The same menu lists each backup so you can run one without opening the window.

The icon flashes while a backup is running, green when it finishes, and red when it fails.

### Adding a Backup

1. Open Settings from the menu bar
2. On the Backups tab, click the plus button
3. Give the backup a name
4. Choose a source folder and a destination folder
5. Choose Manual, Daily, or Weekly
6. For a weekly backup, choose the day
7. Click Save

Both folders have to already be there. Noon will not create the destination. If a drive is unplugged, that backup goes Offline and nothing is written.

The copy is placed inside the destination as a folder named after the source, with `(Noon Backup)` on the end. That folder is kept in sync with the source, so files you remove from the source are removed from the backup folder too.

Drag a row to change its order. Use the circular arrow to run it now, the gear to edit it, and the minus button to delete it.

### Status

Each backup has a light and a label:

* Yellow, Ready. The backup folder does not match the source yet.
* Green, Backed Up. The backup folder matches the source.
* Red, Offline. The source or destination is not available.
* Blue, Running. A backup is in progress.

### Log

The Log tab lists recent runs. Clear removes the list. Noon keeps the latest 300 lines.

### Settings

* Profile. Import or export the backup list as a file.
* Open at Login. Launch Noon when you sign in. If macOS needs approval, use the System Settings button.
* Notifications. Turn on Show Notifications. The System Settings button asks macOS for permission. If the app was removed from Notification settings, that request puts the prompt back. If it is still off, System Settings opens.
* Sound. Glass when a backup finishes, Basso when it fails.

## Troubleshooting

1. Check the Log tab for the message from the last run
2. Confirm the source folder is still readable and the destination folder is still writable
3. If the destination is an external disk, connect it before the scheduled time
4. Quit Noon and open it again

## Uninstallation

1. Quit Noon
2. Remove it from Login Items if you added it
3. Move Noon to the Trash

Noon is released under the [MIT License](LICENSE).

Lucas Radouch  
[@lucasradouch](https://x.com/lucasradouch)  
[dev@lucasradouch.com](mailto:dev@lucasradouch.com)
