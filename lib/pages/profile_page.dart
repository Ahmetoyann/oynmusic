import 'dart:io';
import 'package:dio/dio.dart'; // Dio paketini ekleyin
import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:just_audio/just_audio.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:muzik_app/providers/auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:muzik_app/providers/song_provider.dart';
import 'package:muzik_app/models/song_model.dart';
import 'package:muzik_app/widgets/google_logo_painter.dart';
import 'package:muzik_app/widgets/custom_bottom_sheet.dart';
import 'package:muzik_app/widgets/custom_snack_bar.dart';
import 'package:muzik_app/widgets/custom_app_bar.dart';
import 'package:muzik_app/widgets/premium_badge.dart';
import 'package:muzik_app/pages/settings_page.dart';
import 'package:muzik_app/pages/lists_page.dart';
import 'package:muzik_app/custom_icons.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:muzik_app/pages/artist_detail_page.dart';
import 'package:muzik_app/services/audius_service.dart';
import 'package:muzik_app/providers/language_provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:muzik_app/widgets/device_cover_placeholder.dart';
import 'package:muzik_app/services/custom_winning_add.dart';
import 'package:muzik_app/pages/login_page.dart';
import 'package:muzik_app/utils/responsive.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  static void showFollowedArtists(BuildContext context, SongProvider provider) {
    final langProvider = context.read<LanguageProvider>();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 750),
                  child: Consumer<SongProvider>(
                    builder: (context, songProvider, child) {
                      return Column(
                        children: [
                          Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    color: Colors.white, size: 32),
                                onPressed: () => Navigator.pop(pageContext),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                const SizedBox(height: 8),
                                Text(
                                  langProvider.t('following'),
                                  style: TextStyle(
                                    color: Theme.of(context).primaryColor,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (songProvider.followedArtists.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(32.0),
                                    child: Text(
                                      langProvider.t('no_followed_artists'),
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  )
                                else
                                  Expanded(
                                    child: GridView.builder(
                                      shrinkWrap: true,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: Responsive.gridColumns(
                                            context,
                                            phone: 3,
                                            tablet: 5,
                                            wide: 6),
                                        childAspectRatio: 0.8,
                                        crossAxisSpacing: 16,
                                        mainAxisSpacing: 16,
                                      ),
                                      itemCount:
                                          songProvider.followedArtists.length,
                                      itemBuilder: (context, index) {
                                        final artistName =
                                            songProvider.followedArtists[index];

                                        return _FollowedArtistTile(
                                          artistName: artistName,
                                          songProvider: songProvider,
                                        );
                                      },
                                    ),
                                  ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _isLoading = false;
  late AnimationController _controller;
  Color? _dominantColor;
  String? _currentSongId;

  // Şarkı ID'sine göre çıkarılan renkleri önbellekte (RAM) tutarız
  static final Map<String, Color> _colorCache = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final currentSong = context.watch<SongProvider>().currentSong;
    if (currentSong != null && currentSong.id != _currentSongId) {
      _currentSongId = currentSong.id;
      _dominantColor = null; // Yeni şarkı yüklenirken varsayılana dön
      _extractColor(currentSong);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<AuthProvider>().reloadUser();
    }
  }

  // Şarkının kapak resminden baskın rengi çıkaran fonksiyon
  Future<void> _extractColor(Song song) async {
    // Eğer renk daha önce çıkarıldıysa tekrar hesaplama, cache'den al
    if (_colorCache.containsKey(song.id)) {
      if (mounted) {
        setState(() => _dominantColor = _colorCache[song.id]);
      }
      return;
    }

    try {
      ImageProvider imageProvider;
      if (song.localImagePath != null &&
          File(song.localImagePath!).existsSync()) {
        imageProvider = FileImage(File(song.localImagePath!));
      } else {
        imageProvider = CachedNetworkImageProvider(song.coverUrl);
      }

      final generator = await PaletteGenerator.fromImageProvider(
        imageProvider,
        size: const Size(100, 100),
        maximumColorCount: 20,
      );
      if (mounted) {
        final color = generator.dominantColor?.color ??
            generator.darkVibrantColor?.color ??
            generator.vibrantColor?.color;

        if (color != null) _colorCache[song.id] = color; // Rengi kaydet

        setState(() {
          _dominantColor = color;
        });
      }
    } catch (e) {
      debugPrint("Renk çekme hatası: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    // AuthProvider'ın önbelleğinden ziyade her zaman en güncel Firebase kullanıcısını alıyoruz
    final user = FirebaseAuth.instance.currentUser ?? authProvider.user;
    final songProvider = context.watch<SongProvider>();
    final langProvider = context.watch<LanguageProvider>();

    return Scaffold(
      extendBody: true,
      appBar: CustomAppBar(
        title: langProvider.t('profile'),
        showLeading: false,
        leading: kDebugMode
            ? Tooltip(
                message: langProvider.t('premium_test_mode'),
                child: Transform.scale(
                  scale: 0.72,
                  child: Switch(
                    value: songProvider.isPremiumTestMode,
                    onChanged: songProvider.setPremiumTestMode,
                    activeColor: Theme.of(context).primaryColor,
                  ),
                ),
              )
            : null,
        actions: [
          if (songProvider.hasPremiumAccess)
            const Padding(
              padding: EdgeInsets.only(right: 16.0),
              child: Center(child: PremiumBadge()),
            ),
          if (!songProvider.hasPremiumAccess)
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Center(
                child: GestureDetector(
                  onTap: () => CustomWinningAd.showCoinScreen(context),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color:
                              Theme.of(context).primaryColor.withOpacity(0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withOpacity(0.25),
                                Colors.white.withOpacity(0.1),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.2),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                    begin: songProvider.coins.toDouble(),
                                    end: songProvider.coins.toDouble()),
                                duration: const Duration(milliseconds: 1200),
                                curve: Curves.easeOutExpo,
                                builder: (context, value, child) {
                                  return Text(
                                    '${value.toInt()}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                        fontSize: 14),
                                  );
                                },
                              ),
                              const SizedBox(width: 6),
                              Image.asset(
                                  'assets/trend_menu_icons/jeton_processed.png',
                                  width: 18,
                                  height: 18,
                                  fit: BoxFit.contain),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: user == null
                ? Center(child: _buildLoginButton(context, authProvider))
                : _buildUserProfile(context, authProvider, user),
          ),
        ],
      ),
    );
  }

  // Giriş Yapılmamışsa Gösterilecek Kutu
  Widget _buildLoginButton(BuildContext context, AuthProvider provider) {
    final langProvider = context.watch<LanguageProvider>();

    if (_isLoading) {
      return const CircularProgressIndicator();
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomIcons.svgIcon(
              CustomIcons.lockOutline,
              size: 80,
              color: Colors.grey,
            ),
            const SizedBox(height: 24),
            Text(
              langProvider.t('login_to_continue'),
              style: const TextStyle(color: Colors.grey, fontSize: 16),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      Theme.of(context).primaryColor.withOpacity(0.8),
                  foregroundColor:
                      Theme.of(context).primaryColor.computeLuminance() > 0.5
                          ? Colors.white
                          : Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 1,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const LoginPage()),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.login_rounded),
                    const SizedBox(width: 12),
                    Text(
                      langProvider.t('login'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverPlaceholder(
      {double width = double.infinity, double height = double.infinity}) {
    return DeviceCoverPlaceholder(
      width: width == double.infinity ? null : width,
      height: height == double.infinity ? null : height,
      borderRadius: 4,
      logoColor: Theme.of(context).primaryColor,
    );
  }

  Widget _buildSingleImage(Song song) {
    if (song.localImagePath != null &&
        File(song.localImagePath!).existsSync()) {
      return ClipRect(
          child: Image.file(
        File(song.localImagePath!),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheHeight: 200,
        cacheWidth: 200,
        errorBuilder: (c, e, s) => _buildCoverPlaceholder(),
      ));
    }
    return ClipRect(
      child: CachedNetworkImage(
        imageUrl: song.coverUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        memCacheHeight: 200,
        memCacheWidth: 200,
        errorWidget: (context, url, error) => _buildCoverPlaceholder(),
      ),
    );
  }

  Widget _buildFolderGridCover(MusicFolder folder) {
    final songs = folder.songs;

    Widget buildDefaultCover() {
      if (songs.isEmpty) {
        return _buildCoverPlaceholder();
      }

      if (songs.length < 4) {
        return _buildSingleImage(songs.first);
      }

      return Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(child: _buildSingleImage(songs[0])),
                Expanded(child: _buildSingleImage(songs[1])),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(child: _buildSingleImage(songs[2])),
                Expanded(child: _buildSingleImage(songs[3])),
              ],
            ),
          ),
        ],
      );
    }

    if (folder.customImagePath != null &&
        File(folder.customImagePath!).existsSync()) {
      return Image.file(
        File(folder.customImagePath!),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) => buildDefaultCover(),
      );
    }
    return buildDefaultCover();
  }

  Widget _buildProfileSectionTitle(
    BuildContext context,
    String title,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).primaryColor, size: 20),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileMetric({
    required BuildContext context,
    required String title,
    required String value,
    required String icon,
    required VoidCallback onTap,
    bool showDivider = false,
  }) {
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          onTap: onTap,
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: CustomIcons.svgIcon(
                icon,
                color: Theme.of(context).primaryColor,
                size: 20,
              ),
            ),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: Colors.grey.shade300,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.grey.shade600,
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: 70,
            color: Colors.white.withValues(alpha: 0.07),
          ),
      ],
    );
  }

  Widget _buildLibraryPreviewRow({
    required BuildContext context,
    required String title,
    required IconData icon,
    required int itemCount,
    required List<Widget> previews,
    required String emptyMessage,
  }) {
    final accent = Theme.of(context).primaryColor;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 19),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (itemCount > 3)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8A43B).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '+${itemCount - 3}',
                    style: const TextStyle(
                      color: Color(0xFFFFD978),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: itemCount == 0
                ? Text(
                    emptyMessage,
                    style: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 12,
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: previews,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLibraryCard(
    BuildContext context,
    SongProvider provider,
    LanguageProvider language,
  ) {
    final folders = provider.folders;
    final favorites = provider.favoriteSongs;
    final recentlyPlayed = provider.recentlyPlayed;
    final followedArtists = provider.followedArtists;

    Widget songPreview(Song song) {
      final isDeviceSong = song.isDeviceSong;
      return ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: SizedBox(
          width: isDeviceSong ? 42 : 64,
          height: isDeviceSong ? 42 : 36,
          child: _buildSingleImage(song),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ListelerPage()),
          ),
          child: _buildSettingsCard(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.library_music_rounded,
                        color: Theme.of(context).primaryColor,
                        size: 20,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          language.t('library'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade600,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Divider(color: Colors.white.withValues(alpha: 0.08)),
                  _buildLibraryPreviewRow(
                    context: context,
                    title: language.t('my_playlists'),
                    icon: Icons.queue_music_rounded,
                    itemCount: folders.length,
                    emptyMessage: language.t('no_playlists_yet'),
                    previews: folders
                        .take(3)
                        .map(
                          (folder) => ClipRRect(
                            key: ValueKey(folder.name),
                            borderRadius: BorderRadius.circular(7),
                            child: SizedBox(
                              width: 64,
                              height: 36,
                              child: _buildFolderGridCover(folder),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  Divider(color: Colors.white.withValues(alpha: 0.07)),
                  _buildLibraryPreviewRow(
                    context: context,
                    title: language.t('favorites'),
                    icon: Icons.favorite_rounded,
                    itemCount: favorites.length,
                    emptyMessage: language.t('no_favorites_yet'),
                    previews: favorites.take(3).map(songPreview).toList(),
                  ),
                  Divider(color: Colors.white.withValues(alpha: 0.07)),
                  _buildLibraryPreviewRow(
                    context: context,
                    title: language.t('recently_played'),
                    icon: Icons.history_rounded,
                    itemCount: recentlyPlayed.length,
                    emptyMessage: language.t('no_recently_played'),
                    previews: recentlyPlayed.take(3).map(songPreview).toList(),
                  ),
                  Divider(color: Colors.white.withValues(alpha: 0.07)),
                  _buildLibraryPreviewRow(
                    context: context,
                    title: language.t('following'),
                    icon: Icons.people_rounded,
                    itemCount: followedArtists.length,
                    emptyMessage: language.t('no_followed_artists'),
                    previews: followedArtists.take(3).map((artist) {
                      return _ArtistPreviewAvatar(
                        key: ValueKey(artist),
                        artistName: artist,
                        songProvider: provider,
                        size: 42,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileAvatar(
    BuildContext context,
    AuthProvider provider,
    dynamic user,
    double size,
  ) {
    final photoUrl = user.photoURL as String?;
    ImageProvider? photo;
    if (photoUrl != null) {
      if (photoUrl.startsWith('http')) {
        photo = CachedNetworkImageProvider(photoUrl);
      } else {
        photo = FileImage(File(photoUrl));
      }
    }

    return StreamBuilder<PlayerState>(
      stream: context.read<SongProvider>().playerStateStream,
      builder: (context, snapshot) {
        final playing = snapshot.data?.playing ?? false;
        if (playing && !_controller.isAnimating) {
          _controller.repeat();
        } else if (!playing && _controller.isAnimating) {
          _controller.stop();
        }

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).scaffoldBackgroundColor,
              gradient: playing
                  ? SweepGradient(
                      colors: [
                        Colors.transparent,
                        _dominantColor ?? Theme.of(context).primaryColor,
                        Colors.transparent,
                      ],
                      stops: const [0, 0.5, 1],
                      transform: GradientRotation(
                        _controller.value * 2 * math.pi,
                      ),
                    )
                  : null,
            ),
            child: child,
          ),
          child: GestureDetector(
            onTap: () => _showProfilePictureDialog(context, provider, user),
            child: Hero(
              tag: 'profilePic',
              child: CircleAvatar(
                radius: size / 2,
                backgroundImage: photo,
                child: photo == null
                    ? Icon(
                        Icons.person,
                        size: size * 0.55,
                        color: Colors.white.withOpacity(0.9),
                      )
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }

  // Giriş Yapılmışsa Gösterilecek Profil
  Widget _buildUserProfile(
    BuildContext context,
    AuthProvider provider,
    dynamic user,
  ) {
    final songProvider = context.watch<SongProvider>();
    final langProvider = context.watch<LanguageProvider>();
    final favoriteCount = songProvider.favoriteSongs.length;
    final totalSeconds = songProvider.totalListeningSeconds;

    final isTablet = Responsive.isTabletOrLandscape(context);
    final listeningTime = totalSeconds < 60
        ? '${totalSeconds}sn'
        : totalSeconds < 3600
            ? '${totalSeconds ~/ 60}dk'
            : '${(totalSeconds / 3600).toStringAsFixed(1)}sa';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16.0,
        16.0,
        16.0,
        (songProvider.currentSong != null ? 160.0 : 40.0) +
            MediaQuery.of(
              context,
            ).padding.bottom, // MiniPlayer altındakilerin ezilmemesi için
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isTablet ? 720 : double.infinity,
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    _buildProfileAvatar(
                      context,
                      provider,
                      user,
                      Responsive.isTabletOrLandscape(context) ? 96 : 82,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.displayName ?? langProvider.t('user'),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            user.email ?? '',
                            style: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (user.email != null) ...[
                            const SizedBox(height: 10),
                            (user.emailVerified as bool)
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.blueAccent
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: Colors.blueAccent
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.verified_rounded,
                                          color: Colors.blueAccent,
                                          size: 15,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          langProvider.t('verified_account'),
                                          style: const TextStyle(
                                            color: Colors.blueAccent,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : _buildVerificationBanner(context, provider),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _buildLibraryCard(context, songProvider, langProvider),
              const SizedBox(height: 8),
              _buildProfileSectionTitle(
                context,
                langProvider.t('settings'),
                Icons.settings_rounded,
              ),
              _buildSettingsCard(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SettingsPage(),
                    ),
                  ),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .primaryColor
                          .withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.settings_rounded,
                      color: Theme.of(context).primaryColor,
                    ),
                  ),
                  title: Text(
                    langProvider.t('settings'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              _buildProfileSectionTitle(
                context,
                langProvider.t('your_activity'),
                Icons.insights_rounded,
              ),
              _buildSettingsCard(
                child: Column(
                  children: [
                    _buildProfileMetric(
                      context: context,
                      title: langProvider.t('favorites'),
                      value: favoriteCount.toString(),
                      icon: CustomIcons.favoriteRounded,
                      onTap: () =>
                          _showFavoritesBottomSheet(context, songProvider),
                      showDivider: true,
                    ),
                    _buildProfileMetric(
                      context: context,
                      title: langProvider.t('following'),
                      value: songProvider.followedArtists.length.toString(),
                      icon: CustomIcons.person,
                      onTap: () => ProfilePage.showFollowedArtists(
                        context,
                        songProvider,
                      ),
                      showDivider: true,
                    ),
                    _buildProfileMetric(
                      context: context,
                      title: langProvider.t('duration'),
                      value: listeningTime,
                      icon: CustomIcons.timerRounded,
                      onTap: () => _showListeningHistoryBottomSheet(
                        context,
                        songProvider,
                      ),
                      showDivider: true,
                    ),
                    _buildProfileMetric(
                      context: context,
                      title: langProvider.t('most_played'),
                      value: songProvider.mostPlayed.length.toString(),
                      icon: CustomIcons.trending,
                      onTap: () =>
                          _showMostPlayedBottomSheet(context, songProvider),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: TextButton(
                  onPressed: () => _showSignOutBottomSheet(context, provider),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CustomIcons.svgIcon(
                        CustomIcons.logout,
                        color: Colors.redAccent,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        langProvider.t('sign_out'),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showProfilePictureDialog(
    BuildContext outerContext,
    AuthProvider provider,
    dynamic user,
  ) {
    final photoUrl = user.photoURL;
    final langProvider = outerContext.read<LanguageProvider>();
    Offset offset = Offset.zero;
    bool isDragging = false;
    final screenSize = MediaQuery.sizeOf(outerContext);
    final dialogImageSize = math.min(
      math.min(screenSize.width * 0.85, screenSize.height * 0.55),
      560.0,
    );

    showDialog(
      context: outerContext,
      useSafeArea:
          false, // Arka plan bulanıklığının tüm ekranı (Durum çubuğu dahil) kaplamasını sağlar
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (statefulContext, setState) {
            return GestureDetector(
              onTap: () => Navigator.pop(
                  statefulContext), // Bulanık alana dokunulduğunda çıkış
              behavior: HitTestBehavior.opaque,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  color: Colors.transparent,
                  alignment: Alignment.center,
                  child: GestureDetector(
                    onTap:
                        () {}, // Resme veya isme tıklandığında arka planın tetiklenmesini önler
                    onPanUpdate: (details) {
                      setState(() {
                        offset += details.delta;
                        isDragging = true;
                      });
                    },
                    onPanEnd: (details) {
                      // Eğer 100 pikselden fazla kaydırıldıysa veya hızlıca fırlatıldıysa pencereyi kapat
                      if (offset.distance > 100 ||
                          details.velocity.pixelsPerSecond.distance > 800) {
                        Navigator.pop(statefulContext);
                      } else {
                        // Yeterince kaydırılmadıysa yaylanarak (bounce) geri dönsün
                        setState(() {
                          offset = Offset.zero;
                          isDragging = false;
                        });
                      }
                    },
                    child: AnimatedContainer(
                      duration: isDragging
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      transform: Matrix4.translationValues(
                        offset.dx,
                        offset.dy,
                        0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Hero(
                            tag: 'profilePic',
                            child: Container(
                              width: dialogImageSize,
                              height: dialogImageSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.grey.shade800,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.6),
                                    blurRadius: 30,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: photoUrl != null
                                    ? (photoUrl.startsWith('http')
                                        ? CachedNetworkImage(
                                            imageUrl: photoUrl,
                                            fit: BoxFit.cover,
                                            width: dialogImageSize,
                                            height: dialogImageSize,
                                          )
                                        : Image.file(
                                            File(photoUrl),
                                            fit: BoxFit.cover,
                                            width: dialogImageSize,
                                            height: dialogImageSize,
                                          ))
                                    : Icon(
                                        Icons.person,
                                        size: dialogImageSize * 0.47,
                                        color: Colors.white.withOpacity(0.9),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            user.displayName ?? langProvider.t('user'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              shadows: [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 10,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 16),
                          Container(
                            decoration: BoxDecoration(
                              color: Theme.of(
                                outerContext,
                              ).primaryColor.withOpacity(0.2),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Theme.of(
                                  outerContext,
                                ).primaryColor.withOpacity(0.5),
                                width: 1.5,
                              ),
                            ),
                            child: IconButton(
                              icon: CustomIcons.svgIcon(
                                CustomIcons.edit,
                                color: Colors.white,
                                size: 24,
                              ),
                              onPressed: () {
                                Navigator.pop(statefulContext);
                                _showEditProfileBottomSheet(
                                  outerContext, // Orijinal ve bozulmayan context'i aktarıyoruz
                                  provider,
                                  user.displayName,
                                  user.photoURL,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSettingsCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade900.withOpacity(0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: child,
    );
  }

  Widget _buildLeadingIcon(Color color, Widget icon) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: icon,
    );
  }

  // Cloudinary Resim Yükleme Fonksiyonu
  Future<String?> _uploadToCloudinary(String imagePath) async {
    const String cloudName = "doe2nzhgx"; // Cloudinary Cloud Name

    // Cloudinary preset adında genellikle boşluk veya Türkçe karakter olmaz.
    const String uploadPreset = "oyn_music";

    try {
      String fileName = imagePath.split('/').last;
      FormData formData = FormData.fromMap({
        "file": await MultipartFile.fromFile(imagePath, filename: fileName),
        "upload_preset": uploadPreset,
        "folder": "user_profiles", // İsteğe bağlı klasör adı
      });

      Response response = await Dio().post(
        "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
        data: formData,
      );

      if (response.statusCode == 200) {
        String url = response.data["secure_url"];
        // URL'ye otomatik boyutlandırma ve optimizasyon ekle (400x400)
        if (url.contains("/upload/")) {
          // w_400,h_400: Boyutlandırma, c_fill: Kırpma, q_auto: Kalite optimizasyonu
          url = url.replaceFirst(
            "/upload/",
            "/upload/w_400,h_400,c_fill,q_auto/",
          );
        }
        // Cache (Önbellek) sorununu önlemek için URL sonuna benzersiz bir zaman damgası ekliyoruz
        url = "$url?t=${DateTime.now().millisecondsSinceEpoch}";
        return url;
      }
    } catch (e) {
      if (e is DioException) {
        debugPrint(
            "Cloudinary Upload Hatası: ${e.response?.data ?? e.message}");
      } else {
        debugPrint("Cloudinary Upload Hatası: $e");
      }
    }
    return null;
  }

  void _showEditProfileBottomSheet(
    BuildContext context,
    AuthProvider provider,
    String? currentName,
    String? currentPhotoUrl,
  ) {
    final langProvider = context.read<LanguageProvider>();
    final TextEditingController controller = TextEditingController(
      text: currentName,
    );
    String? selectedImagePath;

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            resizeToAvoidBottomInset: false,
            body: SafeArea(
              child: StatefulBuilder(
                builder: (modalContext, setModalState) => Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: IconButton(
                              icon: const Icon(Icons.close_rounded,
                                  color: Colors.white, size: 32),
                              onPressed: () => Navigator.pop(pageContext),
                            ),
                          ),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.only(
                              bottom:
                                  MediaQuery.of(pageContext).viewInsets.bottom,
                              left: 24,
                              right: 24,
                              top: 8,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  langProvider.t('edit_profile'),
                                  style: TextStyle(
                                    color: Theme.of(context).primaryColor,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Center(
                                  child: GestureDetector(
                                    onTap: () async {
                                      final ImagePicker picker = ImagePicker();
                                      final XFile? image =
                                          await picker.pickImage(
                                        source: ImageSource.gallery,
                                      );
                                      if (image != null) {
                                        // Çentik ve saat engellemesini kaldırmak için telefonu geçici olarak tam ekran yapıyoruz
                                        SystemChrome.setEnabledSystemUIMode(
                                            SystemUiMode.immersiveSticky);

                                        CroppedFile? croppedFile;
                                        try {
                                          croppedFile =
                                              await ImageCropper().cropImage(
                                            sourcePath: image.path,
                                            aspectRatio: const CropAspectRatio(
                                              ratioX: 1,
                                              ratioY: 1,
                                            ),
                                            uiSettings: [
                                              AndroidUiSettings(
                                                toolbarTitle: langProvider
                                                    .t('crop_photo'),
                                                toolbarColor:
                                                    Colors.grey.shade900,
                                                statusBarColor:
                                                    Colors.grey.shade900,
                                                toolbarWidgetColor:
                                                    Colors.white,
                                                initAspectRatio:
                                                    CropAspectRatioPreset
                                                        .square,
                                                lockAspectRatio: true,
                                                hideBottomControls: false,
                                                backgroundColor: Colors.black,
                                                activeControlsWidgetColor:
                                                    Theme.of(
                                                  context,
                                                ).primaryColor,
                                              ),
                                              IOSUiSettings(
                                                title: langProvider
                                                    .t('crop_photo'),
                                                aspectRatioLockEnabled: true,
                                                resetAspectRatioEnabled: false,
                                                doneButtonTitle: langProvider.t(
                                                    'save'), // iOS cihazlar için buton yazısı
                                                cancelButtonTitle:
                                                    langProvider.t('cancel'),
                                              ),
                                            ],
                                          );
                                        } finally {
                                          // Kırpma ekranı kapandıktan sonra (başarılı veya iptal) orijinal çubuğu geri getir
                                          SystemChrome.setEnabledSystemUIMode(
                                              SystemUiMode.edgeToEdge);
                                        }

                                        if (croppedFile != null &&
                                            context.mounted) {
                                          setModalState(() {
                                            selectedImagePath =
                                                croppedFile!.path;
                                          });
                                        }
                                      }
                                    },
                                    child: Stack(
                                      children: [
                                        Container(
                                          width: 100,
                                          height: 100,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.grey.shade800,
                                          ),
                                          child: ClipOval(
                                            child: selectedImagePath != null
                                                ? Image.file(
                                                    File(selectedImagePath!),
                                                    fit: BoxFit.cover,
                                                    width: 100,
                                                    height: 100,
                                                  )
                                                : (currentPhotoUrl != null &&
                                                        !currentPhotoUrl
                                                            .contains(
                                                          'googleusercontent.com',
                                                        ))
                                                    ? (currentPhotoUrl
                                                            .startsWith('http')
                                                        ? CachedNetworkImage(
                                                            imageUrl:
                                                                currentPhotoUrl,
                                                            fit: BoxFit.cover,
                                                            width: 100,
                                                            height: 100,
                                                            placeholder:
                                                                (context,
                                                                        url) =>
                                                                    const Icon(
                                                              Icons.person,
                                                              size: 60,
                                                              color:
                                                                  Colors.white,
                                                            ),
                                                            errorWidget:
                                                                (context, url,
                                                                        error) =>
                                                                    const Icon(
                                                              Icons.person,
                                                              size: 60,
                                                              color:
                                                                  Colors.white,
                                                            ),
                                                          )
                                                        : Image.file(
                                                            File(
                                                                currentPhotoUrl),
                                                            fit: BoxFit.cover,
                                                            width: 100,
                                                            height: 100,
                                                          ))
                                                    : Icon(
                                                        Icons.person,
                                                        size: 60,
                                                        color: Colors.white
                                                            .withOpacity(0.9),
                                                      ),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: 0,
                                          right: 0,
                                          child: Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.grey.shade900,
                                                width: 2,
                                              ),
                                            ),
                                            child: CustomIcons.svgIcon(
                                              CustomIcons.cameraAlt,
                                              size: 16,
                                              color: Colors.black,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                TextField(
                                  controller: controller,
                                  autofocus: true,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    hintText: langProvider.t('new_name'),
                                    hintStyle:
                                        TextStyle(color: Colors.grey.shade500),
                                    filled: true,
                                    fillColor: Colors.grey.shade800,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  width: double.infinity,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                          sigmaX: 10, sigmaY: 10),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .primaryColor
                                              .withOpacity(0.2),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: Theme.of(
                                              context,
                                            ).primaryColor.withOpacity(0.5),
                                            width: 1.5,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Theme.of(
                                                context,
                                              ).primaryColor.withOpacity(0.2),
                                              blurRadius: 15,
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            onTap: () async {
                                              if (controller.text
                                                  .trim()
                                                  .isEmpty) return;
                                              try {
                                                bool isSuccess = true;
                                                await provider
                                                    .updateDisplayName(
                                                  controller.text.trim(),
                                                );
                                                if (selectedImagePath != null) {
                                                  if (context.mounted) {
                                                    CustomSnackBar.showInfo(
                                                      context: context,
                                                      message: langProvider.t(
                                                        'uploading_profile_picture',
                                                      ),
                                                    );
                                                  }
                                                  String? cloudUrl =
                                                      await _uploadToCloudinary(
                                                    selectedImagePath!,
                                                  );
                                                  if (cloudUrl != null) {
                                                    await FirebaseAuth
                                                        .instance.currentUser
                                                        ?.updatePhotoURL(
                                                            cloudUrl);

                                                    // AuthProvider'ın Firestore'dan eski veriyi çekmesini önlemek için veritabanını da güncelliyoruz
                                                    try {
                                                      await FirebaseFirestore
                                                          .instance
                                                          .collection('users')
                                                          .doc(FirebaseAuth
                                                              .instance
                                                              .currentUser!
                                                              .uid)
                                                          .set(
                                                              {
                                                            'photoURL': cloudUrl
                                                          },
                                                              SetOptions(
                                                                  merge: true));
                                                    } catch (e) {}

                                                    await provider
                                                        .reloadUser(); // AuthProvider'ı ve dinleyen her sayfayı (Trendler vb.) yenile
                                                    if (context.mounted)
                                                      setState(() {});
                                                  } else {
                                                    isSuccess = false;
                                                    if (context.mounted) {
                                                      CustomSnackBar.showError(
                                                        context: context,
                                                        message: langProvider.t(
                                                          'error_uploading_picture',
                                                        ),
                                                      );
                                                    }
                                                  }
                                                }
                                                if (isSuccess &&
                                                    context.mounted) {
                                                  Navigator.pop(pageContext);
                                                  setState(
                                                    () {},
                                                  ); // Tüm UI'ın yenilenmesini garantile
                                                  CustomSnackBar.showSuccess(
                                                    context: context,
                                                    message: langProvider
                                                        .t('profile_updated'),
                                                  );
                                                }
                                              } catch (e) {
                                                if (context.mounted) {
                                                  CustomSnackBar.showError(
                                                    context: context,
                                                    message:
                                                        "${langProvider.t('error')}: $e",
                                                  );
                                                }
                                              }
                                            },
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 16),
                                              child: Center(
                                                child: Text(
                                                  langProvider.t('save'),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  void _showSignOutBottomSheet(BuildContext context, AuthProvider provider) {
    final langProvider = context.read<LanguageProvider>();
    CustomBottomSheet.show(
      context: context,
      title: langProvider.t('sign_out'),
      message: langProvider.t('sign_out_desc'),
      primaryButtonText: langProvider.t('sign_out'),
      primaryButtonColor: Colors.redAccent,
      secondaryButtonText: langProvider.t('cancel'),
      onPrimaryButtonTap: () async {
        Navigator.pop(context);
        await provider.signOut();
        if (context.mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          CustomSnackBar.showInfo(
            context: context,
            message: langProvider.t('signed_out'),
          );
        }
      },
    );
  }

  void _showListeningHistoryBottomSheet(
    BuildContext context,
    SongProvider provider,
  ) {
    final langProvider = context.read<LanguageProvider>();

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 32),
                            onPressed: () => Navigator.pop(pageContext),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const SizedBox(height: 8),
                            Text(
                              langProvider.t('recently_played'),
                              style: TextStyle(
                                color: Theme.of(context).primaryColor,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (provider.recentlyPlayed.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(32.0),
                                child: Text(
                                  langProvider.t('no_recently_played'),
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                            else
                              Expanded(
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  itemCount: provider.recentlyPlayed.length,
                                  itemBuilder: (context, index) {
                                    final song = provider.recentlyPlayed[index];
                                    final listenedSeconds =
                                        provider.getSongListeningSeconds(
                                      song.id,
                                    );

                                    String durationString =
                                        "$listenedSeconds sn";
                                    if (listenedSeconds >= 60) {
                                      durationString =
                                          "${listenedSeconds ~/ 60} dk ${(listenedSeconds % 60).toString().padLeft(2, '0')} sn";
                                    }

                                    return ListTile(
                                      leading: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: CachedNetworkImage(
                                          imageUrl: song.coverUrl,
                                          width: song.isDeviceSong ? 56 : 71,
                                          height: song.isDeviceSong ? 56 : 40,
                                          fit: BoxFit.cover,
                                          errorWidget: (context, url, error) =>
                                              _buildCoverPlaceholder(
                                                  width: song.isDeviceSong
                                                      ? 56
                                                      : 71,
                                                  height: song.isDeviceSong
                                                      ? 56
                                                      : 40),
                                        ),
                                      ),
                                      title: Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      subtitle: Text(
                                        song.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: Text(
                                        durationString,
                                        style: TextStyle(
                                            color:
                                                Theme.of(context).primaryColor),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  void _showMostPlayedBottomSheet(BuildContext context, SongProvider provider) {
    final langProvider = context.read<LanguageProvider>();

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 32),
                            onPressed: () => Navigator.pop(pageContext),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const SizedBox(height: 8),
                            Text(
                              langProvider.t('most_played'),
                              style: TextStyle(
                                color: Theme.of(context).primaryColor,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (provider.mostPlayed.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(32.0),
                                child: Text(
                                  langProvider.t('not_enough_data'),
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                            else
                              Expanded(
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  itemCount: provider.mostPlayed.length,
                                  itemBuilder: (context, index) {
                                    final song = provider.mostPlayed[index];
                                    final playCount = provider
                                        .mostPlayedData[index]['count'] as int;

                                    if (index == 0) {
                                      return Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          GestureDetector(
                                            onTap: () {
                                              provider.playSong(
                                                  song, provider.mostPlayed);
                                              Navigator.pop(pageContext);
                                            },
                                            child: Container(
                                              margin: const EdgeInsets.fromLTRB(
                                                  16, 8, 16, 16),
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: Theme.of(
                                                  context,
                                                )
                                                    .primaryColor
                                                    .withOpacity(0.15),
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                border: Border.all(
                                                  color: Theme.of(
                                                    context,
                                                  )
                                                      .primaryColor
                                                      .withOpacity(0.5),
                                                  width: 1.5,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Theme.of(
                                                      context,
                                                    )
                                                        .primaryColor
                                                        .withOpacity(0.1),
                                                    blurRadius: 15,
                                                    offset: const Offset(0, 5),
                                                  ),
                                                ],
                                              ),
                                              child: Row(
                                                children: [
                                                  ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    child: song.localImagePath !=
                                                                null &&
                                                            File(
                                                              song.localImagePath!,
                                                            ).existsSync()
                                                        ? Image.file(
                                                            File(song
                                                                .localImagePath!),
                                                            width: 128,
                                                            height: 72,
                                                            fit: BoxFit.cover,
                                                          )
                                                        : CachedNetworkImage(
                                                            imageUrl:
                                                                song.coverUrl,
                                                            width: 128,
                                                            height: 72,
                                                            fit: BoxFit.cover,
                                                            errorWidget: (
                                                              context,
                                                              url,
                                                              error,
                                                            ) =>
                                                                Container(
                                                              width: 128,
                                                              height: 72,
                                                              decoration:
                                                                  BoxDecoration(
                                                                gradient:
                                                                    LinearGradient(
                                                                  colors: [
                                                                    Colors.grey
                                                                        .shade800,
                                                                    Colors.grey
                                                                        .shade900,
                                                                  ],
                                                                  begin: Alignment
                                                                      .topLeft,
                                                                  end: Alignment
                                                                      .bottomRight,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                  ),
                                                  const SizedBox(width: 16),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          langProvider
                                                              .t('most_played')
                                                              .toUpperCase(),
                                                          style: TextStyle(
                                                            color: Theme.of(
                                                                    context)
                                                                .primaryColor,
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w900,
                                                            letterSpacing: 1.2,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            height: 4),
                                                        Text(
                                                          song.title,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 18,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            height: 2),
                                                        Text(
                                                          song.artist,
                                                          maxLines: 1,
                                                          style: TextStyle(
                                                            color: Colors
                                                                .grey.shade300,
                                                            fontSize: 14,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Text(
                                                    "$playCount ${langProvider.t('times')}",
                                                    style: TextStyle(
                                                      color: Theme.of(context)
                                                          .primaryColor,
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const Positioned(
                                            top: -2,
                                            left: 4,
                                            child: _PulsingStar(),
                                          ),
                                        ],
                                      );
                                    }

                                    return ListTile(
                                      leading: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: song.localImagePath != null &&
                                                File(song.localImagePath!)
                                                    .existsSync()
                                            ? Image.file(
                                                File(song.localImagePath!),
                                                width:
                                                    song.isDeviceSong ? 56 : 71,
                                                height:
                                                    song.isDeviceSong ? 56 : 40,
                                                fit: BoxFit.cover,
                                              )
                                            : CachedNetworkImage(
                                                imageUrl: song.coverUrl,
                                                width:
                                                    song.isDeviceSong ? 56 : 71,
                                                height:
                                                    song.isDeviceSong ? 56 : 40,
                                                fit: BoxFit.cover,
                                                errorWidget: (context, url,
                                                        error) =>
                                                    _buildCoverPlaceholder(
                                                        width: song.isDeviceSong
                                                            ? 56
                                                            : 71,
                                                        height:
                                                            song.isDeviceSong
                                                                ? 56
                                                                : 40),
                                              ),
                                      ),
                                      title: Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Colors.white),
                                      ),
                                      subtitle: Text(
                                        song.artist,
                                        maxLines: 1,
                                        style: TextStyle(
                                            color: Colors.grey.shade400),
                                      ),
                                      trailing: Text(
                                        "$playCount ${langProvider.t('times')}",
                                        style: TextStyle(
                                          color: Theme.of(context).primaryColor,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      onTap: () {
                                        provider.playSong(
                                            song, provider.mostPlayed);
                                        Navigator.pop(pageContext);
                                      },
                                    );
                                  },
                                ),
                              ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  void _showFavoritesBottomSheet(BuildContext context, SongProvider provider) {
    final langProvider = context.read<LanguageProvider>();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Consumer<SongProvider>(
                    builder: (context, songProvider, child) {
                      return Column(
                        children: [
                          Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    color: Colors.white, size: 32),
                                onPressed: () => Navigator.pop(pageContext),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                const SizedBox(height: 8),
                                Text(
                                  langProvider.t('favorites'),
                                  style: TextStyle(
                                    color: Theme.of(context).primaryColor,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (songProvider.favoriteSongs.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(32.0),
                                    child: Text(
                                      langProvider.t('no_favorites_yet'),
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  )
                                else
                                  Expanded(
                                    child: ListView.builder(
                                      shrinkWrap: true,
                                      itemCount:
                                          songProvider.favoriteSongs.length,
                                      itemBuilder: (context, index) {
                                        final song =
                                            songProvider.favoriteSongs[index];
                                        final duration = Duration(
                                            seconds: song.duration ?? 0);
                                        final durationString =
                                            "${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}";

                                        return ListTile(
                                          leading: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            child: song.localImagePath !=
                                                        null &&
                                                    File(song.localImagePath!)
                                                        .existsSync()
                                                ? Image.file(
                                                    File(song.localImagePath!),
                                                    width: song.isDeviceSong
                                                        ? 56
                                                        : 71,
                                                    height: song.isDeviceSong
                                                        ? 56
                                                        : 40,
                                                    fit: BoxFit.cover,
                                                  )
                                                : CachedNetworkImage(
                                                    imageUrl: song.coverUrl,
                                                    width: song.isDeviceSong
                                                        ? 56
                                                        : 71,
                                                    height: song.isDeviceSong
                                                        ? 56
                                                        : 40,
                                                    fit: BoxFit.cover,
                                                    errorWidget: (context, url,
                                                            error) =>
                                                        _buildCoverPlaceholder(
                                                            width:
                                                                song.isDeviceSong
                                                                    ? 56
                                                                    : 71,
                                                            height:
                                                                song.isDeviceSong
                                                                    ? 56
                                                                    : 40),
                                                  ),
                                          ),
                                          title: Text(
                                            song.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                color: Colors.white),
                                          ),
                                          subtitle: Text(
                                            song.artist,
                                            maxLines: 1,
                                            style: TextStyle(
                                                color: Colors.grey.shade400),
                                          ),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                durationString,
                                                style: TextStyle(
                                                  color: Theme.of(context)
                                                      .primaryColor,
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.check_circle_rounded,
                                                  color: Colors.greenAccent,
                                                  size: 20,
                                                ),
                                                onPressed: () {
                                                  songProvider
                                                      .toggleFavorite(song);
                                                },
                                              ),
                                            ],
                                          ),
                                          onTap: () {
                                            songProvider.playSong(
                                              song,
                                              songProvider.favoriteSongs,
                                            );
                                            Navigator.pop(
                                              pageContext,
                                            ); // Şarkıyı açtığında bottomsheet'i kapatır
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  Widget _buildVerificationBanner(BuildContext context, AuthProvider provider) {
    final langProvider = context.read<LanguageProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.mark_email_unread_rounded,
              color: Colors.orangeAccent,
              size: 15,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                langProvider.t('email_not_verified'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.orangeAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        TextButton(
          onPressed: () async {
            try {
              await provider.sendEmailVerification();
              if (context.mounted) {
                CustomSnackBar.showSuccess(
                  context: context,
                  message: langProvider.t('verification_sent'),
                );
              }
            } catch (e) {
              if (context.mounted) {
                CustomSnackBar.showError(
                  context: context,
                  message: e.toString().replaceAll('Exception: ', ''),
                );
              }
            }
          },
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            langProvider.t('verify_email'),
            style: const TextStyle(
              color: Colors.orangeAccent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ArtistPreviewAvatar extends StatefulWidget {
  const _ArtistPreviewAvatar({
    super.key,
    required this.artistName,
    required this.songProvider,
    required this.size,
  });

  final String artistName;
  final SongProvider songProvider;
  final double size;

  @override
  State<_ArtistPreviewAvatar> createState() => _ArtistPreviewAvatarState();
}

class _ArtistPreviewAvatarState extends State<_ArtistPreviewAvatar> {
  @override
  void initState() {
    super.initState();
    _loadAvatarIfNeeded();
  }

  @override
  void didUpdateWidget(covariant _ArtistPreviewAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artistName != widget.artistName) {
      _loadAvatarIfNeeded();
    }
  }

  Future<void> _loadAvatarIfNeeded() async {
    final avatar = widget.songProvider.getArtistAvatar(widget.artistName);
    if (avatar == null || avatar.isEmpty) {
      await widget.songProvider.fetchArtistAvatar(widget.artistName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatar = widget.songProvider.getArtistAvatar(widget.artistName);
    final imageUrl = avatar != null && avatar.isNotEmpty
        ? avatar
        : 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(widget.artistName)}&background=random&color=fff&size=100';

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          color: Colors.grey.shade800,
          alignment: Alignment.center,
          child: const Icon(Icons.person_rounded, color: Colors.white54),
        ),
        errorWidget: (context, url, error) => Container(
          color: Colors.grey.shade800,
          alignment: Alignment.center,
          child: const Icon(Icons.person_rounded, color: Colors.white54),
        ),
      ),
    );
  }
}

/// Takip edilen sanatçıyı dinamik resmiyle (Shimmer dahil) yükleyen özel liste elemanı
class _FollowedArtistTile extends StatefulWidget {
  final String artistName;
  final SongProvider songProvider;

  const _FollowedArtistTile({
    required this.artistName,
    required this.songProvider,
  });

  @override
  State<_FollowedArtistTile> createState() => _FollowedArtistTileState();
}

class _FollowedArtistTileState extends State<_FollowedArtistTile> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    // Eğer profil resmi bellekte varsa anında göster
    if (widget.songProvider.getArtistAvatar(widget.artistName) != null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    // Yoksa Youtube kanalındaki gerçek resmi çekilmesini bekle
    await widget.songProvider.fetchArtistAvatar(widget.artistName);

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final artistAvatar = widget.songProvider.getArtistAvatar(widget.artistName);
    final imageUrl = artistAvatar != null && artistAvatar.isNotEmpty
        ? artistAvatar
        : 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(widget.artistName)}&background=random&color=fff&size=100';

    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ArtistDetailPage(
              artistName: widget.artistName,
              songs: const [],
            ),
          ),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipOval(
                child: _isLoading
                    ? const _ProfileShimmer(
                        width: double.infinity,
                        height: double.infinity,
                        borderRadius: 0,
                      )
                    : Container(
                        color: Colors.grey.shade800,
                        child: Transform.scale(
                          scale: 1.0,
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) =>
                                const SizedBox(),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.artistName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Profil sayfası için özel Shimmer (İskelet Parlama) Efekti
class _ProfileShimmer extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const _ProfileShimmer({
    required this.width,
    required this.height,
    this.borderRadius = 8.0,
  });

  @override
  State<_ProfileShimmer> createState() => _ProfileShimmerState();
}

class _ProfileShimmerState extends State<_ProfileShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(-2.0 + (_controller.value * 4), 0.0),
              end: Alignment(0.0 + (_controller.value * 4), 0.0),
              colors: [
                Colors.grey.shade900,
                Colors.grey.shade800,
                Colors.grey.shade900,
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

class _PulsingStar extends StatefulWidget {
  const _PulsingStar();

  @override
  State<_PulsingStar> createState() => _PulsingStarState();
}

class _PulsingStarState extends State<_PulsingStar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true); // Durmadan tekrar eder (büyür ve küçülür)

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.2,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.scale(
        scale: _scaleAnimation.value,
        child: child,
      ),
      child: Icon(
        Icons.star_rounded,
        color: Theme.of(context).primaryColor,
        size: 36,
        shadows: [
          Shadow(
            color: Theme.of(context).primaryColor.withOpacity(0.5),
            blurRadius: 15,
            offset: const Offset(0, 0),
          ),
        ],
      ),
    );
  }
}
