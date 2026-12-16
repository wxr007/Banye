import 'package:cached_network_image/cached_network_image.dart';
import 'package:banye/request/core/dio_factory.dart';
import 'package:banye/request/core/ech_transport.dart';
import 'package:banye/services/logging/logger.dart';
import 'package:banye/services/network/proxy_aware_image_cache_manager.dart';

// WebView 的代理由各自的平台控制器单独配置。
class ProxyManager {
  ProxyManager._();

  static void applyProxy() {
    _resetClients();
    KazumiLogger().i('Proxy: 网络客户端配置已刷新');
  }

  static void clearProxy() {
    _resetClients();
    KazumiLogger().i('Proxy: 网络客户端代理已清除');
  }

  static void _resetClients() {
    DioFactory.reset();
    EchTransport.reset();
    CachedNetworkImageProvider.defaultCacheManager =
        ProxyAwareImageCacheManager.instance;
  }
}
