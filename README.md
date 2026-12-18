# iCloud Photo Backup

A guarded macOS command-line tool that exports the system Apple Photos library
to a mounted network volume. Exports are incremental and non-destructive.

The archive layout is:

```text
DESTINATION/
  2025/
    01/
      IMG_1234.HEIC
      IMG_1234.HEIC.xmp
      IMG_1234.HEIC.json
  Albums/
    Family/
      IMG_1234.HEIC -> ../../2025/01/IMG_1234.HEIC
    Travel/
      IMG_1234.HEIC -> ../../2025/01/IMG_1234.HEIC
```

The tool exports full-resolution originals and, when present, edited versions,
Live Photo videos, RAW companions, bursts, and videos. It does not transcode
media. XMP and JSON sidecars preserve Photos metadata, and supported destination
filesystems receive the Photos capture date as the file modification and
creation date. `Albums/` is a symlink view of the canonical date archive and
does not store a second copy of the media. Assets in multiple albums appear in
each album directory. Assets with no album are placed in the default `_`
directory.

## Requirements

- macOS with the Photos library fully synchronized with iCloud
- Photos opened at least once for the current macOS user
- A network share mounted in Finder (for example `/Volumes/PhotoBackup`)
- [`osxphotos`](https://github.com/RhetTbull/osxphotos)
- [ExifTool](https://exiftool.org/) for metadata sidecars

On first use, macOS may ask Terminal for access to Photos and permission to
automate Photos. Grant both permissions. The first backup can take a long time
because full-resolution iCloud assets must be downloaded.

## Install

```bash
chmod +x bin/icloud-photo-backup scripts/install-dependencies.sh
./scripts/install-dependencies.sh
```

You can run the tool directly from this repository or copy
`bin/icloud-photo-backup` to a directory in your `PATH`.

## Use

Mount the network share and initialize the existing destination once:

```bash
./bin/icloud-photo-backup init /Volumes/PhotoBackup
./bin/icloud-photo-backup check /Volumes/PhotoBackup
```

Preview an export:

```bash
./bin/icloud-photo-backup backup --dry-run --limit 10 /Volumes/PhotoBackup
```

Run the complete backup:

```bash
./bin/icloud-photo-backup backup --verbose /Volumes/PhotoBackup
```

To use a non-system library:

```bash
./bin/icloud-photo-backup backup \
  --library "$HOME/Pictures/Photos Library.photoslibrary" \
  /Volumes/PhotoBackup
```

Repeated runs export only new or changed assets. Files deleted from Photos are
not deleted from the backup. The date archive is the only media export; album
links are rebuilt from current Photos album membership on each run.

## Completeness and metadata

`osxphotos` exports every available version by default, preserving the original
encoded files without resizing or conversion. JSON sidecars contain the richer
Photos metadata; XMP sidecars provide interoperability with common photo tools.
Filename collisions are retained using numbered suffixes.

For the most reliable first backup, select **Photos > Settings > iCloud >
Download Originals to this Mac** and allow synchronization to finish.
`osxphotos --download-missing` can retrieve optimized assets on demand, but its
Apple Photos interface cannot retrieve every secondary image from an
iCloud-only burst. Shared Albums are not reliably represented by the Photos
library database and are not fully supported on macOS 26; do not treat the
`Albums/` tree as a complete Shared Albums backup. A complete Shared Albums
archive requires a separate Photos/iCloud export workflow.

Filesystem creation dates can only be retained when the network filesystem
supports macOS birth times. SMB generally does; some NFS and other NAS
configurations do not. JSON/XMP capture timestamps remain available regardless.

Operational state and timestamped logs are stored under
`DESTINATION/.icloud-photo-backup`. Backups print a progress heartbeat every 10
seconds (set `PHOTO_BACKUP_PROGRESS_INTERVAL` to change the interval); pass
`--verbose` for per-photo exporter output. The target marker prevents a
scheduled run from silently writing to the local disk when the intended mounted
destination is unavailable.

## Test

```bash
make test
```
