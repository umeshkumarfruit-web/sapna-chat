# Storage setup

Migration 009 creates everything. There is nothing to click.

| Setting | Value |
|---|---|
| Bucket | `avatars`, public read |
| Largest file | 5 MB |
| Types | JPG, PNG, WebP |
| Path | `<user id>/<unique name>.jpg` |

**Public read** means that anyone with a picture's address can open it. Do not put private files in this bucket. Private media in later phases needs its own private bucket.

## Rules

A signed-in person can list, upload, replace and delete only in the folder named after their user id. Signed-out visitors cannot write or list. The database also refuses a profile that points at someone else's folder.

The app checks size and type first, from the file's real first bytes, so a renamed file is refused before upload. The bucket checks again.

## Changing a picture

1. Upload under a new name, so no cache keeps showing the old picture.
2. Save the new path in the profile.
3. Delete the old file.

If step 2 fails, the new file is deleted. If step 3 fails, one unused file stays behind.

"Nobody" for profile photos hides the picture's address from others. Someone who saved the address earlier can still open it until the picture is replaced or removed.
