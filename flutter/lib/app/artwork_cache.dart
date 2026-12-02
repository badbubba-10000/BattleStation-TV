import 'dart:io';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:iptvmac/bstv/identity.dart';

/// Separate Linux temporary files as well as the cache database. Other hosts
/// retain their existing cache and preferences, without a migration or reset.
String linuxArtworkCacheKey(String applicationId) =>
    '$applicationId.artwork.v1';

BaseCacheManager? _linuxCache;
BaseCacheManager get artworkCache => Platform.isLinux
    ? _linuxCache ??= CacheManager(
        Config(linuxArtworkCacheKey(BstvIdentity.applicationId)),
      )
    : DefaultCacheManager();
