#!/usr/bin/env bash
# Telefon bildirimi göndermek için tek seferlik kurulum. Google Cloud
# Shell'de çalıştırılır; yeniden çalıştırınca eski anahtarı siler, yenisini
# üretir.
#
#   bash tool/push/setup.sh [gcp-proje-kimliği]
#
# Hesap yalnız bildirim gönderebilir. Anahtarı Supabase'in game işlevi
# kullanır: Edge Functions > Secrets > FCM_SERVICE_ACCOUNT.
set -euo pipefail

PROJECT="${1:-kam-1a8ab}"
SA="kam-push@$PROJECT.iam.gserviceaccount.com"
KEY="$(mktemp -d)/fcm.json"
OUT="$HOME/kam-bildirim.txt"
trap 'rm -rf "$(dirname "$KEY")"' EXIT

gcloud services enable fcm.googleapis.com iam.googleapis.com --project="$PROJECT"

if ! gcloud iam service-accounts describe "$SA" --project="$PROJECT" >/dev/null 2>&1; then
  gcloud iam service-accounts create kam-push \
    --display-name="Kam bildirim gönderici" --project="$PROJECT"
fi

# Yeni açılan hesap birkaç saniye görünmeyebilir.
for i in 1 2 3 4 5; do
  if gcloud projects add-iam-policy-binding "$PROJECT" \
    --member="serviceAccount:$SA" --role=roles/firebasecloudmessaging.admin \
    --condition=None >/dev/null; then
    break
  fi
  if [ "$i" = 5 ]; then exit 1; fi
  sleep 5
done

old=$(gcloud iam service-accounts keys list --iam-account="$SA" \
  --project="$PROJECT" --managed-by=user --format='value(name.basename())')
gcloud iam service-accounts keys create "$KEY" --iam-account="$SA" --project="$PROJECT"
for k in $old; do
  gcloud iam service-accounts keys delete "$k" --iam-account="$SA" \
    --project="$PROJECT" --quiet
done

# Telefonda uçbirimden kopyalamak zor: anahtar dosya olarak iner.
(umask 077; python3 -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1]))))' "$KEY" >"$OUT")
printf '\n== Anahtar hazır: %s (parola gibidir, kimseye gönderme).\n' "$OUT"
if command -v cloudshell >/dev/null; then cloudshell download "$OUT"; fi
printf 'İnen dosyayı aç, tamamını kopyala. Supabase > Edge Functions > Secrets:\n'
printf 'ad FCM_SERVICE_ACCOUNT, değer bu metin. Sonra: rm %s\n' "$OUT"
