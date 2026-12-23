import 'dart:io';

/// Widget tests block the network. The live test needs it.
void allowRealHttp() => HttpOverrides.global = null;
