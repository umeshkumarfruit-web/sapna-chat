# Storage setup

Migrations 009 and 019 create everything. There is nothing to click.

| Setting | Value |
|---|---|
| Bucket | `avatars`, public read |
| Largest file | 5 MB |
| Types | JPG, PNG, WebP |
| Path | `<user id>/<unique name>.jpg` |

**Public read** means that anyone with a picture's address can open it. Do not put private files in this bucket. Chat files have their own private bucket.

## Rules

A signed-in person can list, upload, replace and delete only in the folder named after their user id. Signed-out visitors cannot write or list. The database also refuses a profile that points at someone else's folder.

The app checks size and type first, from the file's real first bytes, so a renamed file is refused before upload. The bucket checks again.

## Changing a picture

1. Upload under a new name, so no cache keeps showing the old picture.
2. Save the new path in the profile.
3. Delete the old file.

If step 2 fails, the new file is deleted. If step 3 fails, one unused file stays behind.

"Nobody" for profile photos hides the picture's address from others. Someone who saved the address earlier can still open it until the picture is replaced or removed.

## Chat files

| Setting | Value |
|---|---|
| Bucket | `chat-media`, private |
| Largest file | 25 MB |
| Types | JPG, PNG, WebP, MP4, WebM, MOV, voice messages, PDF, Office files, TXT, CSV, ZIP |
| Path | `<conversation id>/<uploader id>/<message id>.<ext>` |

Files open only through signed links that last 15 minutes. Forwarding a message points to the same file instead of copying it.

**Cleaning.** Uploads that never became a message, and files whose messages were deleted, stay until a server job removes them. Once a day, call `list_abandoned_chat_media()` with the `service_role` key and delete the paths through the Storage API. Do not delete rows from `storage.objects` with SQL: the files would stay.
