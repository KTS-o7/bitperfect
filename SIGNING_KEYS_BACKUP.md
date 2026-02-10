# BitPerfect Signing Keys - IMPORTANT BACKUP INFO

## Files to Backup (DO NOT LOSE!)

These files are required to sign app updates. Without them, you cannot update the app for existing users.

1. `android/bitperfect-release.jks` - The signing keystore
2. `android/key.properties` - Contains passwords

## Key Details

- **Keystore**: `bitperfect-release.jks`
- **Alias**: `bitperfect`
- **Password**: `bitperfect123` (store password and key password are the same)
- **Validity**: 10,000 days (~27 years)

## How to Backup

```bash
# Copy to a safe location (cloud storage, USB drive, etc.)
cp android/bitperfect-release.jks ~/Dropbox/bitperfect-backup/
cp android/key.properties ~/Dropbox/bitperfect-backup/
```

## On New Laptop

1. Clone the repo
2. Copy the backup files to `android/` folder:
   ```bash
   cp ~/backup/bitperfect-release.jks android/
   cp ~/backup/key.properties android/
   ```
3. Build: `flutter build apk --release`

## WARNING

- These files are in `.gitignore` - they will NOT be in git
- If you lose these files, you CANNOT update the app
- Users would need to uninstall and reinstall (losing their data)
