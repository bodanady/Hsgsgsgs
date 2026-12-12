import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'store.dart';

const _desktopUA =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

/// قواعد حجب إعلانات أساسية (نطاقات إعلانات وتتبع مشهورة).
List<ContentBlocker> _adBlockers() {
  const domains = [
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'adservice.google.com',
    'pagead2.googlesyndication.com',
    'connect.facebook.net',
    'analytics.twitter.com',
    'ads.yahoo.com',
    'amazon-adsystem.com',
    'adnxs.com',
    'criteo.com',
    'taboola.com',
    'outbrain.com',
    'popads.net',
    'propellerads.com',
    'adsterra.com',
  ];
  return [
    for (final d in domains)
      ContentBlocker(
        trigger: ContentBlockerTrigger(
          urlFilter: '.*${d.replaceAll('.', r'\.')}.*',
        ),
        action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
      ),
  ];
}

class BrowserTab {
  final int id;
  String url;
  String title;
  double progress;
  bool isHome;
  bool incognito;
  bool desktopMode;
  InAppWebViewController? controller;
  PullToRefreshController? pullToRefresh;
  FindInteractionController? findController;

  BrowserTab({
    required this.id,
    this.url = '',
    this.title = 'تبويب جديد',
    this.progress = 0,
    this.isHome = true,
    this.incognito = false,
    this.desktopMode = false,
  });
}

class BrowserPage extends StatefulWidget {
  final BrowserStore store;
  const BrowserPage({super.key, required this.store});

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  final List<BrowserTab> _tabs = [];
  int _current = 0;
  int _nextId = 1;
  final _addressCtrl = TextEditingController();
  final _addressFocus = FocusNode();
  final _findCtrl = TextEditingController();
  bool _findMode = false;
  List<({String title, String url})> _suggestions = [];

  BrowserTab get _tab => _tabs[_current];
  BrowserStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _tabs.add(BrowserTab(id: _nextId++));
    _addressFocus.addListener(() {
      if (_addressFocus.hasFocus) {
        _addressCtrl.selection = TextSelection(
            baseOffset: 0, extentOffset: _addressCtrl.text.length);
      } else {
        setState(() => _suggestions = []);
      }
    });
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _addressFocus.dispose();
    _findCtrl.dispose();
    super.dispose();
  }

  void _syncAddress() {
    if (!_addressFocus.hasFocus) {
      _addressCtrl.text = _tab.isHome ? '' : _tab.url;
    }
  }

  void _newTab({bool incognito = false, String? url}) {
    setState(() {
      final t = BrowserTab(
        id: _nextId++,
        incognito: incognito,
        isHome: url == null,
        url: url ?? '',
        title: incognito ? 'تصفح خفي' : 'تبويب جديد',
      );
      _tabs.add(t);
      _current = _tabs.length - 1;
      _syncAddress();
    });
  }

  void _closeTab(int index) {
    setState(() {
      _tabs.removeAt(index);
      if (_tabs.isEmpty) {
        _tabs.add(BrowserTab(id: _nextId++));
        _current = 0;
      } else if (_current >= _tabs.length) {
        _current = _tabs.length - 1;
      }
      _syncAddress();
    });
  }

  void _openUrl(String url) {
    if (url.isEmpty) return;
    setState(() {
      _tab.isHome = false;
      _tab.url = url;
    });
    _tab.controller?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    _addressFocus.unfocus();
  }

  void _submitAddress(String text) {
    final url = resolveInput(text, _store);
    if (url.isNotEmpty) _openUrl(url);
  }

  InAppWebViewSettings _settings(BrowserTab tab) {
    return InAppWebViewSettings(
      javaScriptEnabled: true,
      useShouldOverrideUrlLoading: true,
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      incognito: tab.incognito,
      cacheEnabled: !tab.incognito,
      supportZoom: true,
      builtInZoomControls: true,
      displayZoomControls: false,
      userAgent: tab.desktopMode ? _desktopUA : null,
      forceDark: _store.darkPages ? ForceDark.ON : ForceDark.OFF,
      contentBlockers: _store.adBlock ? _adBlockers() : null,
      transparentBackground: true,
    );
  }

  Future<void> _applySettingsToAll() async {
    for (final t in _tabs) {
      await t.controller?.setSettings(settings: _settings(t));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _addressBar(),
              if (_tab.progress > 0 && _tab.progress < 1)
                LinearProgressIndicator(
                  value: _tab.progress,
                  minHeight: 2.5,
                  backgroundColor: Colors.transparent,
                  color: const Color(0xFF4F8CFF),
                ),
              if (_suggestions.isNotEmpty) _suggestionList(),
              Expanded(
                child: IndexedStack(
                  index: _current,
                  children: [
                    for (final t in _tabs)
                      KeyedSubtree(
                        key: ValueKey(t.id),
                        child: t.isHome ? _homePage(t) : _webView(t),
                      ),
                  ],
                ),
              ),
              if (_findMode) _findBar(),
              _toolbar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addressBar() {
    final bookmarked = !_tab.isHome && _store.isBookmarked(_tab.url);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: _tab.incognito
                    ? const Color(0xFF2A2438)
                    : const Color(0xFF1E2632),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Icon(
                    _tab.incognito
                        ? Icons.visibility_off
                        : (_tab.url.startsWith('https')
                            ? Icons.lock
                            : Icons.search),
                    size: 18,
                    color: const Color(0xFF8FA3BF),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _addressCtrl,
                      focusNode: _addressFocus,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      style: const TextStyle(fontSize: 15),
                      decoration: const InputDecoration(
                        hintText: 'ابحث أو اكتب رابط',
                        hintStyle: TextStyle(color: Color(0xFF64748F)),
                        border: InputBorder.none,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      ),
                      onChanged: (v) => setState(
                          () => _suggestions = _store.suggestions(v)),
                      onSubmitted: _submitAddress,
                    ),
                  ),
                  if (!_tab.isHome)
                    IconButton(
                      icon: Icon(
                        bookmarked ? Icons.star : Icons.star_border,
                        color: bookmarked
                            ? const Color(0xFFFFC24B)
                            : const Color(0xFF8FA3BF),
                        size: 20,
                      ),
                      onPressed: () async {
                        await _store.toggleBookmark(_tab.title, _tab.url);
                        setState(() {});
                      },
                    ),
                  IconButton(
                    icon: Icon(
                      (_tab.progress > 0 && _tab.progress < 1)
                          ? Icons.close
                          : Icons.refresh,
                      size: 20,
                      color: const Color(0xFF8FA3BF),
                    ),
                    onPressed: () {
                      if (_tab.progress > 0 && _tab.progress < 1) {
                        _tab.controller?.stopLoading();
                      } else {
                        _tab.controller?.reload();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _suggestionList() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF171C24),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in _suggestions)
            ListTile(
              dense: true,
              leading: const Icon(Icons.history, size: 18),
              title: Text(s.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(s.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right),
              ),
              onTap: () => _openUrl(s.url),
            ),
        ],
      ),
    );
  }

  Widget _homePage(BrowserTab tab) {
    const shortcuts = <(String, String, IconData)>[
      ('جوجل', 'https://www.google.com', Icons.search),
      ('يوتيوب', 'https://www.youtube.com', Icons.play_circle_fill),
      ('فيسبوك', 'https://www.facebook.com', Icons.facebook),
      ('ويكيبيديا', 'https://ar.wikipedia.org', Icons.menu_book),
      ('أخبار', 'https://news.google.com', Icons.newspaper),
      ('ترجمة', 'https://translate.google.com', Icons.translate),
      ('طقس', 'https://www.google.com/search?q=الطقس', Icons.wb_sunny),
      ('خرائط', 'https://maps.google.com', Icons.map),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Icon(tab.incognito ? Icons.visibility_off : Icons.public,
              size: 64, color: const Color(0xFF4F8CFF)),
          const SizedBox(height: 12),
          Text(
            tab.incognito ? 'أنت في وضع التصفح الخفي' : 'المتصفح',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          if (tab.incognito)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'الصفحات اللي هتفتحها هنا مش هتتسجل في السجل',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF8FA3BF)),
              ),
            ),
          const SizedBox(height: 28),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14,
            crossAxisSpacing: 10,
            children: [
              for (final (name, url, icon) in shortcuts)
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openUrl(url),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2632),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(icon, color: const Color(0xFF7FB0FF)),
                      ),
                      const SizedBox(height: 6),
                      Text(name, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
            ],
          ),
          if (_store.bookmarks.isNotEmpty) ...[
            const SizedBox(height: 28),
            const Text('المفضلة',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            for (final b in _store.bookmarks.take(6))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.star, color: Color(0xFFFFC24B)),
                title: Text(b.title,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(b.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right),
                ),
                onTap: () => _openUrl(b.url),
              ),
          ],
        ],
      ),
    );
  }

  Widget _webView(BrowserTab tab) {
    tab.pullToRefresh ??= PullToRefreshController(
      settings: PullToRefreshSettings(color: const Color(0xFF4F8CFF)),
      onRefresh: () => tab.controller?.reload(),
    );
    tab.findController ??= FindInteractionController();
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(tab.url)),
      initialSettings: _settings(tab),
      pullToRefreshController: tab.pullToRefresh,
      findInteractionController: tab.findController,
      onWebViewCreated: (c) => tab.controller = c,
      onLoadStart: (c, url) {
        setState(() {
          tab.url = url?.toString() ?? tab.url;
          tab.progress = 0.05;
          if (tab.id == _tab.id) _syncAddress();
        });
      },
      onProgressChanged: (c, p) {
        setState(() => tab.progress = p / 100);
        if (p == 100) tab.pullToRefresh?.endRefreshing();
      },
      onLoadStop: (c, url) async {
        tab.pullToRefresh?.endRefreshing();
        final title = await c.getTitle() ?? '';
        setState(() {
          tab.url = url?.toString() ?? tab.url;
          if (title.isNotEmpty) tab.title = title;
          tab.progress = 1;
          if (tab.id == _tab.id) _syncAddress();
        });
        if (!tab.incognito) {
          await _store.addHistory(tab.title, tab.url);
        }
      },
      onTitleChanged: (c, title) {
        if (title != null && title.isNotEmpty) {
          setState(() => tab.title = title);
        }
      },
      shouldOverrideUrlLoading: (c, action) async {
        final url = action.request.url?.toString() ?? '';
        if (url.startsWith('http://') ||
            url.startsWith('https://') ||
            url.startsWith('about:')) {
          return NavigationActionPolicy.ALLOW;
        }
        // روابط تطبيقات خارجية (tel:, mailto:, intent:) ما نفتحهاش جوه
        return NavigationActionPolicy.CANCEL;
      },
      onCreateWindow: (c, req) async {
        final url = req.request.url?.toString();
        if (url != null && url.isNotEmpty) {
          _newTab(incognito: tab.incognito, url: url);
        }
        return true;
      },
      onReceivedError: (c, req, err) {
        tab.pullToRefresh?.endRefreshing();
      },
    );
  }

  Widget _findBar() {
    return Container(
      color: const Color(0xFF171C24),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _findCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'بحث في الصفحة',
                border: InputBorder.none,
              ),
              onChanged: (v) {
                if (v.isEmpty) {
                  _tab.findController?.clearMatches();
                } else {
                  _tab.findController?.findAllAsync(find: v);
                }
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up),
            onPressed: () => _tab.findController?.findNext(forward: false),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down),
            onPressed: () => _tab.findController?.findNext(forward: true),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              _tab.findController?.clearMatches();
              setState(() => _findMode = false);
            },
          ),
        ],
      ),
    );
  }

  Widget _toolbar() {
    return Container(
      color: const Color(0xFF11161E),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            tooltip: 'رجوع',
            onPressed: () async {
              if (await _tab.controller?.canGoBack() ?? false) {
                _tab.controller?.goBack();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios, size: 20),
            tooltip: 'تقدم',
            onPressed: () async {
              if (await _tab.controller?.canGoForward() ?? false) {
                _tab.controller?.goForward();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.home_outlined, size: 24),
            tooltip: 'الرئيسية',
            onPressed: () => setState(() {
              _tab.isHome = true;
              _syncAddress();
            }),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _showTabs,
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white70, width: 1.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('${_tabs.length}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, size: 24),
            tooltip: 'القائمة',
            onPressed: _showMenu,
          ),
        ],
      ),
    );
  }

  void _showTabs() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171C24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text('التبويبات (${_tabs.length})',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.add),
                      tooltip: 'تبويب جديد',
                      onPressed: () {
                        Navigator.pop(ctx);
                        _newTab();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.visibility_off),
                      tooltip: 'تبويب خفي',
                      onPressed: () {
                        Navigator.pop(ctx);
                        _newTab(incognito: true);
                      },
                    ),
                  ],
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _tabs.length,
                    itemBuilder: (_, i) {
                      final t = _tabs[i];
                      return ListTile(
                        selected: i == _current,
                        leading: Icon(t.incognito
                            ? Icons.visibility_off
                            : Icons.public),
                        title: Text(t.isHome ? 'صفحة البداية' : t.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(t.url,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 19),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _closeTab(i);
                          },
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          setState(() {
                            _current = i;
                            _syncAddress();
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171C24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.add_box_outlined),
                    title: const Text('تبويب جديد'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _newTab();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.visibility_off),
                    title: const Text('تبويب خفي جديد'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _newTab(incognito: true);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.star_border),
                    title: const Text('المفضلة'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showBookmarks();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('السجل'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showHistory();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.find_in_page_outlined),
                    title: const Text('بحث في الصفحة'),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => _findMode = true);
                    },
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.desktop_windows_outlined),
                    title: const Text('وضع سطح المكتب'),
                    value: _tab.desktopMode,
                    onChanged: (v) async {
                      Navigator.pop(ctx);
                      setState(() => _tab.desktopMode = v);
                      await _tab.controller
                          ?.setSettings(settings: _settings(_tab));
                      _tab.controller?.reload();
                    },
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.block),
                    title: const Text('حاجب الإعلانات'),
                    value: _store.adBlock,
                    onChanged: (v) async {
                      Navigator.pop(ctx);
                      await _store.setAdBlock(v);
                      await _applySettingsToAll();
                      _tab.controller?.reload();
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.dark_mode_outlined),
                    title: const Text('وضع ليلي للصفحات'),
                    value: _store.darkPages,
                    onChanged: (v) async {
                      Navigator.pop(ctx);
                      await _store.setDarkPages(v);
                      await _applySettingsToAll();
                      _tab.controller?.reload();
                      setState(() {});
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.link),
                    title: const Text('نسخ الرابط'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await Clipboard.setData(
                          ClipboardData(text: _tab.url));
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('اتنسخ الرابط')),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('الإعدادات'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showSettings();
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showBookmarks() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171C24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('المفضلة',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (_store.bookmarks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('لسه مفيش مفضلة، دوس النجمة وانت على أي صفحة',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF8FA3BF))),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _store.bookmarks.length,
                      itemBuilder: (_, i) {
                        final b = _store.bookmarks[i];
                        return ListTile(
                          leading: const Icon(Icons.star,
                              color: Color(0xFFFFC24B)),
                          title: Text(b.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(b.url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () async {
                              await _store.removeBookmark(b.url);
                              if (ctx.mounted) Navigator.pop(ctx);
                              setState(() {});
                            },
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            _openUrl(b.url);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showHistory() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171C24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('السجل',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    if (_store.history.isNotEmpty)
                      TextButton(
                        onPressed: () async {
                          await _store.clearHistory();
                          if (ctx.mounted) Navigator.pop(ctx);
                          setState(() {});
                        },
                        child: const Text('مسح الكل'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_store.history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('السجل فاضي',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF8FA3BF))),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _store.history.length,
                      itemBuilder: (_, i) {
                        final h = _store.history[i];
                        return ListTile(
                          leading: const Icon(Icons.history),
                          title: Text(h.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(h.url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right),
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            _openUrl(h.url);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171C24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
            builder: (ctx, setSheet) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('الإعدادات',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    const Text('محرك البحث',
                        style: TextStyle(color: Color(0xFF8FA3BF))),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (value, label) in [
                          ('google', 'Google'),
                          ('duckduckgo', 'DuckDuckGo'),
                          ('bing', 'Bing'),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: _store.searchEngine == value,
                            onSelected: (_) async {
                              await _store.setSearchEngine(value);
                              setSheet(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.cleaning_services_outlined),
                      title: const Text('مسح بيانات التصفح'),
                      subtitle: const Text('سجل وكوكيز وكاش'),
                      onTap: () async {
                        await _store.clearHistory();
                        await CookieManager.instance().deleteAllCookies();
                        await WebStorageManager.instance().deleteAllData();
                        for (final t in _tabs) {
                          await t.controller?.clearCache();
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('اتمسحت بيانات التصفح')),
                          );
                        }
                        setState(() {});
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
