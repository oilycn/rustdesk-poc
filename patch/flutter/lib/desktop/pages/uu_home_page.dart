// UU-style home layout for the desktop main window.
//
// This file only reorganizes the existing home-page elements into a
// sidebar + main-area structure. All data comes from the existing peer
// models (recent / favorites / LAN) and every action calls the existing
// `connect()` entry points or the same `bind` methods the peer cards use.
// No new features and no new state management are introduced; the only
// state kept here is which sidebar section / device is selected.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/connection_page_title.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/common/widgets/peers_view.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/connection_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';

enum _UuSection { device, assist, favorites, lan, all }

class UuHomeView extends StatefulWidget {
  /// Widgets built by DesktopHomePage and shown on the assist page:
  /// preset-password warning, custom-client branding and the "Your Desktop"
  /// tip block.
  final Widget assistHeader;
  final Widget idBoard;
  final Widget passwordBoard;
  final Widget helpCards;

  /// Small logo shown at the bottom of the sidebar (original home element).
  final Widget? sidebarFooter;

  const UuHomeView({
    Key? key,
    required this.assistHeader,
    required this.idBoard,
    required this.passwordBoard,
    required this.helpCards,
    this.sidebarFooter,
  }) : super(key: key);

  @override
  State<UuHomeView> createState() => _UuHomeViewState();
}

class _UuHomeViewState extends State<UuHomeView> {
  _UuSection _section = _UuSection.assist;
  bool _sectionInitialized = false;
  String? _selectedPeerId;
  bool _myDevicesExpanded = true;
  bool _cloudExpanded = true;
  bool _assistExpanded = true;

  final IDTextEditingController _idController = IDTextEditingController();

  void _recentListener() => _onPeersChanged(gFFI.recentPeersModel);
  void _favListener() => _onPeersChanged(gFFI.favoritePeersModel);
  void _lanListener() => _onPeersChanged(gFFI.lanPeersModel);

  @override
  void initState() {
    super.initState();
    gFFI.recentPeersModel.addListener(_recentListener);
    gFFI.favoritePeersModel.addListener(_favListener);
    gFFI.lanPeersModel.addListener(_lanListener);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bind.mainLoadRecentPeers();
      bind.mainLoadFavPeers();
      bind.mainLoadLanPeers();
      if (_idController.text.isEmpty) {
        bind.mainGetLastRemoteId().then((lastRemoteId) {
          if (mounted && _idController.text.isEmpty && lastRemoteId.isNotEmpty) {
            _idController.id = lastRemoteId;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    gFFI.recentPeersModel.removeListener(_recentListener);
    gFFI.favoritePeersModel.removeListener(_favListener);
    gFFI.lanPeersModel.removeListener(_lanListener);
    _idController.dispose();
    super.dispose();
  }

  /// Favorites first, then recent sessions that are not already favorites.
  List<Peer> get _devices {
    final favs = gFFI.favoritePeersModel.peers;
    final favIds = favs.map((p) => p.id).toSet();
    return [
      ...favs,
      ...gFFI.recentPeersModel.peers.where((p) => !favIds.contains(p.id)),
    ];
  }

  Peer? get _selectedPeer {
    for (final peer in _devices) {
      if (peer.id == _selectedPeerId) return peer;
    }
    return null;
  }

  void _onPeersChanged(Peers model) {
    if (!mounted) return;
    if (model.event == UpdateEvent.load) {
      final devices = _devices;
      if (devices.isNotEmpty) {
        bind.queryOnlines(ids: devices.map((p) => p.id).toList());
      }
      if (!_sectionInitialized && devices.isNotEmpty) {
        _sectionInitialized = true;
        _selectedPeerId = devices.first.id;
        _section = _UuSection.device;
      }
      if (_selectedPeerId != null &&
          !devices.any((p) => p.id == _selectedPeerId)) {
        _selectedPeerId = devices.isEmpty ? null : devices.first.id;
      }
    }
    setState(() {});
  }

  String _peerName(Peer peer) {
    if (peer.alias.isNotEmpty) return peer.alias;
    if (peer.hostname.isNotEmpty) return peer.hostname;
    if (peer.username.isNotEmpty) return peer.username;
    return formatID(peer.id);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSidebar(context),
        const VerticalDivider(width: 1),
        Expanded(child: _buildMain(context)),
      ],
    );
  }

  // ---------------------------------------------------------------- sidebar

  Widget _buildSidebar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark
        ? Theme.of(context).scaffoldBackgroundColor
        : const Color(0xFFF7F7F8);
    return Container(
      width: 240,
      color: bg,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _groupHeader(
                    context,
                    icon: Icons.devices_outlined,
                    title: translate('我的设备'),
                    expanded: _myDevicesExpanded,
                    onTap: () =>
                        setState(() => _myDevicesExpanded = !_myDevicesExpanded),
                  ),
                  if (_myDevicesExpanded) ...[
                    ..._devices.map((peer) => _deviceRow(context, peer)),
                    _navRow(
                      context,
                      icon: Icons.grid_view_outlined,
                      title: translate('全部设备'),
                      selected: _section == _UuSection.all,
                      onTap: () => setState(() => _section = _UuSection.all),
                    ),
                  ],
                  _groupHeader(
                    context,
                    icon: Icons.cloud_outlined,
                    title: translate('云设备'),
                    expanded: _cloudExpanded,
                    onTap: () =>
                        setState(() => _cloudExpanded = !_cloudExpanded),
                  ),
                  if (_cloudExpanded)
                    _navRow(
                      context,
                      icon: Icons.radar_outlined,
                      title: translate('局域网发现'),
                      selected: _section == _UuSection.lan,
                      onTap: () => setState(() => _section = _UuSection.lan),
                    ),
                  _groupHeader(
                    context,
                    icon: Icons.support_agent_outlined,
                    title: translate('远程协助'),
                    expanded: _assistExpanded,
                    onTap: () =>
                        setState(() => _assistExpanded = !_assistExpanded),
                  ),
                  if (_assistExpanded) ...[
                    _navRow(
                      context,
                      icon: Icons.open_in_new_outlined,
                      title: translate('开始协助'),
                      selected: _section == _UuSection.assist,
                      onTap: () => setState(() => _section = _UuSection.assist),
                    ),
                    _navRow(
                      context,
                      icon: Icons.star_outline,
                      title: translate('收藏设备'),
                      selected: _section == _UuSection.favorites,
                      onTap: () =>
                          setState(() => _section = _UuSection.favorites),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (widget.sidebarFooter != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: widget.sidebarFooter!,
            ),
          _navRow(
            context,
            icon: Icons.settings_outlined,
            title: translate('Settings'),
            selected: false,
            onTap: DesktopTabPage.onAddSetting,
          ).marginOnly(bottom: 10),
        ],
      ),
    );
  }

  Widget _groupHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required bool expanded,
    required VoidCallback onTap,
  }) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Row(
          children: [
            Icon(icon, size: 19, color: textColor?.withOpacity(0.65)),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: textColor),
              ),
            ),
            Icon(expanded ? Icons.expand_less : Icons.expand_more,
                size: 18, color: textColor?.withOpacity(0.45)),
          ],
        ),
      ),
    );
  }

  Widget _deviceRow(BuildContext context, Peer peer) {
    final selected =
        _section == _UuSection.device && peer.id == _selectedPeerId;
    return _sidebarRowShell(
      context,
      selected: selected,
      onTap: () => setState(() {
        _selectedPeerId = peer.id;
        _section = _UuSection.device;
      }),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: peer.online
                  ? const Color(0xFF2FB457)
                  : const Color(0xFFC4C4C8),
            ),
          ),
          const SizedBox(width: 9),
          getPlatformImage(peer.platform, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              _peerName(peer),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return _sidebarRowShell(
      context,
      selected: selected,
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon,
              size: 19,
              color:
                  selected ? MyTheme.accent : textColor?.withOpacity(0.6)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13.5,
                  color: selected ? MyTheme.accent : textColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarRowShell(
    BuildContext context, {
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? (isDark ? Colors.white10 : const Color(0xFFE8E8EB))
                : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: child,
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- main

  Widget _buildMain(BuildContext context) {
    final Widget page;
    switch (_section) {
      case _UuSection.device:
        final peer = _selectedPeer;
        page = peer == null
            ? _buildAssist(context)
            : _buildDeviceDetail(context, peer);
        break;
      case _UuSection.assist:
        page = _buildAssist(context);
        break;
      case _UuSection.favorites:
        page = _buildPeersPage(
          context,
          title: translate('收藏设备'),
          child: FavoritePeersView(),
        );
        break;
      case _UuSection.lan:
        page = _buildPeersPage(
          context,
          title: translate('局域网发现'),
          child: DiscoveredPeersView(),
        );
        break;
      case _UuSection.all:
        // The original right pane, untouched: ID input with autocomplete,
        // all peer tabs (recent / favorites / LAN / address book / group),
        // search, sorting and the service status bar.
        return Container(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: const ConnectionPage(),
        );
    }
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          Expanded(child: page),
          const Divider(height: 1),
          OnlineStatusWidget(),
        ],
      ),
    );
  }

  Widget _buildPeersPage(BuildContext context,
      {required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
          child: Text(title,
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        ),
        Expanded(child: child),
      ],
    );
  }

  // ---------------------------------------------------------- device detail

  Widget _buildDeviceDetail(BuildContext context, Peer peer) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _onlineBadge(peer.online),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _peerName(peer),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                formatID(peer.id),
                style: TextStyle(fontSize: 13, color: textColor?.withOpacity(0.45)),
              ),
              IconButton(
                tooltip: translate('Settings'),
                icon: Icon(Icons.more_vert_outlined,
                    size: 20, color: textColor?.withOpacity(0.55)),
                onPressed: DesktopTabPage.onAddSetting,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _buildPreviewCard(context, peer),
          const SizedBox(height: 26),
          Text(translate('快速启动'),
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          _buildQuickLaunch(context),
        ],
      ),
    );
  }

  Widget _onlineBadge(bool online) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: online
                  ? const Color(0xFF35C759)
                  : const Color(0xFF8E8E93),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            translate(online ? '在线' : '离线'),
            style: const TextStyle(fontSize: 12, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard(BuildContext context, Peer peer) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE4E4E7)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            InkWell(
              onTap: () => connect(context, peer.id),
              child: Container(
                height: 250,
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFF8A3D),
                      Color(0xFFFF5C00),
                      Color(0xFFE64A00),
                    ],
                  ),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        translate('进入桌面'),
                        style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w600,
                            color: Colors.white),
                      ),
                      const SizedBox(width: 10),
                      const Icon(Icons.arrow_forward,
                          color: Colors.white, size: 22),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              color: isDark ? const Color(0xFF292929) : Colors.white,
              child: Row(
                children: _buildActionItems(context, peer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildActionItems(BuildContext context, Peer peer) {
    final actions = <(IconData, String, VoidCallback)>[
      (
        Icons.folder_outlined,
        translate('文件传输'),
        () => connect(context, peer.id, isFileTransfer: true),
      ),
      (
        Icons.play_circle_outlined,
        translate('观看模式'),
        () => _connectViewOnly(context, peer),
      ),
      (
        Icons.terminal_outlined,
        translate('终端'),
        () => connect(context, peer.id, isTerminal: true),
      ),
      if (peer.platform != kPeerPlatformAndroid)
        (
          Icons.settings_ethernet_outlined,
          translate('端口映射'),
          () => connect(context, peer.id, isTcpTunneling: true),
        ),
    ];
    final items = <Widget>[];
    for (var i = 0; i < actions.length; i++) {
      if (i > 0) {
        items.add(Container(
            width: 1,
            height: 26,
            color: Theme.of(context).dividerColor.withOpacity(0.5)));
      }
      final action = actions[i];
      items.add(Expanded(
        child: InkWell(
          onTap: action.$3,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(action.$1, size: 20),
                const SizedBox(width: 7),
                Text(action.$2, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ),
      ));
    }
    items.add(Container(
        width: 1,
        height: 26,
        color: Theme.of(context).dividerColor.withOpacity(0.5)));
    items.add(
      SizedBox(
        width: 64,
        child: PopupMenuButton<String>(
          tooltip: translate('More'),
          icon: const Icon(Icons.grid_view_outlined, size: 20),
          onSelected: (value) => _onPeerMenuSelected(context, peer, value),
          itemBuilder: (context) => _peerMenuItems(context, peer),
        ),
      ),
    );
    return items;
  }

  List<PopupMenuEntry<String>> _peerMenuItems(
      BuildContext context, Peer peer) {
    final isFav =
        gFFI.favoritePeersModel.peers.any((p) => p.id == peer.id);
    return [
      PopupMenuItem(
        value: 'view_camera',
        child: Text(translate('View camera')),
      ),
      if (isWindows && peer.platform == kPeerPlatformWindows)
        PopupMenuItem(
          value: 'rdp',
          child: Text(translate('RDP')),
        ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'rename',
        child: Text(translate('Rename')),
      ),
      PopupMenuItem(
        value: 'fav',
        child: Text(
            translate(isFav ? 'Remove from Favorites' : 'Add to Favorites')),
      ),
      PopupMenuItem(
        value: 'copy_id',
        child: Text(translate('Copy ID')),
      ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'delete',
        child: Text(translate('Delete'),
            style: const TextStyle(color: Colors.red)),
      ),
    ];
  }

  Future<void> _onPeerMenuSelected(
      BuildContext context, Peer peer, String value) async {
    switch (value) {
      case 'view_camera':
        connect(context, peer.id, isViewCamera: true);
        break;
      case 'rdp':
        connect(context, peer.id, isRDP: true);
        break;
      case 'rename':
        final oldName =
            await bind.mainGetPeerOption(id: peer.id, key: 'alias');
        renameDialog(
          oldName: oldName,
          onSubmit: (String newName) async {
            if (newName != oldName) {
              await bind.mainSetPeerAlias(id: peer.id, alias: newName);
              showToast(translate('Successful'));
              bind.mainLoadRecentPeers();
              bind.mainLoadFavPeers();
            }
          },
        );
        break;
      case 'fav':
        final favs = (await bind.mainGetFav()).toList();
        if (favs.contains(peer.id)) {
          favs.remove(peer.id);
        } else {
          favs.add(peer.id);
        }
        await bind.mainStoreFav(favs: favs);
        bind.mainLoadFavPeers();
        showToast(translate('Successful'));
        break;
      case 'copy_id':
        Clipboard.setData(ClipboardData(text: peer.id));
        showToast(translate('Copied'));
        break;
      case 'delete':
        deleteConfirmDialog(() async {
          final favs = (await bind.mainGetFav()).toList();
          if (favs.remove(peer.id)) {
            await bind.mainStoreFav(favs: favs);
            bind.mainLoadFavPeers();
          }
          await bind.mainRemovePeer(id: peer.id);
          bind.mainLoadRecentPeers();
          showToast(translate('Successful'));
        },
            '${translate('Delete')} "${_peerName(peer)}"?');
        break;
    }
  }

  /// "Watch mode": reuse the existing per-peer `view_only` option (the same
  /// one the peer settings expose as "View Mode"), connect, then restore the
  /// previous value once the new window has had time to load the peer config.
  Future<void> _connectViewOnly(BuildContext context, Peer peer) async {
    final oldValue =
        await bind.mainGetPeerOption(id: peer.id, key: kOptionViewOnly);
    await bind.mainSetPeerOption(
        id: peer.id,
        key: kOptionViewOnly,
        value: bool2option(kOptionViewOnly, true));
    await connect(context, peer.id);
    Future.delayed(const Duration(seconds: 5), () async {
      await bind.mainSetPeerOption(
          id: peer.id, key: kOptionViewOnly, value: oldValue);
    });
  }

  Widget _buildQuickLaunch(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _DashedBorderPainter(
        color: isDark ? Colors.white24 : const Color(0xFFD4D4D8),
        radius: 14,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        // No quick-launch pinning exists in RustDesk; the closest existing
        // flow is connecting by ID, which lives on the assist page.
        onTap: () => setState(() => _section = _UuSection.assist),
        child: Container(
          height: 168,
          width: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? Colors.white10 : const Color(0xFFF1F1F4),
                ),
                child: Icon(Icons.add,
                    size: 26,
                    color: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.color
                        ?.withOpacity(0.55)),
              ),
              const SizedBox(height: 10),
              Text(translate('添加'),
                  style: const TextStyle(fontSize: 13.5)),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- assist

  Widget _buildAssist(BuildContext context) {
    return SingleChildScrollView(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 560),
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.assistHeader,
              widget.idBoard,
              widget.passwordBoard,
              widget.helpCards,
              const SizedBox(height: 14),
              _buildConnectCard(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: [
          getConnectionPageTitle(context, false).marginOnly(bottom: 15),
          TextField(
            controller: _idController,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            style: const TextStyle(
                fontFamily: 'WorkSans', fontSize: 22, height: 1.4),
            maxLines: 1,
            cursorColor: Theme.of(context).textTheme.titleLarge?.color,
            decoration: InputDecoration(
              filled: false,
              counterText: '',
              hintText: translate('Enter Remote ID'),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            ),
            inputFormatters: [IDTextInputFormatter()],
            onSubmitted: (_) => _onConnect(),
          ).workaroundFreezeLinuxMint(),
          Padding(
            padding: const EdgeInsets.only(top: 13),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                      textStyle: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    onPressed: _onConnect,
                    child: Text(translate('Connect')),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: PopupMenuButton<String>(
                    tooltip: translate('More'),
                    icon: const Icon(Icons.more_horiz, size: 18),
                    onSelected: (value) {
                      switch (value) {
                        case 'file':
                          _onConnect(isFileTransfer: true);
                          break;
                        case 'camera':
                          _onConnect(isViewCamera: true);
                          break;
                        case 'terminal':
                          _onConnect(isTerminal: true);
                          break;
                        case 'tcp':
                          _onConnect(isTcpTunneling: true);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                          value: 'file',
                          child: Text(translate('Transfer file'))),
                      PopupMenuItem(
                          value: 'camera',
                          child: Text(translate('View camera'))),
                      PopupMenuItem(
                          value: 'terminal',
                          child: Text(translate('Terminal'))),
                      if (isDesktop)
                        PopupMenuItem(
                            value: 'tcp',
                            child: Text(translate('TCP tunneling'))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _onConnect({
    bool isFileTransfer = false,
    bool isViewCamera = false,
    bool isTerminal = false,
    bool isTcpTunneling = false,
  }) {
    connect(
      context,
      _idController.id,
      isFileTransfer: isFileTransfer,
      isViewCamera: isViewCamera,
      isTerminal: isTerminal,
      isTcpTunneling: isTcpTunneling,
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, Radius.circular(radius)));
    const dash = 6.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = distance + dash;
        canvas.drawPath(
            metric.extractPath(distance, end.clamp(0, metric.length)), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
