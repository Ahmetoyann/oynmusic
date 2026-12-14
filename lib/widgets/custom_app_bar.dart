import 'package:flutter/material.dart';

class CustomAppBar extends StatefulWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? titleWidget;
  final bool centerTitle;
  final Widget? leading;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final double elevation;
  final TextStyle? titleStyle;
  final bool showLeading;
  final PreferredSizeWidget? bottom;
  final bool wrapActionsInBox;
  final double? titleSpacing;
  final bool wrapLeadingInBox;
  final ScrollController? scrollController;

  const CustomAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.centerTitle = true,
    this.leading,
    this.actions,
    this.backgroundColor,
    this.elevation = 0,
    this.titleStyle,
    this.showLeading = true,
    this.bottom,
    this.wrapActionsInBox = false,
    this.titleSpacing,
    this.wrapLeadingInBox = false,
    this.scrollController,
  })  : assert(
          title == null || titleWidget == null,
          'Cannot provide both a title and a titleWidget',
        ),
        assert(
          title != null || titleWidget != null,
          'Must provide either a title or a titleWidget',
        );

  @override
  State<CustomAppBar> createState() => _CustomAppBarState();

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0.0));

  static Border scrollAwareBorder(bool isScrolled) => Border(
        bottom: BorderSide(
          color: isScrolled
              ? const Color.fromARGB(255, 36, 36, 36)
              : Colors.transparent,
        ),
      );
}

class _CustomAppBarState extends State<CustomAppBar> {
  ScrollController? _scrollController;
  bool _isScrolled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindScrollController(
      widget.scrollController ?? PrimaryScrollController.maybeOf(context),
    );
  }

  @override
  void didUpdateWidget(covariant CustomAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      _bindScrollController(
        widget.scrollController ?? PrimaryScrollController.maybeOf(context),
      );
    }
  }

  void _bindScrollController(ScrollController? controller) {
    if (_scrollController == controller) return;

    _scrollController?.removeListener(_handleScroll);
    _scrollController = controller;
    _scrollController?.addListener(_handleScroll);
    _isScrolled = _hasScrolledContent;
  }

  @override
  void dispose() {
    _scrollController?.removeListener(_handleScroll);
    super.dispose();
  }

  bool get _hasScrolledContent =>
      _scrollController?.positions.any((position) => position.pixels > 0) ??
      false;

  void _handleScroll() {
    final isScrolled = _hasScrolledContent;
    if (_isScrolled != isScrolled) {
      setState(() {
        _isScrolled = isScrolled;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appBar = widget;
    Widget? effectiveLeading = appBar.leading;
    if (effectiveLeading == null &&
        appBar.showLeading &&
        Navigator.of(context).canPop()) {
      effectiveLeading = const BackButton();
    }

    return AppBar(
      iconTheme: IconThemeData(color: Colors.white),
      actionsIconTheme: IconThemeData(color: Colors.white),
      title: appBar.titleWidget ??
          Text(
            appBar.title!,
            style: appBar.titleStyle ??
                TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  color: Colors.white,
                ),
          ),
      centerTitle: appBar.centerTitle,
      titleSpacing: appBar.titleSpacing,
      leading: effectiveLeading != null
          ? (appBar.wrapLeadingInBox
              ? _AppBarIconBox(child: effectiveLeading)
              : effectiveLeading)
          : null,
      automaticallyImplyLeading: false,
      actions: appBar.wrapActionsInBox
          ? appBar.actions
              ?.map(
                (action) => Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: _AppBarIconBox(child: action),
                ),
              )
              .toList()
          : appBar.actions,
      backgroundColor:
          appBar.backgroundColor ?? Colors.white.withOpacity(0.0001),
      elevation: appBar.elevation,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: CustomAppBar.scrollAwareBorder(_isScrolled),
      bottom: appBar.bottom,
    );
  }
}

class CustomSliverAppBar extends StatefulWidget {
  final ScrollController scrollController;
  final double expandedHeight;
  final bool pinned;
  final bool stretch;
  final Color? backgroundColor;
  final Widget? leading;
  final Widget? title;
  final bool centerTitle;
  final List<Widget>? actions;
  final Widget? flexibleSpace;

  const CustomSliverAppBar({
    super.key,
    required this.scrollController,
    required this.expandedHeight,
    this.pinned = false,
    this.stretch = false,
    this.backgroundColor,
    this.leading,
    this.title,
    this.centerTitle = false,
    this.actions,
    this.flexibleSpace,
  });

  @override
  State<CustomSliverAppBar> createState() => _CustomSliverAppBarState();
}

class _CustomSliverAppBarState extends State<CustomSliverAppBar> {
  bool _isScrolled = false;

  bool get _hasScrolledContent =>
      widget.scrollController.positions.any((position) => position.pixels > 0);

  @override
  void initState() {
    super.initState();
    _isScrolled = _hasScrolledContent;
    widget.scrollController.addListener(_handleScroll);
  }

  @override
  void didUpdateWidget(covariant CustomSliverAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_handleScroll);
      widget.scrollController.addListener(_handleScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_handleScroll);
    super.dispose();
  }

  void _handleScroll() {
    final isScrolled = _hasScrolledContent;
    if (_isScrolled != isScrolled) {
      setState(() {
        _isScrolled = isScrolled;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: widget.expandedHeight,
      pinned: widget.pinned,
      stretch: widget.stretch,
      backgroundColor:
          widget.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      shape: CustomAppBar.scrollAwareBorder(_isScrolled),
      leading: widget.leading,
      title: widget.title,
      centerTitle: widget.centerTitle,
      actions: widget.actions,
      flexibleSpace: widget.flexibleSpace,
    );
  }
}

class _AppBarIconBox extends StatelessWidget {
  final Widget child;
  const _AppBarIconBox({required this.child});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.withOpacity(0.15),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.grey.withOpacity(0.2)),
        ),
        child: IconTheme(
          data: IconThemeData(color: Colors.white, size: 27),
          child: child,
        ),
      ),
    );
  }
}
