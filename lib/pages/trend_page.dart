// lib/pages/trend_page.dart
//
// Bu sayfa, trend olan şarkıları grid görünümünde listeler.
// Şarkıların kapak resimleri, başlıkları ve sanatçı bilgileri gösterilir.
// Her şarkı için indirme butonu ve çalma özelliği sunar.
import 'package:muzik_app/models/song_model.dart';
import 'dart:ui';
import 'dart:io';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:muzik_app/providers/song_provider.dart';
import 'package:muzik_app/pages/artist_detail_page.dart';
import 'package:muzik_app/providers/auth_provider.dart';
import 'package:muzik_app/pages/profile_page.dart';
import 'package:muzik_app/services/audius_service.dart';
import 'package:muzik_app/custom_icons.dart';
import 'package:muzik_app/widgets/song_card.dart';
import 'package:muzik_app/widgets/song_grid_card.dart';
import 'package:muzik_app/pages/collections_page.dart';
import 'package:muzik_app/widgets/hero_loading_indicator.dart';
import 'package:muzik_app/widgets/custom_snack_bar.dart';
import 'package:muzik_app/pages/player_page.dart';
import 'package:muzik_app/providers/language_provider.dart';
import 'package:muzik_app/widgets/custom_bottom_sheet.dart';
import 'package:muzik_app/widgets/premium_badge.dart';
import 'package:muzik_app/pages/login_page.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:muzik_app/widgets/device_cover_placeholder.dart';
import 'package:muzik_app/services/custom_winning_add.dart';
import 'package:muzik_app/pages/favorites_page.dart';
import 'package:muzik_app/pages/downloads_page.dart';
import 'package:muzik_app/pages/recently_played_page.dart';
import 'package:muzik_app/main.dart';
import 'package:muzik_app/widgets/playing_equalizer_indicator.dart';
import 'package:muzik_app/utils/responsive.dart';

/// Trend şarkıları gösteren ana sayfa widget'ı
class TrendPage extends StatefulWidget {
  const TrendPage({super.key});

  @override
  State<TrendPage> createState() => _TrendPageState();
}

class _TrendPageState extends State<TrendPage> {
  ScrollController? _primaryScrollController;
  Timer? _collectionTimer;
  int _collectionOffset = 0;

  @override
  void initState() {
    super.initState();
    _collectionTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      setState(() {
        _collectionOffset++;
      });
    });
  }

  String _getGreeting(LanguageProvider langProvider, String? displayName) {
    final hour = DateTime.now().hour;
    String greeting;
    if (langProvider.currentLanguage == 'tr') {
      if (hour >= 5 && hour < 12) {
        greeting = 'Günaydın';
      } else if (hour >= 12 && hour < 18) {
        greeting = 'İyi Günler';
      } else if (hour >= 18 && hour < 22) {
        greeting = 'İyi Akşamlar';
      } else {
        greeting = 'İyi Geceler';
      }
    } else {
      if (hour >= 5 && hour < 12) {
        greeting = 'Good Morning';
      } else if (hour >= 12 && hour < 18) {
        greeting = 'Good Afternoon';
      } else if (hour >= 18 && hour < 22) {
        greeting = 'Good Evening';
      } else {
        greeting = 'Good Night';
      }
    }

    if (displayName != null && displayName.trim().isNotEmpty) {
      final firstName = displayName.trim().split(' ')[0];
      return '$greeting, $firstName';
    }
    return greeting;
  }

  int _visibleArtistCount = 2;
  int _latestArtistCount = 0;
  bool _isIncrementingLocal = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final currentController = PrimaryScrollController.maybeOf(context);
    if (_primaryScrollController != currentController) {
      _primaryScrollController?.removeListener(_onScroll);
      _primaryScrollController = currentController;
      _primaryScrollController?.addListener(_onScroll);
    }
  }

  void _onScroll() {}

  @override
  void dispose() {
    _collectionTimer?.cancel();
    _primaryScrollController?.removeListener(_onScroll);
    super.dispose();
  }

  // Süreyi "01:23" formatında göstermek için yardımcı metot
  String _formatDuration(int? seconds) {
    if (seconds == null || seconds == 0) return '';
    final duration = Duration(seconds: seconds);
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return "$minutes:$secs";
  }

  // Geçerli bir kapak resmi olup olmadığını kontrol eden filtre mekanizması
  bool _hasValidCover(Song song) {
    final url = song.coverUrl;
    return url.isNotEmpty && !url.contains('via.placeholder.com');
  }

  @override
  Widget build(BuildContext context) {
    final songProvider = context.read<SongProvider>();
    final coins = context.select<SongProvider, int>((p) => p.coins);
    final hasPremiumAccess =
        context.select<SongProvider, bool>((p) => p.hasPremiumAccess);
    final authProvider = context.watch<AuthProvider>();
    final langProvider = context.watch<LanguageProvider>();

    // Kullanıcı ilk giriş yaptıysa ona 10 Jetonluk hoşgeldin paketini göster
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !hasPremiumAccess &&
          authProvider.user != null &&
          !songProvider.receivedInitialCoins) {
        songProvider.markInitialCoinsReceived();
        showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) {
              return AlertDialog(
                backgroundColor: Colors.grey.shade900,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.card_giftcard_rounded,
                        color: Theme.of(context).primaryColor, size: 64),
                    const SizedBox(height: 16),
                    Text(langProvider.t('welcome_bonus_title'),
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(langProvider.t('welcome_bonus_desc'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: InkWell(
                            onTap: () => Navigator.pop(ctx),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.amber.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.amber.withOpacity(0.5),
                                  width: 1.5,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  langProvider.t('thanks'),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber,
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
              );
            });
      } else if (mounted && authProvider.user != null) {
        // İlk 10 jetonunu almış kullanıcılara günlük giriş +1 Jeton ödülünü kontrol et
        songProvider.checkAndGrantDailyReward();
      }
    });

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircleAvatar(
            backgroundColor: Colors.grey.shade800,
            backgroundImage: authProvider.user?.photoURL != null
                ? (authProvider.user!.photoURL!.startsWith('http')
                        ? CachedNetworkImageProvider(
                            authProvider.user!.photoURL!,
                            maxHeight: 150,
                          )
                        : FileImage(File(authProvider.user!.photoURL!)))
                    as ImageProvider
                : null,
            child: authProvider.user?.photoURL == null
                ? CustomIcons.svgIcon(
                    CustomIcons.person,
                    color: Colors.white,
                    size: 20,
                  )
                : null,
          ),
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            _getGreeting(langProvider, authProvider.user?.displayName),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
        ),
        titleSpacing: 12,
        actions: [
          if (hasPremiumAccess)
            const Padding(
              padding: EdgeInsets.only(right: 16.0),
              child: Center(child: PremiumBadge()),
            ),
          if (!hasPremiumAccess)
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
                                    begin: coins.toDouble(),
                                    end: coins.toDouble()),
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
      // İçerik Alanı (Yükleniyor, Hata veya Liste)
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final langProvider = context.watch<LanguageProvider>();
    final isLoading = context.select<SongProvider, bool>((p) => p.isLoading);
    final errorMessage =
        context.select<SongProvider, String?>((p) => p.errorMessage);
    final provider = context.read<SongProvider>();

    if (errorMessage != null) {
      return RefreshIndicator(
        color: Theme.of(context).primaryColor,
        backgroundColor: Colors.grey.shade900,
        onRefresh: () async {
          setState(() => _visibleArtistCount = 3);
          await provider.fetchSongsFromApi(forceRefresh: true);
        },
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: MediaQuery.of(context).size.width * 0.025,
                    vertical: 16.0,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${langProvider.t('error')}: $errorMessage',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.red.shade300),
                      ),
                      const SizedBox(height: 24),
                      _buildRefreshButton(context, provider),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Normal Trend Listesi
    // Sadece kapak resmi olan şarkıları filtreleyerek UI'a gönderiyoruz
    final allSongs =
        context.select<SongProvider, List<Song>>((p) => p.allSongs);
    final songs = allSongs.where(_hasValidCover).toList();

    if (isLoading && songs.isEmpty) {
      return Center(
        child: HeroLoadingIndicator(
          size: 100,
          message: langProvider.t('loading'),
        ),
      );
    }

    // Sadece aramada (isSearch) şarkı yoksa "bulunamadı" göster. Trend sayfasının normalinde
    // şarkılar boş olsa bile (henüz yükleniyorsa) sayfa iskeletini ve statik sanatçıları göstereceğiz.
    if (songs.isEmpty && !isLoading) {
      return RefreshIndicator(
        color: Theme.of(context).primaryColor,
        backgroundColor: Colors.grey.shade900,
        onRefresh: () async {
          setState(() => _visibleArtistCount = 3);
          await provider.fetchSongsFromApi(forceRefresh: true);
        },
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: _buildNoResultsFound(context),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: Theme.of(context).primaryColor,
      backgroundColor: Colors.grey.shade900,
      onRefresh: () async {
        setState(() => _visibleArtistCount = 3);
        await provider.fetchSongsFromApi(forceRefresh: true);
      },
      child: _buildArtistList(context, songs),
    );
  }

  Widget _buildNoResultsFound(BuildContext context) {
    final langProvider = context.watch<LanguageProvider>();

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: CustomIcons.svgIcon(
              CustomIcons.searchOff,
              size: 64,
              color: Theme.of(context).primaryColor,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            langProvider.t('no_results'),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              langProvider.t('try_different_search'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade400, fontSize: 15),
            ),
          ),
          const SizedBox(height: 32),
          _buildRefreshButton(context, context.read<SongProvider>()),
        ],
      ),
    );
  }

  Widget _buildRefreshButton(BuildContext context, SongProvider provider) {
    final langProvider = context.read<LanguageProvider>();
    return OutlinedButton.icon(
      onPressed: () {
        setState(() => _visibleArtistCount = 2);
        provider.fetchSongsFromApi(forceRefresh: true);
      },
      icon: const Icon(Icons.refresh_rounded, color: Colors.white),
      label: Text(
        langProvider.t('retry'),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: BorderSide(
          color: Theme.of(context).primaryColor.withOpacity(0.5),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
      ),
    );
  }

  Widget _buildArtistList(
    BuildContext context,
    List<Song> songs, {
    bool isSearch = false,
  }) {
    final songProvider = context.read<SongProvider>();
    final currentSong =
        context.select<SongProvider, Song?>((p) => p.currentSong);
    final dailySongs =
        context.select<SongProvider, List<Song>>((p) => p.dailySongs);
    final mostPlayed =
        context.select<SongProvider, List<Song>>((p) => p.mostPlayed);
    final langProvider = context.watch<LanguageProvider>();
    final isLoading = context.select<SongProvider, bool>((p) => p.isLoading);
    final double bottomPadding = currentSong != null ? 160 : 100;

    // Sanatçı blokları için artık şarkılardan rastgele çekmiyoruz.
    // Provider'da sabitlenmiş (takip edilenler veya Eva Records/Netd Müzik) listeyi kullanıyoruz.
    final Map<String, List<Song>> groupedByArtist =
        songProvider.initialTrendArtists;
    final displayedArtists = groupedByArtist.keys.toList();

    final suggestedAlbums =
        context.select<SongProvider, List<Song>>((p) => p.suggestedAlbums);

    // Sadece kapak resmi Youtube'dan BAŞARIYLA çekilmiş ve doğrulanmış Mix'leri ekrana veriyoruz.
    // Kapaksız veya hatalı olanları tamamen listeden çıkartıyoruz!
    // Henüz yüklenmekte olanlar (coverUrl boş olanlar) ekranda Placeholder olarak kalsın,
    // ancak YÜKLENEMEYENLER ve hata alıp 'ui-avatars' atananlar ekrandan silinsin!
    final List<Song> displayedCollections = suggestedAlbums;
    final primaryColor = Theme.of(context).primaryColor;

    // Günün şarkıları ve son dinlenenler için de sadece resmi olanları filtrele
    final validDailySongs = dailySongs
        .where(
          (s) =>
              s.coverUrl.isNotEmpty &&
              !s.coverUrl.contains('via.placeholder.com'),
        )
        .toList();

    return CustomScrollView(
      controller: _primaryScrollController,
      physics:
          const AlwaysScrollableScrollPhysics(), // Listenin her zaman kaydırılabilir olmasını (ve yenilenebilmesini) sağlar
      slivers: [
        // Günün Şarkıları Listesi
        if (!isSearch && validDailySongs.isNotEmpty)
          SliverToBoxAdapter(
            child: _buildDailySongsList(context, validDailySongs),
          ),

        // --- SENİN HAFTALIK MİX'İN (YOUR MIX) ---
        if (!isSearch && mostPlayed.length > 5)
          SliverToBoxAdapter(
            child: _buildYourMixList(context, mostPlayed),
          ),

        // --- SANATÇI BAZLI LİSTELEME ---
        SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final artistName = displayedArtists[index];
            final initialSongs = groupedByArtist[artistName]!;
            if (initialSongs.isEmpty) return const SizedBox.shrink();
            return ArtistSectionWidget(
              artistName: artistName,
              initialSongs: initialSongs,
            );
          }, childCount: displayedArtists.length),
        ),

        // --- YENİ 3D KATMANLI KOLEKSİYONLAR BÖLÜMÜ (EN ALTTA) ---
        if (!isSearch && displayedCollections.isNotEmpty)
          SliverToBoxAdapter(
            child: _buildStackedCollections(context, displayedCollections),
          ),

        // Şarkılar yükleniyorsa en alta küçük bir loading göster
        if (isLoading && songs.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: const Center(
                child: HeroLoadingIndicator(size: 60),
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
      ],
    );
  }

  Widget _buildStackedCollections(
      BuildContext context, List<Song> collections) {
    if (collections.isEmpty) return const SizedBox.shrink();

    final startIndex = _collectionOffset % collections.length;
    final rotatedCollections = [
      ...collections.skip(startIndex),
      ...collections.take(startIndex),
    ];
    final List<Song> top3 = rotatedCollections.take(3).toList();
    final langProvider = context.read<LanguageProvider>();

    final isWide = Responsive.isTabletOrLandscape(context);
    final double stackCardWidth =
        isWide ? 440.0 : MediaQuery.of(context).size.width * 0.8;
    final double stackCardHeight = stackCardWidth * (9 / 16);
    final double stackAreaHeight = isWide
        ? stackCardHeight + 50
        : MediaQuery.of(context).size.width * 0.65;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isWide ? 950 : double.infinity),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
          child: GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const CollectionsPage(), // Yeni oluşturduğumuz sayfa
                ),
              );
            },
            child: Column(
              children: [
                // 3D Katmanlı Kapaklar
                SizedBox(
                  height: stackAreaHeight, // Stack alanı
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.center,
                    children: List.generate(top3.length, (index) {
                      final reversedIndex = top3.length - 1 - index;
                      final song = top3[reversedIndex];

                      // En öndeki (reversedIndex == 0) -> scale: 1.0, topOffset: 40
                      // Ortadaki (reversedIndex == 1) -> scale: 0.9, topOffset: 20
                      // En arkadaki (reversedIndex == 2) -> scale: 0.8, topOffset: 0

                      final double scale = 1.0 - (reversedIndex * 0.1);
                      final double topOffset =
                          (top3.length - 1 - reversedIndex) * 20.0;

                      return AnimatedPositioned(
                        key: ValueKey(song.id),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeInOutCubic,
                        top: topOffset,
                        child: RepaintBoundary(
                          child: AnimatedScale(
                            scale: scale,
                            duration: const Duration(milliseconds: 700),
                            curve: Curves.easeInOutCubic,
                            alignment: Alignment.topCenter,
                            child: Container(
                              width: stackCardWidth,
                              height: stackCardHeight,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.5),
                                    blurRadius: 15,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SongGridCard(
                                  song: song,
                                  imageUrl: song.coverUrl,
                                  title: song.title,
                                  showFavorite: false,
                                  titleMaxLines: 1,
                                  showTitle: false,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                const SizedBox(height: 8),
                Row(
                  children: List.generate(top3.length, (index) {
                    final collection = top3[index];
                    final isFront = index == 0;
                    return Expanded(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeInOutCubic,
                        opacity: 1,
                        child: Text(
                          collection.title,
                          key: ValueKey(collection.id),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isFront ? Colors.white : Colors.white54,
                            fontSize: isFront ? 11 : 10,
                            fontWeight:
                                isFront ? FontWeight.w800 : FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    );
                  }),
                ),

                const SizedBox(height: 12),

                // "Koleksiyonlar" Yazısı
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      langProvider.t('featured_collections'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white70,
                      size: 16,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollectionCard(
    BuildContext context,
    Song collectionSong, {
    required bool isGrid,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SongGridCard(
          song: collectionSong,
          imageUrl: collectionSong.coverUrl,
          title: collectionSong.title,
          showFavorite: false, // Albüm kartında favori butonu göstermiyoruz
          placeholderIcon: CustomIcons.album,
          titleMaxLines: 2,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ArtistDetailPage(
                  artistName: collectionSong.title,
                  songs: [collectionSong],
                  isCollection: true,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSongListTile(
    BuildContext context,
    Song song,
    List<Song> artistSongs,
  ) {
    return SongCard(
      song: song,
      showOptions: true,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                ArtistDetailPage(artistName: song.artist, songs: artistSongs),
          ),
        );
      },
    );
  }

  Widget _buildSongGridCard(
    BuildContext context,
    Song song,
    List<Song> artistSongs,
  ) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SongGridCard(
          song: song,
          imageUrl: song.coverUrl,
          title: song.title,
          subtitle: song.artist,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ArtistDetailPage(
                    artistName: song.artist, songs: artistSongs),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDailySongsList(BuildContext context, List<Song> songs) {
    if (songs.isEmpty) return const SizedBox.shrink();
    final isWide = Responsive.isTabletOrLandscape(context);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isWide ? 950 : double.infinity),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DailySongCard(song: songs.first, playlist: songs),
            const QuickAccessGrid(),
          ],
        ),
      ),
    );
  }

  Widget _buildYourMixList(BuildContext context, List<Song> mostPlayed) {
    final langProvider = context.read<LanguageProvider>();
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = Responsive.isTabletOrLandscape(context);
    final artistSongWidth = isWide ? 180.0 : (screenWidth - 60) / 2.8;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isWide ? 950 : double.infinity),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                MediaQuery.of(context).size.width * 0.025,
                12,
                MediaQuery.of(context).size.width * 0.025,
                12,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome,
                    color: Theme.of(context).primaryColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    langProvider.t('your_weekly_mix'),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: (artistSongWidth * 9 / 16) + 48,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                  horizontal: MediaQuery.of(context).size.width * 0.025,
                ),
                itemCount: mostPlayed.length > 20 ? 20 : mostPlayed.length,
                itemBuilder: (context, index) {
                  final song = mostPlayed[index];

                  Widget imageWidget;
                  if (song.localImagePath != null &&
                      File(song.localImagePath!).existsSync()) {
                    imageWidget = Image.file(
                      File(song.localImagePath!),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      cacheWidth: 300, // EKLENDİ (Performans için)
                    );
                  } else if (song.coverUrl.isEmpty) {
                    imageWidget = DeviceCoverPlaceholder(
                      logoColor: Theme.of(context).primaryColor,
                      borderRadius: 4,
                    );
                  } else {
                    imageWidget = CachedNetworkImage(
                      imageUrl: song.coverUrl,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      memCacheWidth: 300, // EKLENDİ (Performans için)
                      fadeInDuration:
                          const Duration(milliseconds: 150), // EKLENDİ
                      errorWidget: (context, url, error) =>
                          DeviceCoverPlaceholder(
                        logoColor: Theme.of(context).primaryColor,
                        borderRadius: 4,
                      ),
                    );
                  }

                  return Container(
                      width: artistSongWidth,
                      margin: const EdgeInsets.only(right: 16),
                      child: GestureDetector(
                        onTap: () {
                          SongCard.showModernMenu(
                            context,
                            song,
                            onTap: () {
                              final provider = context.read<SongProvider>();
                              if (provider.currentSong?.id == song.id) {
                                if (provider.audioPlayer.playing) {
                                  provider.audioPlayer.pause();
                                } else {
                                  provider.audioPlayer.play();
                                }
                              } else {
                                provider.playSong(song, mostPlayed);
                              }
                            },
                          );
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AspectRatio(
                              aspectRatio: 16 / 9,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: imageWidget,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13)),
                            const SizedBox(height: 2),
                            Text(song.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: Colors.grey.shade400, fontSize: 11)),
                          ],
                        ),
                      ));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ArtistSectionWidget extends StatefulWidget {
  final String artistName;
  final List<Song> initialSongs;

  const ArtistSectionWidget({
    super.key,
    required this.artistName,
    required this.initialSongs,
  });

  @override
  State<ArtistSectionWidget> createState() => _ArtistSectionWidgetState();
}

class _ArtistSectionWidgetState extends State<ArtistSectionWidget> {
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = Responsive.isTabletOrLandscape(context);
    final isFollowed = context.select<SongProvider, bool>(
        (p) => p.isArtistFollowed(widget.artistName));
    final isFirebaseLoggedIn =
        context.select<SongProvider, bool>((p) => p.isFirebaseLoggedIn);
    final langProvider = context.watch<LanguageProvider>();
    final primaryColor = Theme.of(context).primaryColor;

    return Center(
        child: ConstrainedBox(
            constraints:
                BoxConstraints(maxWidth: isWide ? 950 : double.infinity),
            child: Padding(
                padding: EdgeInsets.fromLTRB(
                  screenWidth * 0.025,
                  16,
                  screenWidth * 0.025,
                  12, // Sanatçı blokları arası mesafe daraltıldı
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Sanatçı Adı ve Takip Butonu
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => ArtistDetailPage(
                                      artistName: widget.artistName,
                                      songs: widget.initialSongs,
                                    ),
                                  ),
                                );
                              },
                              child: Row(
                                children: [
                                  _SmallArtistAvatar(
                                    artistName: widget.artistName,
                                    songProvider: context.read<SongProvider>(),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      widget.artistName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.3,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              if (!isFirebaseLoggedIn) {
                                _showLoginBottomSheet(context);
                                return;
                              }
                              context
                                  .read<SongProvider>()
                                  .toggleFollowArtist(widget.artistName);
                              CustomSnackBar.showInfo(
                                  context: context,
                                  message: isFollowed
                                      ? langProvider
                                          .t('artist_unfollowed')
                                          .replaceAll('%s', widget.artistName)
                                      : langProvider
                                          .t('artist_followed_snack')
                                          .replaceAll('%s', widget.artistName));
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isFollowed
                                    ? primaryColor.withOpacity(0.15)
                                    : Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isFollowed
                                      ? primaryColor.withOpacity(0.5)
                                      : Colors.white.withOpacity(0.1),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isFollowed
                                        ? Icons.check_rounded
                                        : Icons.person_add_alt_1_rounded,
                                    color: isFollowed
                                        ? primaryColor
                                        : Colors.white70,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isFollowed
                                        ? langProvider.t('followed')
                                        : langProvider.t('follow'),
                                    style: TextStyle(
                                      color: isFollowed
                                          ? primaryColor
                                          : Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // 2. Şarkılar Alanı (Kapak ve Liste)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Sol: İlk Şarkı (16:9 Kapak ve Başlık)
                          if (widget.initialSongs.isNotEmpty)
                            SizedBox(
                              width: isWide ? 260.0 : screenWidth * 0.38,
                              child: _buildSongCard(widget.initialSongs.first),
                            ),
                          const SizedBox(width: 12),
                          // Sağ: Şarkı Listesi ve +Sayı
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (widget.initialSongs.length > 1)
                                  _buildCompactListSong(widget.initialSongs[1]),
                                if (widget.initialSongs.length > 2)
                                  _buildCompactListSong(widget.initialSongs[2]),
                                if (widget.initialSongs.length > 3)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              ArtistDetailPage(
                                            artistName: widget.artistName,
                                            songs: widget.initialSongs,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4.0),
                                      child: Text(
                                        langProvider.t('see_more'),
                                        style: TextStyle(
                                          color: primaryColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ))));
  }

  Widget _buildSongCard(Song song) {
    final isFav = context.select<SongProvider, bool>(
      (p) => p.favoriteSongs.any((s) => s.id == song.id),
    );

    return GestureDetector(
      onTap: () {
        SongCard.showModernMenu(
          context,
          song,
          onTap: () {
            final provider = context.read<SongProvider>();
            if (provider.currentSong?.id == song.id) {
              if (provider.audioPlayer.playing) {
                provider.audioPlayer.pause();
              } else {
                provider.audioPlayer.play();
              }
            } else {
              provider.playSong(song, widget.initialSongs);
            }
          },
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: (song.localImagePath != null &&
                          File(song.localImagePath!).existsSync())
                      ? Image.file(
                          File(song.localImagePath!),
                          fit: BoxFit.cover,
                          cacheWidth: 400, // EKLENDİ (Performans için)
                        )
                      : CachedNetworkImage(
                          imageUrl: song.coverUrl,
                          fit: BoxFit.cover,
                          memCacheWidth: 400, // EKLENDİ (Performans için)
                          fadeInDuration:
                              const Duration(milliseconds: 150), // EKLENDİ
                          errorWidget: (context, url, error) =>
                              DeviceCoverPlaceholder(
                            width: double.infinity,
                            height: double.infinity,
                            borderRadius: 6,
                            logoColor: Theme.of(context).primaryColor,
                          ),
                        ),
                ),
                if (isFav)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_circle_rounded,
                        color: Colors.greenAccent,
                        size: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactListSong(Song song) {
    final provider = context.read<SongProvider>();
    final isCurrentSong = provider.currentSong?.id == song.id;
    final primaryColor = Theme.of(context).primaryColor;

    return GestureDetector(
      onTap: () {
        SongCard.showModernMenu(
          context,
          song,
          onTap: () {
            if (provider.currentSong?.id == song.id) {
              if (provider.audioPlayer.playing) {
                provider.audioPlayer.pause();
              } else {
                provider.audioPlayer.play();
              }
            } else {
              provider.playSong(song, widget.initialSongs);
            }
          },
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        color: Colors.transparent,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: song.isDeviceSong ? 56 : 71,
                height: song.isDeviceSong ? 56 : 40,
                child: (song.localImagePath != null &&
                        File(song.localImagePath!).existsSync())
                    ? Image.file(
                        File(song.localImagePath!),
                        fit: BoxFit.cover,
                        cacheWidth: 150, // EKLENDİ (Performans için)
                      )
                    : CachedNetworkImage(
                        imageUrl: song.coverUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 150, // EKLENDİ (Performans için)
                        fadeInDuration:
                            const Duration(milliseconds: 150), // EKLENDİ
                        errorWidget: (context, url, error) =>
                            DeviceCoverPlaceholder(
                          width: song.isDeviceSong ? 56 : 71,
                          height: song.isDeviceSong ? 56 : 40,
                          borderRadius: 4,
                          logoColor: Theme.of(context).primaryColor,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrentSong ? primaryColor : Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrentSong
                          ? primaryColor.withOpacity(0.7)
                          : Colors.grey.shade400,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLoginBottomSheet(BuildContext context) {
    final langProvider = context.read<LanguageProvider>();

    CustomBottomSheet.show(
      context: context,
      title: langProvider.t('login_to_follow'),
      message: langProvider.t('login_to_follow_desc'),
      icon: const Icon(
        Icons.person_add_disabled_rounded,
        size: 60,
        color: Colors.white70,
      ),
      primaryButtonText: langProvider.t('login_to_continue'),
      primaryButtonColor: Colors.white,
      primaryButtonTextColor: Colors.black,
      secondaryButtonText: langProvider.t('cancel'),
      onPrimaryButtonTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
        );
      },
    );
  }
}

/// Sanatçıların isminin yanında duran, etrafı ışıltılı küçük profil avatarı
class _SmallArtistAvatar extends StatefulWidget {
  final String artistName;
  final SongProvider songProvider;

  const _SmallArtistAvatar({
    required this.artistName,
    required this.songProvider,
  });

  @override
  State<_SmallArtistAvatar> createState() => _SmallArtistAvatarState();
}

class _SmallArtistAvatarState extends State<_SmallArtistAvatar> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    final currentAvatar =
        widget.songProvider.getArtistAvatar(widget.artistName);
    if (currentAvatar != null && !currentAvatar.contains('ui-avatars.com')) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    await widget.songProvider.fetchArtistAvatar(widget.artistName);
    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = context.select<SongProvider, String?>(
            (p) => p.getArtistAvatar(widget.artistName)) ??
        '';

    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: _isLoading && avatarUrl.isEmpty
            ? DeviceCoverPlaceholder(
                width: 36,
                height: 36,
                borderRadius: 18,
                logoColor: Theme.of(context).primaryColor,
              )
            : CachedNetworkImage(
                imageUrl: avatarUrl.isNotEmpty
                    ? avatarUrl
                    : 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(widget.artistName)}&background=random&color=fff&size=100',
                fit: BoxFit.cover,
                memCacheWidth:
                    150, // EKLENDİ (Performans için resim RAM'de küçük işlensin)
                memCacheHeight: 150, // EKLENDİ
                fadeInDuration: const Duration(
                    milliseconds:
                        150), // EKLENDİ (Animasyon beklemesini engeller)
                placeholder: (context, url) => DeviceCoverPlaceholder(
                  width: 36,
                  height: 36,
                  borderRadius: 18,
                  logoColor: Theme.of(context).primaryColor,
                ),
                errorWidget: (context, url, error) => DeviceCoverPlaceholder(
                  width: 36,
                  height: 36,
                  borderRadius: 18,
                  logoColor: Theme.of(context).primaryColor,
                ),
              ),
      ),
    );
  }
}

/// Günün Şarkısı için modern, buzlu arka planlı ve animasyonlu özel kart
class DailySongCard extends StatefulWidget {
  final Song song;
  final List<Song> playlist;

  const DailySongCard({super.key, required this.song, required this.playlist});

  @override
  State<DailySongCard> createState() => _DailySongCardState();
}

class _DailySongCardState extends State<DailySongCard> {
  String _getPersonalizedGreeting(BuildContext context, String? displayName) {
    final hour = DateTime.now().hour;
    final langProvider = context.read<LanguageProvider>();
    String greetingKey;

    if (hour >= 6 && hour < 12) {
      greetingKey = 'good_morning';
    } else if (hour >= 12 && hour < 18) {
      greetingKey = 'good_afternoon';
    } else if (hour >= 18 && hour < 22) {
      greetingKey = 'good_evening';
    } else {
      greetingKey = 'good_night';
    }
    final greeting = langProvider.t(greetingKey);

    final songOfTheDay = langProvider.t('song_of_the_day');

    if (displayName != null && displayName.trim().isNotEmpty) {
      final firstName = displayName.trim().split(' ').first;
      return '$greeting $firstName, $songOfTheDay';
    }
    return '$greeting, $songOfTheDay';
  }

  @override
  Widget build(BuildContext context) {
    final isCurrentSong = context
        .select<SongProvider, bool>((p) => p.currentSong?.id == widget.song.id);
    final provider = context.read<SongProvider>();
    final primaryColor = Theme.of(context).primaryColor;
    final langProvider = context.watch<LanguageProvider>();
    final authProvider = context.watch<AuthProvider>();
    final personalizedTitle = _getPersonalizedGreeting(
      context,
      authProvider.user?.displayName,
    );
    final horizontalPadding = MediaQuery.of(context).size.width * 0.025;
    final isWide = Responsive.isTabletOrLandscape(context);

    return Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          16,
          horizontalPadding,
          16,
        ),
        child: RepaintBoundary(
          child: GestureDetector(
            onTap: () {
              // Kartın geneline tıklandığında seçenekler menüsünü aç
              SongCard.showModernMenu(
                context,
                widget.song,
                onTap: () {
                  // Menüden "Oynat" seçilirse çalma işlemini yap
                  if (provider.currentSong?.id == widget.song.id) {
                    if (provider.audioPlayer.playing) {
                      provider.audioPlayer.pause();
                    } else {
                      provider.audioPlayer.play();
                    }
                  } else {
                    provider.playSong(widget.song, widget.playlist);
                  }
                },
              );
            },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(isWide ? 16 : 12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isWide ? 16 : 12),
                child: Container(
                  padding: EdgeInsets.all(isWide ? 16 : 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade900.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(isWide ? 16 : 12),
                    border: Border.all(
                      color: isWide
                          ? primaryColor.withOpacity(0.35)
                          : Colors.white.withOpacity(0.1),
                      width: 1.5,
                    ),
                  ),
                  child: Row(children: [
                    // Kapak Resmi
                    ClipRRect(
                      borderRadius: BorderRadius.circular(isWide ? 8 : 5),
                      child: CachedNetworkImage(
                        imageUrl: widget.song.coverUrl,
                        width: isWide ? 144 : 112,
                        height: isWide ? 81 : 63,
                        fit: BoxFit.cover,
                        memCacheWidth: 300, // EKLENDİ (Performans için)
                        fadeInDuration:
                            const Duration(milliseconds: 150), // EKLENDİ
                        errorWidget: (context, url, error) =>
                            DeviceCoverPlaceholder(
                          width: isWide ? 144 : 112,
                          height: isWide ? 81 : 63,
                          borderRadius: isWide ? 8 : 10,
                          logoColor: Theme.of(context).primaryColor,
                        ),
                      ),
                    ),

                    SizedBox(width: isWide ? 20 : 16),
                    // Şarkı Bilgileri
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.local_fire_department_rounded,
                                color: primaryColor,
                                size: isWide ? 18 : 16,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  personalizedTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontSize: isWide ? 12 : 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: isWide ? 8 : 6),
                          Text(
                            widget.song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isWide ? 16 : 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: isWide ? 13 : 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Oynat/Duraklat Butonu
                    GestureDetector(
                      onTap: () {
                        // Sadece butona tıklandığında direkt çal/durdur
                        if (provider.currentSong?.id == widget.song.id) {
                          if (provider.audioPlayer.playing) {
                            provider.audioPlayer.pause();
                          } else {
                            provider.audioPlayer.play();
                          }
                        } else {
                          provider.playSong(widget.song, widget.playlist);
                        }
                      },
                      child: Container(
                        width: isWide ? 48 : 44,
                        height: isWide ? 48 : 44,
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.2),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: primaryColor.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Center(
                          child: StreamBuilder<bool>(
                            stream: provider.audioPlayer.playingStream,
                            builder: (context, snapshot) {
                              final playing = snapshot.data ?? false;
                              final isPlayingNow = isCurrentSong && playing;
                              return CustomIcons.svgIcon(
                                isPlayingNow
                                    ? CustomIcons.pauseRounded
                                    : CustomIcons.playArrowRounded,
                                color: Colors.white,
                                size: isWide ? 24 : 20,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ]),
                ),
              ),
            ),
          ),
        ));
  }
}

class QuickAccessGrid extends StatelessWidget {
  const QuickAccessGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<SongProvider>();
    final langProvider = context.watch<LanguageProvider>();

    final horizontalPadding = MediaQuery.of(context).size.width * 0.025;

    final recentlyPlayed =
        context.select<SongProvider, List<Song>>((p) => p.recentlyPlayed);
    final followedArtists =
        context.select<SongProvider, List<String>>((p) => p.followedArtists);
    final mostPlayed =
        context.select<SongProvider, List<Song>>((p) => p.mostPlayed);
    final allSongs =
        context.select<SongProvider, List<Song>>((p) => p.allSongs);

    final randomSongs =
        allSongs.isNotEmpty ? (allSongs.toList()..shuffle()) : [];

    Song? recentSong = recentlyPlayed.isNotEmpty
        ? recentlyPlayed.first
        : (randomSongs.isNotEmpty ? randomSongs.first : null);

    Song? mostPlayedSong = mostPlayed.isNotEmpty
        ? mostPlayed.first
        : (randomSongs.length > 1
            ? randomSongs[1]
            : (randomSongs.isNotEmpty ? randomSongs.first : null));

    // Takip edilen sanatçılar yoksa statik bir öneri koyalım

    String artist1 = followedArtists.isNotEmpty
        ? followedArtists[0]
        : (provider.popularArtists.isNotEmpty
            ? provider.popularArtists[0]
            : 'Sezen Aksu');

    String artist2 = followedArtists.length > 1
        ? followedArtists[1]
        : (provider.popularArtists.length > 1
            ? provider.popularArtists[1]
            : 'Müslüm Gürses');

    final isWide = Responsive.isTabletOrLandscape(context);

    Widget buildQuickTile({
      required Widget iconWidget,
      required Color iconColor,
      required String title,
      required VoidCallback onTap,
      Widget? trailing,
    }) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: isWide
                  ? Colors.white.withOpacity(0.12)
                  : Colors.white.withOpacity(0.1),
              width: 1.0,
            ),
            color: isWide
                ? Colors.white.withOpacity(0.06)
                : Colors.grey.shade900.withOpacity(0.8),
            borderRadius: BorderRadius.circular(isWide ? 14 : 24),
          ),
          child: Row(
            children: [
              SizedBox(width: isWide ? 10 : 10),
              if (isWide)
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(child: iconWidget),
                )
              else
                iconWidget,
              SizedBox(width: isWide ? 10 : 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isWide ? 14 : 13,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trailing != null) trailing,
              if (trailing == null && isWide) const SizedBox(width: 8),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 16),
      child: GridView.count(
        crossAxisCount: isWide ? 3 : 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: isWide ? 10 : 8,
        crossAxisSpacing: isWide ? 10 : 8,
        childAspectRatio: isWide ? 3.4 : 3.8,
        padding: EdgeInsets.zero,
        children: [
          // 1. Favoriler
          buildQuickTile(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const FavoritesPage(),
                ),
              );
            },
            iconColor: Colors.redAccent,
            iconWidget: Icon(
              Icons.favorite_rounded,
              color: Colors.redAccent,
              size: isWide ? 22 : 26,
            ),
            title: langProvider.t('favorites'),
            trailing: (provider.currentSong != null &&
                    provider.favoriteSongs
                        .any((s) => s.id == provider.currentSong!.id))
                ? StreamBuilder<bool>(
                    stream: provider.audioPlayer.playingStream,
                    builder: (context, snapshot) {
                      final isPlaying = snapshot.data ?? false;
                      if (!isPlaying) return const SizedBox.shrink();
                      return Padding(
                        padding: EdgeInsets.only(right: isWide ? 12.0 : 30.0),
                        child: PlayingEqualizerIndicator(
                          color: Theme.of(context).primaryColor,
                          width: 14,
                          height: 14,
                          isPlaying: true,
                        ),
                      );
                    },
                  )
                : null,
          ),

          // 2. En Son
          buildQuickTile(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RecentlyPlayedPage(),
                ),
              );
            },
            iconColor: Colors.amber,
            iconWidget: Icon(
              Icons.history_rounded,
              color: Colors.amber,
              size: isWide ? 22 : 26,
            ),
            title: recentlyPlayed.isNotEmpty
                ? langProvider.t('quick_latest')
                : langProvider.t('quick_listen'),
          ),

          // 3. Çalma Listelerim
          buildQuickTile(
            onTap: () {
              mainScreenKey.currentState
                  ?.switchToTab(3); // Kitaplık/Çalma Listelerim (Index 3)
            },
            iconColor: Colors.blueAccent,
            iconWidget: Icon(
              Icons.queue_music_rounded,
              color: Colors.blueAccent,
              size: isWide ? 22 : 26,
            ),
            title: langProvider.t('my_playlists'),
          ),

          // 4. Takip
          buildQuickTile(
            onTap: () {
              ProfilePage.showFollowedArtists(context, provider);
            },
            iconColor: Colors.purpleAccent,
            iconWidget: Icon(
              Icons.people_rounded,
              color: Colors.purpleAccent,
              size: isWide ? 22 : 26,
            ),
            title: langProvider.t('following'),
          ),

          // 5. İndirmeler
          buildQuickTile(
            onTap: () {
              mainScreenKey.currentState
                  ?.switchToTab(2); // İndirmeler (Index 2)
              downloadsPageKey.currentState?.switchToAudio();
            },
            iconColor: Colors.greenAccent,
            iconWidget: CustomIcons.svgIcon(
              CustomIcons.downloadingRounded,
              color: Colors.greenAccent,
              size: isWide ? 22 : 26,
            ),
            title: langProvider.t('downloads'),
          ),

          // 6. Videolarım
          buildQuickTile(
            onTap: () {
              mainScreenKey.currentState
                  ?.switchToTab(2); // İndirmeler (Index 2)
              downloadsPageKey.currentState?.switchToVideos();
            },
            iconColor: Colors.deepOrangeAccent,
            iconWidget: Icon(
              Icons.video_library_rounded,
              color: Colors.deepOrangeAccent,
              size: isWide ? 22 : 26,
            ),
            title: langProvider.t('quick_my_videos'),
          ),
        ],
      ),
    );
  }
}
