# Install Prife on macOS

[Back to Prife](../README.md) · [User guide](GUIDE.md) · [Build from source](BUILD.md)

Prife 0.5.1 targets macOS 14 Sonoma and newer. The universal installer contains both Apple silicon and Intel code. You need permission to install applications in `/Applications`. No additional runtime or package manager is required.

## Before you install

- **Upgrading?** Save an encrypted backup from Settings, then quit Prife with ⌘Q. Keep the backup and its key separate.
- Download the **.pkg** and **.pkg.sha256** assets from [the v0.5.1 release](https://github.com/sairagavender/Prife/releases/tag/v0.5.1). The source archives are for developers.
- If the release page returns 404, sign in to GitHub with access to this private repository.

## Verify the download

With both files in Downloads, run these commands in Terminal.

```sh
cd ~/Downloads
shasum -a 256 -c Prife-0.5.1-macOS-universal.pkg.sha256
```

Look for `Prife-0.5.1-macOS-universal.pkg: OK`. If verification fails, stop and download both files again from the same release. A checksum checks that the bytes match the published file. It cannot verify who built it.

## Run the installer

1. Double-click the verified package in Finder. Review the destination and follow Installer. macOS may ask for administrator approval.
2. Open **Applications → Prife**. In Finder, **Go → Go to Folder** and `/Applications/Prife.app` will locate the exact copy.
3. If you used the earlier local build, you may still have `~/Applications/Prife.app`. Quit that copy before using the installed one. Both use the same vault for the current Mac user. Keep one copy in the Dock and avoid running both together.

The package contains the app and its offline resources. It has no installation scripts and does not create or replace your vault. The installer is unsigned, the app is ad-hoc signed and this pre-release has no Apple notarization. If macOS refuses to verify it, review [Apple’s guidance on opening Mac apps](https://support.apple.com/en-us/102445). You can [build from the source tag](BUILD.md) instead. Leave system security protections enabled. If macOS reports damage or malware, stop.

## First launch

- **Try it first** with **Explore with sample pages**. The preview discards changes when you lock or quit. Keep real work in a vault.
- **Create a vault** by choosing a method and confirming your key. A long, unique passphrase is a good starting point. Keep a recoverable copy separately. A forgotten key cannot be reset.
- **Already have a vault?** Click Unlock or the Prife wordmark and enter your existing key. If you expected an existing vault but see setup instead, quit and check the macOS account and vault location before creating anything.
- **Optional permissions** include notifications for scheduled reminders and camera access for photo capture. You can continue writing without either permission. The app does not need GitHub access to run.

## Update, back up or uninstall

Prife stores the local vault at `~/Library/Application Support/Prife/Library.prife`. The tilde means your Mac home folder. Back up with **Settings → Save encrypted backup** and follow the [restore procedure](GUIDE.md#privacy-and-backup) when needed. An older backup uses the key in effect at the time of that backup.

For a new release, quit Prife and install the new package. To uninstall, save a backup, quit, and move **Prife.app** from Applications to the Trash. Removing the app leaves the vault, separate key files, backups and any exported documents in place.
