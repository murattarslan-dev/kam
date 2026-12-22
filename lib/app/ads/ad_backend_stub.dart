import '../preview.dart';
import 'ad_backend_api.dart';
import 'preview_ad.dart';

/// Web'de AdMob yok: deneme sürümünde yer tutucu oynar.
AdBackend? createAdBackend() => kPreview ? PreviewAds() : null;
