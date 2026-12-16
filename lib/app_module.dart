import 'package:flutter_modular/flutter_modular.dart';
import 'package:banye/core_module.dart';
import 'package:banye/pages/index_module.dart';

final appModule = createModule(
  register: (c) {
    c
      ..module(coreModule)
      ..module(indexModule);
  },
);
