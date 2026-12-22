#!/usr/bin/env bash
# Play'e CI'dan sürüm yüklemek için tek seferlik kurulum. Google Cloud
# Shell'de çalıştırılır; yeniden çalıştırmak zararsızdır.
#
#   bash tool/play/setup.sh [gcp-proje-kimliği]
#
# Hizmet hesabı için anahtar dosyası üretilmez: GitHub Actions, yalnız bu
# deponun master dalından, kısa ömürlü jetonla bağlanır.
set -euo pipefail

PROJECT="${1:-kam-1a8ab}"
REPO="murattarslan-dev/kam"
REPO_ID="1224795341"
SA_NAME="play-upload"
POOL="github"
PROVIDER="kam-repo" # en az 4 karakter olmalı
KEYDIR="$HOME/kam-upload-key"

step() { printf '\n== %s\n' "$1"; }

step "Google Cloud projesi: $PROJECT"
if ! gcloud projects describe "$PROJECT" >/dev/null 2>&1; then
  echo "Bu hesap '$PROJECT' projesine erişemiyor. Projenin sahibi olan Google"
  echo "hesabıyla gir ya da yeni bir proje açıp kimliğini ver:"
  echo "  gcloud projects create YENI-KIMLIK --name=Kam"
  echo "  bash tool/play/setup.sh YENI-KIMLIK"
  exit 1
fi
NUMBER=$(gcloud projects describe "$PROJECT" --format='value(projectNumber)')
gcloud services enable androidpublisher.googleapis.com \
  iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com \
  --project="$PROJECT"

step "Hizmet hesabı"
SA="$SA_NAME@$PROJECT.iam.gserviceaccount.com"
if ! gcloud iam service-accounts describe "$SA" --project="$PROJECT" >/dev/null 2>&1; then
  gcloud iam service-accounts create "$SA_NAME" \
    --display-name="Play sürüm yükleyici" --project="$PROJECT"
fi

step "GitHub bağlantısı"
if ! gcloud iam workload-identity-pools describe "$POOL" \
  --location=global --project="$PROJECT" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools create "$POOL" \
    --location=global --display-name="GitHub Actions" --project="$PROJECT"
fi
if ! gcloud iam workload-identity-pools providers describe "$PROVIDER" \
  --workload-identity-pool="$POOL" --location=global \
  --project="$PROJECT" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" \
    --workload-identity-pool="$POOL" --location=global --project="$PROJECT" \
    --issuer-uri="https://token.actions.githubusercontent.com" \
    --attribute-mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id" \
    --attribute-condition="assertion.repository_id == '$REPO_ID' && assertion.ref == 'refs/heads/master'"
fi
MEMBER="principalSet://iam.googleapis.com/projects/$NUMBER/locations/global/workloadIdentityPools/$POOL/attribute.repository_id/$REPO_ID"
# Yeni açılan hizmet hesabının görünmesi birkaç saniye sürebilir.
for try in 1 2 3 4 5; do
  if gcloud iam service-accounts add-iam-policy-binding "$SA" \
    --role=roles/iam.workloadIdentityUser --member="$MEMBER" \
    --project="$PROJECT" >/dev/null; then break; fi
  [ "$try" = 5 ] && exit 1
  sleep 5
done

step "Yükleme anahtarı"
mkdir -p "$KEYDIR"
chmod 700 "$KEYDIR"
if [ ! -s "$KEYDIR/upload.keystore" ]; then
  openssl rand -hex 24 > "$KEYDIR/password.txt"
  keytool -genkeypair -keystore "$KEYDIR/upload.keystore" \
    -storetype PKCS12 -alias kam-upload -keyalg RSA -keysize 4096 \
    -validity 10950 -dname "CN=Kam" \
    -storepass:file "$KEYDIR/password.txt"
fi

step "GitHub ayarları"
command -v gh >/dev/null || { sudo apt-get update -qq; sudo apt-get install -y gh; }
gh auth status >/dev/null 2>&1 || gh auth login --hostname github.com --git-protocol https --web
base64 -w0 "$KEYDIR/upload.keystore" | gh secret set KAM_UPLOAD_KEYSTORE_B64 --repo "$REPO"
tr -d '\n' < "$KEYDIR/password.txt" | gh secret set KAM_UPLOAD_PASSWORD --repo "$REPO"
gh variable set GCP_WIF_PROVIDER --repo "$REPO" \
  --body "projects/$NUMBER/locations/global/workloadIdentityPools/$POOL/providers/$PROVIDER"
gh variable set GCP_PLAY_SA --repo "$REPO" --body "$SA"

step "Bitti"
echo "Play Console > Kullanıcılar ve izinler > Yeni kullanıcı davet et:"
echo "  $SA"
echo "Yükleme anahtarının yedeği: $KEYDIR (kimseyle paylaşma)"
