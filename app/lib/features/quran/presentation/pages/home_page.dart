import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/ayah_ref.dart';
import '../../../notes/presentation/providers/note_photos_providers.dart';
import '../../../onboarding/presentation/onboarding_page.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../providers/quran_providers.dart';
import 'reader_page.dart';

/// The app opens straight onto the mushaf: where the reader left off, or
/// al-Fatihah on the first launch, after a short introduction. Everything
/// else is a sheet over it.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  // Read once: the reading position changes with every page turn, and the
  // reader must not be rebuilt for it.
  late final AyahRef _start = ref.read(lastPositionProvider) ?? const AyahRef(1, 1);

  @override
  void initState() {
    super.initState();
    // A photo taken just before Android closed the app (the camera can use a
    // lot of memory) is attached to its note now. Does nothing otherwise.
    ref.read(notePhotosProvider.notifier).recoverLostPhoto().ignore();
  }

  @override
  Widget build(BuildContext context) {
    final introSeen = ref.watch(settingsProvider.select((s) => s.introSeen));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: introSeen
          ? ReaderPage(target: _start)
          : OnboardingPage(
              onDone: () => ref.read(settingsProvider.notifier).update((s) => s.copyWith(introSeen: true)),
            ),
    );
  }
}
