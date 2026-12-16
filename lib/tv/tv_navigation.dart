import 'package:flutter/material.dart';
import 'package:banye/modules/bangumi/bangumi_item.dart';
import 'package:banye/pages/video/video_playback_args.dart';
import 'package:banye/tv/tv_info_page.dart';
import 'package:banye/tv/tv_rules_page.dart';
import 'package:banye/tv/tv_search_page.dart';
import 'package:banye/tv/tv_settings_page.dart';
import 'package:banye/tv/tv_video_page.dart';

/// 电视端页面栈统一使用根 Navigator 上的独立页面路由。
Future<T?> pushTvRoute<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(
    MaterialPageRoute<T>(builder: (_) => page),
  );
}

Future<void> openTvInfo(BuildContext context, BangumiItem bangumi) {
  return pushTvRoute<void>(context, TvInfoPage(bangumi: bangumi));
}

Future<void> openTvSearch(BuildContext context) {
  return pushTvRoute<void>(context, const TvSearchPage());
}

Future<void> openTvSettings(BuildContext context) {
  return pushTvRoute<void>(context, const TvSettingsPage());
}

Future<void> openTvRules(BuildContext context) {
  return pushTvRoute<void>(context, const TvRulesPage());
}

Future<void> openTvVideo(BuildContext context, VideoPlaybackArgs args) {
  return pushTvRoute<void>(context, TvVideoPage(args: args));
}