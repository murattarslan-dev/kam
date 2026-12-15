# kam_account

Kam'ın oyuncu hesabı katmanı (Supabase). Savaş motorundan (`packages/kam_engine`) bağımsızdır.

## Ne yapar

- **İlk açılışta hesap:** `ensureSignedIn()` oturum yoksa Supabase anonim hesap açar. Veritabanındaki tetikleyici `profiles` satırını "KamNNNN" adıyla kendisi oluşturur.
- **Google / Apple bağlama:** `link(LinkProvider.google | apple)` hesabı bu oyun hesabına bağlar, ilerleme korunur.
- **Hesap zaten varsa:** `link` `AlreadyLinkedElsewhere` döner. Arayüz `confirmSwitchAccount(context)` ile sorar; oyuncu geçerse `switchTo(result.credential)`. İki ilerleme **birleştirilmez**.
- **Yeni telefonda giriş:** `signInWith(provider)`.
- **Oyuncu adı:** `rename(name)`. Ad serbest, benzersiz değil, 1-24 karakter.
- **Sunucu saati:** `clock.now()`. Açılışta sunucu saati bir kez alınır, sonra telefonun değiştirilemeyen monoton sayacıyla ilerler. Can dolumu gibi zamana bağlı değerler bununla hesaplanır. Veritabanı da `player_heroes.hp_at` değerini kendi saatiyle yazar.

Play Games ve Game Center şimdilik giriş için değil, başarım/sıralama için bağlanacak (ayrı iş).

## Ayarlar (`--dart-define`)

| Ad | Değer |
|---|---|
| `SUPABASE_URL` | `https://rcnhqwqjmnmclwyetlaf.supabase.co` |
| `SUPABASE_KEY` | Supabase panelindeki publishable anahtar |
| `GOOGLE_WEB_CLIENT_ID` | Google Cloud "Web application" OAuth istemcisi |
| `GOOGLE_IOS_CLIENT_ID` | Google Cloud iOS OAuth istemcisi (yalnız iOS) |

Supabase panelinde yapılacaklar: anonim giriş açık olmalı (açıldı); Google sağlayıcısında web ve iOS istemci kimlikleri "Client IDs" alanına yazılmalı; Apple sağlayıcısında uygulamanın bundle id'si eklenmeli.

## Örnek

```dart
final account = await AccountService.init(AccountConfig.fromEnvironment());
await account.ensureSignedIn();

final result = await account.link(LinkProvider.google);
if (result is AlreadyLinkedElsewhere && await confirmSwitchAccount(context)) {
  await account.switchTo(result.credential);
}
```

## Test

```
cd packages/kam_account && flutter test
```
