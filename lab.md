# Lab results, copies, macOS 15.8.3 (24H241), arm64, 2026-12-23
CREATE TABLE access (    service        TEXT        NOT NULL,     client         TEXT        NOT NULL,     client_type    INTEGER     NOT NULL,     auth_value     INTEGER     NOT NULL,     auth_reason    INTEGER     NOT NULL,     auth_version   INTEGER     NOT NULL,     csreq          BLOB,     policy_id      INTEGER,     indirect_object_identifier_type    INTEGER,     indirect_object_identifier         TEXT NOT NULL DEFAULT 'UNUSED',     indirect_object_code_identity      BLOB,     flags          INTEGER,     last_modified  INTEGER     NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),     pid            INTEGER,     pid_version    INTEGER,     boot_uuid      TEXT NOT NULL DEFAULT 'UNUSED',     last_reminded  INTEGER     NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),     PRIMARY KEY (service, client, client_type, indirect_object_identifier),    FOREIGN KEY (policy_id) REFERENCES policies(id) ON DELETE CASCADE ON UPDATE CASCADE);

## copies

- One file:
   1052.8 MB on disk,    1052.8 MB its own, links 1: /Users/runner/lab/from/a.bin
- Finder, Duplicate:
a copy.bin
a.bin
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/from/a copy.bin
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/from/a.bin
- Finder, copied to another folder:
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/to/a.bin
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/from/a.bin
- Finder, the whole folder duplicated:
from
from copy
own
own.c
to
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/from copy/a.bin
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/from/a.bin
- That copy, after 100 MB in the middle is changed:
   1048.6 MB on disk,     104.9 MB its own, links 1: /Users/runner/lab/from copy/a.bin
   1048.6 MB on disk,     104.9 MB its own, links 1: /Users/runner/lab/from/a.bin
- cp:
   1048.6 MB on disk,    1048.6 MB its own, links 1: /Users/runner/lab/to/cp.bin
- cp -R of the folder:
   1048.6 MB on disk,    1048.6 MB its own, links 1: /Users/runner/lab/to/r/a.bin
- ditto:
   1048.6 MB on disk,    1048.6 MB its own, links 1: /Users/runner/lab/to/ditto.bin
- rsync:
   1054.1 MB on disk,    1054.1 MB its own, links 1: /Users/runner/lab/to/rsync.bin
- Compressed in Finder's way, unpacked twice:
   1061.7 MB on disk,    1061.7 MB its own, links 1: /Users/runner/lab/to/z1/a.bin
   1051.1 MB on disk,    1051.1 MB its own, links 1: /Users/runner/lab/to/z2/a.bin
- Two files that share their data, copied by Finder to another disk:
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/from/a.bin
   1048.6 MB on disk,       0.0 MB its own, links 1: /Users/runner/lab/from/b.bin
folder from of disk Other
   1048.6 MB on disk,    1048.6 MB its own, links 1: /Volumes/Other/from/a.bin
   1057.0 MB on disk,    1057.0 MB its own, links 1: /Volumes/Other/from/b.bin
/dev/disk6s1      5943 2008      3915    34%       6 40089600    0%   /Volumes/Other
- And copied back:
folder from of folder to of folder lab of folder runner of folder Users of startup disk
   1048.6 MB on disk,    1048.6 MB its own, links 1: /Users/runner/lab/to/from/a.bin
   1048.6 MB on disk,    1048.6 MB its own, links 1: /Users/runner/lab/to/from/b.bin

## photos

    243.0 MB on disk,     243.0 MB its own, links 1: /Users/runner/lab/pics/photo1.png
    243.0 MB on disk,     243.0 MB its own, links 1: /Users/runner/lab/pics/photo2.png
    243.0 MB on disk,     243.0 MB its own, links 1: /Users/runner/lab/pics/photo3.png
Free: 46783 MB
57:261: execution error: Photos got an error: AppleEvent timed out. (-1712)
Free before the import: 46752 MB, after: 47202 MB
Library: 4.4 MB
The files that were imported:
    243.0 MB on disk,     243.0 MB its own, links 1: /Users/runner/lab/pics/photo1.png
    243.0 MB on disk,     243.0 MB its own, links 1: /Users/runner/lab/pics/photo2.png
    243.0 MB on disk,     243.0 MB its own, links 1: /Users/runner/lab/pics/photo3.png
Free before deleting the imported files: 47202 MB, after: 47931 MB

## music

    601.3 MB on disk,     601.3 MB its own, links 1: /Users/runner/lab/song.wav
28:82: execution error: Music got an error: AppleEvent timed out. (-1712)
Free before adding: 47312 MB, after: 47467 MB
    601.3 MB on disk,     601.3 MB its own, links 1: /Users/runner/lab/song.wav
