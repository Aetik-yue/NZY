import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../data/models/album_photo.dart';
import '../../../data/providers/data_providers.dart';
import '../models/music_song.dart';
import '../providers/music_library_provider.dart';
import '../providers/music_player_provider.dart';
import 'widgets/memory_photo_carousel.dart';
import 'widgets/music_player_states.dart';
import 'widgets/music_player_surface.dart';
import 'widgets/music_player_widgets.dart';

/// 全屏音乐播放页。
///
/// 奶油粉环境光中的“回忆唱片”：唱片封套承载 App 相册照片，播放时轮播，
/// 照片不可用时回退到歌曲封面；进度与播放控制保持清晰的主次层级。
class MusicPlayerPage extends ConsumerStatefulWidget {
  const MusicPlayerPage({super.key});

  /// 以全屏 BottomSheet 弹出播放页。
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => const MusicPlayerPage(),
    );
  }

  @override
  ConsumerState<MusicPlayerPage> createState() => _MusicPlayerPageState();
}

class _MusicPlayerPageState extends ConsumerState<MusicPlayerPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slideCtrl;
  late final ProviderSubscription<AsyncValue<List<MusicSong>>> _librarySub;

  @override
  void initState() {
    super.initState();
    _slideCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    // 只有真正打开音乐页才触发系统音频权限和扫描，避免冷启动弹权限框。
    _librarySub = ref.listenManual<AsyncValue<List<MusicSong>>>(
      musicLibraryProvider,
      (_, next) {
        final songs = next.valueOrNull;
        if (songs == null) return;
        final controller = ref.read(musicPlayerProvider.notifier);
        unawaited(controller.reconcilePlaylist(songs));
      },
      fireImmediately: true,
    );
    ref.read(musicPlayerProvider.notifier).showPlayer();
  }

  @override
  void dispose() {
    _librarySub.close();
    _slideCtrl.dispose();
    super.dispose();
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    _slideCtrl.value = (_slideCtrl.value +
            details.delta.dy / MediaQuery.sizeOf(context).height)
        .clamp(0.0, 1.0);
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_slideCtrl.value > 0.25 || velocity > 800) {
      _slideCtrl.animateTo(1).then((_) {
        if (context.mounted) Navigator.of(context).pop();
      });
      return;
    }
    _slideCtrl.animateBack(0, curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    // 这里只消费 App 内 Isar 相册数据，不调用 image_picker 或系统相册接口。
    final albumPhotos =
        ref.watch(allPhotosTypedProvider).valueOrNull ?? const <AlbumPhoto>[];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(0, 1.08),
        ).animate(_slideCtrl),
        child: Scaffold(
          backgroundColor: AppColors.bgPrimary,
          body: MusicBackdrop(
            child: SafeArea(
              child: library.when(
                loading: () => _stateContent(
                  const CircularProgressIndicator(strokeWidth: 2),
                ),
                error: (error, _) => _stateContent(
                  error is MusicPermissionDeniedException
                      ? MusicPermissionState(
                          onRetry: () => ref.refresh(musicLibraryProvider),
                        )
                      : MusicLoadErrorState(
                          onRetry: () => ref.refresh(musicLibraryProvider),
                        ),
                ),
                data: (songs) => songs.isEmpty
                    ? _stateContent(
                        MusicEmptyState(
                          onRetry: () => ref.refresh(musicLibraryProvider),
                        ),
                      )
                    : _playerContent(state, albumPhotos),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stateContent(Widget child) {
    return Column(
      children: [
        MusicTopBar(
          title: '回忆唱片',
          status: '我们的专属声音',
          onClose: () => Navigator.of(context).pop(),
        ),
        Expanded(child: Center(child: child)),
      ],
    );
  }

  Widget _playerContent(
    MusicPlayerState state,
    List<AlbumPhoto> albumPhotos,
  ) {
    final song = state.currentSong;
    final playlistSize = state.playlist.length;
    final trackLabel =
        playlistSize == 0 ? '—' : '${state.currentIndex + 1} / $playlistSize';
    final status = state.isLoading
        ? '正在准备'
        : state.isPlaying
            ? '正在播放'
            : '已暂停';
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 700;
        final sectionGap = compact ? AppColors.spacingSm : AppColors.spacingLg;
        return Column(
          children: [
            MusicTopBar(
              title: '回忆唱片',
              status: status,
              onClose: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact
                        ? AppColors.spacingXl
                        : AppColors.spacing2xl + AppColors.spacingSm,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 336,
                      maxHeight: 336,
                    ),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: MusicSleeve(
                        child: MemoryPhotoCarousel(
                          photos: albumPhotos,
                          song: song,
                          isPlaying: state.isPlaying,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: sectionGap),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: MusicSongHeading(
                key: ValueKey<int?>(song?.id),
                title: song?.title ?? '',
                artist: song?.artist ?? '',
                trackLabel: trackLabel,
              ),
            ),
            SizedBox(
                height: compact ? AppColors.spacingXs : AppColors.spacingMd),
            MusicProgressRow(state: state),
            SizedBox(
                height: compact ? AppColors.spacingXs : AppColors.spacingMd),
            MusicControls(state: state),
            SizedBox(
                height: compact ? AppColors.spacingSm : AppColors.spacingMd),
          ],
        );
      },
    );
  }
}
