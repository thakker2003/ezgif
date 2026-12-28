import 'package:flutter/material.dart';

import '../../core/media/media_gateway.dart';
import '../../data/app_assets.dart';
import '../../data/home_content.dart';
import '../../data/project_store.dart';
import '../../models/quick_tool.dart';
import '../../widgets/motion_preview.dart';
import '../../widgets/recent_empty_state.dart';
import '../../widgets/tool_artwork.dart';
import '../../models/recent_gif.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/app_sheets.dart';
import '../../widgets/create_cards.dart';
import '../../widgets/edit_gif_card.dart';
import '../../widgets/quick_tool_card.dart';
import '../../widgets/recent_gif_card.dart';
import '../../widgets/section_entrance.dart';
import '../../widgets/section_header.dart';
import '../create/create_flow.dart';
import '../preview/gif_preview_screen.dart';
import '../settings/settings_screen.dart';
import 'home_metrics.dart';

/// The single screen of the app: Edit GIF hero, Create GIF, Quick Tools and
/// Recent. It never scrolls — [HomeMetrics] solves the geometry against the
/// real viewport instead.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );

  /// Only one recent thumbnail animates at a time; the first one starts.
  final int _previewIndex = 0;
  bool _assetsWarmed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AppFeedback.motionReduced(context)) {
        _entrance.value = 1;
      } else {
        _entrance.forward();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_assetsWarmed) return;
    _assetsWarmed = true;
    for (final String asset in AppAssets.precacheOnStartup) {
      precacheImage(AssetImage(asset), context);
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ actions
  void _openSettings() => SettingsScreen.show(context);

  void _chooseGif() => AppSheets.chooseGif(
    context,
    onLibrary: () => CreateFlow.editGif(context, PickSource.library),
    onFiles: () => CreateFlow.editGif(context, PickSource.files),
    onProject: _openProject,
  );

  /// Recent opens the GIF for viewing. The editor is a deliberate tap away,
  /// from the preview's Edit button.
  void _openProject(RecentGif project) => GifPreviewScreen.show(context, project);

  // Quick Tools take the same route as the Create cards: expand, pick, edit.
  void _openTool(QuickTool tool) => CreateFlow.startTool(
    context,
    tool,
    heroTag: 'tool-${tool.id}',
    artwork: ToolArtwork(icon: tool.icon),
  );

  Future<void> _shareProject(RecentGif project) async {
    try {
      await const MediaGateway().share(project.filePath!);
    } on MediaException catch (error) {
      if (mounted) AppFeedback.toast(context, error.message, icon: Icons.info_outline_rounded);
    }
  }

  Future<void> _duplicateProject(RecentGif project) async {
    final RecentGif? copy = await ProjectStore.duplicate(project);
    if (!mounted) return;
    AppFeedback.toast(
      context,
      copy == null ? 'That file is no longer on disk' : 'Duplicated ${project.title}',
      icon: copy == null ? Icons.info_outline_rounded : Icons.copy_all_outlined,
    );
  }

  Future<void> _renameProject(RecentGif project) async {
    final TextEditingController field = TextEditingController(text: project.title);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: AppColors.sheet,
        title: const Text('Rename GIF', style: TextStyle(fontSize: 17)),
        content: TextField(
          controller: field,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Project name',
            hintStyle: TextStyle(color: AppColors.textTertiary),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(field.text),
            child: const Text('Save', style: TextStyle(color: AppColors.accentBright)),
          ),
        ],
      ),
    );
    field.dispose();
    if (name != null) ProjectStore.rename(project, name);
  }

  Future<void> _deleteProject(RecentGif project) async {
    await ProjectStore.remove(project);
    if (!mounted) return;
    AppFeedback.toast(context, 'Deleted ${project.title}', icon: Icons.delete_outline_rounded);
  }

  void _projectActions(RecentGif project) => AppSheets.recentActions(
    context,
    project,
    onEdit: () => _openProject(project),
    onShare: () => _shareProject(project),
    onDuplicate: () => _duplicateProject(project),
    onRename: () => _renameProject(project),
    onDelete: () => _deleteProject(project),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final HomeMetrics m = HomeMetrics.resolve(constraints);

            return Padding(
              padding: EdgeInsets.symmetric(horizontal: m.hPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _HomeHeader(metrics: m, onSettings: _openSettings),
                  SizedBox(height: m.gapHeaderHero),

                  // 1 · Edit GIF hero
                  SectionEntrance(
                    index: 0,
                    animation: _entrance,
                    child: EditGifCard(metrics: m, onChooseGif: _chooseGif),
                  ),
                  SizedBox(height: m.gapHeroCreate),

                  // 2 · Create GIF
                  SectionEntrance(
                    index: 1,
                    animation: _entrance,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SectionHeader(title: 'Create GIF', metrics: m),
                        SizedBox(height: m.gapHeadingRow),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: VideoToGifCard(
                                metrics: m,
                                height: m.createRowH,
                                onTap: () => CreateFlow.startVideo(
                                  context,
                                  heroTag: 'create-video',
                                  artwork: const PosterThenMotion(
                                    poster: AppAssets.surfer,
                                    motion: SpriteClip(
                                      asset: AppAssets.waveClip,
                                      columns: AppAssets.waveClipColumns,
                                      rows: AppAssets.waveClipRows,
                                      frameCount: AppAssets.waveClipFrames,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: m.gutter),
                            Expanded(
                              child: PhotosToGifCard(
                                metrics: m,
                                height: m.createRowH,
                                onTap: () => CreateFlow.startPhotos(
                                  context,
                                  heroTag: 'create-photos',
                                  artwork: const PosterThenMotion(
                                    poster: AppAssets.mountainLake,
                                    motion: PhotoSlideshow(assets: AppAssets.slideshow),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: m.gutter),
                            Expanded(
                              child: LivePhotoToGifCard(
                                metrics: m,
                                height: m.createRowH,
                                onTap: () => CreateFlow.startLivePhoto(
                                  context,
                                  heroTag: 'create-live',
                                  artwork: const PosterThenMotion(
                                    poster: AppAssets.retriever,
                                    motion: LiveMotion(asset: AppAssets.retriever),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: m.gapCreateTools),

                  // 3 · Quick Tools
                  SectionEntrance(
                    index: 2,
                    animation: _entrance,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SectionHeader(
                          title: 'Quick Tools',
                          metrics: m,
                          onSeeAll: () => AppSheets.allTools(context, _openTool),
                        ),
                        SizedBox(height: m.gapHeadingRow),
                        Row(
                          children: <Widget>[
                            for (int i = 0; i < HomeContent.quickTools.length; i++) ...<Widget>[
                              if (i > 0) SizedBox(width: m.gutter),
                              Expanded(
                                child: QuickToolCard(
                                  tool: HomeContent.quickTools[i],
                                  metrics: m,
                                  height: m.toolRowH,
                                  onTap: () => _openTool(HomeContent.quickTools[i]),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: m.gapToolsRecent),

                  // 4 · Recent
                  SectionEntrance(
                    index: 3,
                    animation: _entrance,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SectionHeader(
                          title: 'Recent',
                          metrics: m,
                          onSeeAll: () => AppSheets.allRecent(context, onOpen: _openProject),
                        ),
                        SizedBox(height: m.gapHeadingRow),
                        SizedBox(
                          height: m.recentRowH,
                          child: ValueListenableBuilder<List<RecentGif>>(
                            valueListenable: ProjectStore.projects,
                            builder: (BuildContext context, List<RecentGif> projects, _) {
                              final List<RecentGif> shown = projects.take(3).toList();
                              if (shown.isEmpty) {
                                return RecentEmptyState(metrics: m, onTap: _chooseGif);
                              }
                              return Row(
                                children: <Widget>[
                                  for (int i = 0; i < shown.length; i++) ...<Widget>[
                                    if (i > 0) SizedBox(width: m.gutter),
                                    Expanded(
                                      child: RecentGifCard(
                                        key: ValueKey<String>(shown[i].id),
                                        gif: shown[i],
                                        metrics: m,
                                        height: m.recentRowH,
                                        previewing: _previewIndex == i,
                                        onTap: () => _openProject(shown[i]),
                                        onMenu: () => _projectActions(shown[i]),
                                      ),
                                    ),
                                  ],
                                  // Keep the row's rhythm when there are one or two.
                                  for (int i = shown.length; i < 3; i++) ...<Widget>[
                                    SizedBox(width: m.gutter),
                                    const Expanded(child: SizedBox.shrink()),
                                  ],
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  SizedBox(height: m.bottomPad),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.metrics, required this.onSettings});

  final HomeMetrics metrics;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: metrics.headerH,
      child: Stack(
        children: <Widget>[
          Center(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  const TextSpan(text: 'EZ'),
                  TextSpan(
                    text: 'GIF',
                    style: const TextStyle(color: AppColors.accentBright),
                  ),
                ],
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: metrics.titleSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  height: 1.1,
                ),
              ),
              maxLines: 1,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Semantics(
              button: true,
              label: 'Settings',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  AppFeedback.tap();
                  onSettings();
                },
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Icon(
                      Icons.settings_outlined,
                      size: (metrics.titleSize * 0.92).clamp(21.0, 27.0),
                      color: const Color(0xFFE6E8EE),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
