# APK signing

CI uses Flutter 3.50.3. Branch and pull request builds can create debug-signed APKs for testing. A debug key can change between runs, so Android may reject an update over an older install. Sync pending data before replacing a debug build.

The Generate signing key workflow has been removed because it uploaded the keystore and passwords as a downloadable artifact in this public repository.

## Create the signing key and repository secrets from Codespaces

1. On your phone, open this repository in GitHub, choose **Code → Codespaces**, then create a Codespace for the branch you are working on.
2. In the Codespaces terminal, create a private JKS keystore. keytool prompts for passwords; type them at the prompts instead of putting them in the command:

   ~~~bash
   umask 077
   keytool -genkeypair -v \
     -keystore "$HOME/dukkanati-upload.jks" \
     -storetype JKS \
     -alias dukkanati \
     -keyalg RSA -keysize 2048 -validity 10000 \
     -dname "CN=DUKKANATI"
   ~~~

3. Save an encrypted backup of dukkanati-upload.jks and its passwords in a password manager or other secure backup. Do not commit the keystore or passwords.
4. Confirm the Codespaces GitHub CLI is authenticated with gh auth status. The following sends values from standard input to GitHub Actions Secrets without printing them in the command history:

   ~~~bash
   set -e
   gh secret set ANDROID_KEYSTORE_BASE64 \
     --repo fathifuad115-star/dukkanati \
     < <(base64 -w0 "$HOME/dukkanati-upload.jks")

   read -r -s -p "Keystore password: " STORE_PASS; printf '\n'
   printf %s "$STORE_PASS" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo fathifuad115-star/dukkanati
   read -r -s -p "Key password: " KEY_PASS; printf '\n'
   printf %s "$KEY_PASS" | gh secret set ANDROID_KEY_PASSWORD --repo fathifuad115-star/dukkanati
   printf %s dukkanati | gh secret set ANDROID_KEY_ALIAS --repo fathifuad115-star/dukkanati
   unset STORE_PASS KEY_PASS
   ~~~

5. Verify the four names exist in **Settings → Secrets and variables → Actions**. GitHub will not show their values again. Do not put the keystore or passwords in workflow logs, commits, or artifacts.

main APK jobs fail if any signing secret is missing. Release tags also require all four secrets. APK version codes come from the GitHub Actions run number. The workflow only writes a release signing configuration inside the ephemeral runner.

Never commit *.jks or key.properties.
